import 'dart:math' as math;

import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../pomodoro/models/pomodoro_models.dart';
import '../../pomodoro/providers/pomodoro_providers.dart';
import '../../today/providers/today_providers.dart';
import '../models/board_models.dart';
import '../providers/boards_providers.dart';
import 'card_delete_flow.dart';
import 'liquid_card_expand_route.dart';

/// Envolve um card com todos os gestos, acessibilidade, hover/atalhos Web e a
/// animação minimalista de "dano de boss" (piscar + tremer + número de XP subindo).
class InteractiveQuestCard extends ConsumerStatefulWidget {
  const InteractiveQuestCard({
    required this.card,
    required this.boardId,
    required this.onOpen,
    required this.child,
    this.canEdit = true,
    this.availableLists = const [],
    super.key,
  });

  final QuestCard card;
  final String boardId;
  final VoidCallback onOpen;
  final Widget child;
  final bool canEdit;
  final List<BoardList> availableLists;

  @override
  ConsumerState<InteractiveQuestCard> createState() =>
      _InteractiveQuestCardState();
}

class _InteractiveQuestCardState extends ConsumerState<InteractiveQuestCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _bossCtrl;
  final _cardKey = GlobalKey();
  bool _hovered = false;
  bool _playingBossHit = false;
  int _floatingXp = 0;
  bool _floatingIsRaid = false;
  double _dragTilt = 0.0;

  @override
  void initState() {
    super.initState();
    _bossCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 560),
    );
  }

  @override
  void dispose() {
    _bossCtrl.dispose();
    super.dispose();
  }

  Future<void> _openLiquidFullscreen() async {
    final calmMode = ref.read(calmModeProvider);
    if (!calmMode) HapticFeedback.mediumImpact();
    final renderObj = _cardKey.currentContext?.findRenderObject();
    final screen = MediaQuery.sizeOf(context);
    Rect sourceRect = Rect.fromCenter(
      center: Offset(screen.width / 2, screen.height / 2),
      width: screen.width - 40,
      height: 160,
    );
    if (renderObj is RenderBox && renderObj.hasSize) {
      final topLeft = renderObj.localToGlobal(Offset.zero);
      sourceRect = topLeft & renderObj.size;
    }

    await openCardLiquidFullscreen(
      context: context,
      sourceRect: sourceRect,
      cardColor: widget.card.cardColor,
      boardId: widget.boardId,
      cardId: widget.card.id,
      calmMode: calmMode,
    );
  }

  int get _expectedXp {
    final base = widget.card.urgency == CardUrgency.high ? 30 : 20;
    return widget.card.isRaid ? (base * 1.5).round() : base;
  }

  Future<void> _confirmAndDefeatCard() async {
    if (!widget.canEdit || widget.card.isCompleted || _playingBossHit) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Concluir tarefa?'),
        content: Text(
          'Confirmar conclusão de "${widget.card.title}" (+$_expectedXp XP${widget.card.isRaid ? ' · Raid ×1,5' : ''})?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Ainda não'),
          ),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.urgencyLow,
              foregroundColor: AppColors.textOnCard,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            icon: const Icon(Icons.check_rounded, size: 18),
            label: const Text('Concluir'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    await _runBossDefeatSequence();
  }

  Future<void> _runBossDefeatSequence() async {
    final calmMode = ref.read(calmModeProvider);
    if (!calmMode) {
      HapticFeedback.heavyImpact();
      setState(() {
        _playingBossHit = true;
        _floatingXp = _expectedXp;
        _floatingIsRaid = widget.card.isRaid;
      });
      await _bossCtrl.forward(from: 0);
      if (!mounted) return;
    }

    final repo = ref.read(boardsRepositoryProvider);
    final todayRepo = ref.read(todayRepositoryProvider);
    final previousTopIds =
        ref
            .read(dailyFocusPlanProvider)
            .asData
            ?.value
            .topThree
            .map((e) => e.card.id)
            .toList() ??
        const <String>[];

    final result = await repo.setCardCompleted(
      cardId: widget.card.id,
      complete: true,
    );

    // Se era a última tarefa restante das 3 urgências do dia, concede o bônus diário (+30 XP)
    var bonusXp = 0;
    if (previousTopIds.length == 1 && previousTopIds.first == widget.card.id) {
      bonusXp = await todayRepo.claimDailyFocusBonus(DateTime.now());
    }

    ref.invalidate(boardDetailProvider(widget.boardId));
    ref.invalidate(dailyFocusPlanProvider);
    ref.invalidate(userProfileProvider);
    ref.invalidate(xpHistoryProvider);

    if (!mounted) return;
    setState(() => _playingBossHit = false);

    final container = ProviderScope.containerOf(context, listen: false);
    final boardId = widget.boardId;
    final cardId = widget.card.id;
    final xpParts = <String>[
      if (result.earnedXp > 0)
        '+${result.earnedXp} XP${result.isRaid ? ' (Raid ×1,5)' : ''}',
      if (bonusXp > 0) '+$bonusXp XP Bônus do dia!',
    ];
    final xpText = xpParts.isEmpty ? 'Concluído' : xpParts.join(' · ');

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('"${widget.card.title}" derrotada! $xpText'),
        action: SnackBarAction(
          label: 'Desfazer',
          onPressed: () async {
            await repo.setCardCompleted(
              cardId: cardId,
              complete: false,
            );
            container.invalidate(boardDetailProvider(boardId));
            container.invalidate(dailyFocusPlanProvider);
            container.invalidate(userProfileProvider);
            container.invalidate(xpHistoryProvider);
          },
        ),
      ),
    );
  }

  Future<void> _attackWithPomodoro() async {
    HapticFeedback.mediumImpact();
    await ref.read(pomodoroControllerProvider.notifier).start(
      phase: PomodoroPhase.focus,
      cardId: widget.card.id,
      cardTitle: widget.card.title,
      boardIdToInvalidate: widget.boardId,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('⚔️ Em combate: Pomodoro iniciado em "${widget.card.title}"'),
      ),
    );
  }

  Future<void> _archiveCard() async {
    final container = ProviderScope.containerOf(context, listen: false);
    final repo = ref.read(boardsRepositoryProvider);
    final cardId = widget.card.id;
    final boardId = widget.boardId;
    final title = widget.card.title;

    await repo.setCardCompleted(cardId: cardId, complete: true);
    ref.invalidate(boardDetailProvider(boardId));
    ref.invalidate(dailyFocusPlanProvider);
    ref.invalidate(jobStatsProvider);
    ref.invalidate(userProfileProvider);

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Cartão "$title" arquivado.'),
        action: SnackBarAction(
          label: 'Desfazer',
          onPressed: () async {
            await container
                .read(boardsRepositoryProvider)
                .setCardCompleted(cardId: cardId, complete: false);
            container.invalidate(boardDetailProvider(boardId));
            container.invalidate(dailyFocusPlanProvider);
            container.invalidate(jobStatsProvider);
            container.invalidate(userProfileProvider);
          },
        ),
      ),
    );
  }

  Future<void> _showQuickMenu() async {
    HapticFeedback.selectionClick();
    if (!mounted) return;

    await showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadii.sheet)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                child: Text(
                  widget.card.title,
                  style: Theme.of(ctx).textTheme.titleMedium,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const Divider(color: AppColors.outline),
              ListTile(
                leading: const Icon(
                  Icons.open_in_full_rounded,
                  color: AppColors.editorialLight,
                ),
                title: const Text('Abrir cartão'),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _openLiquidFullscreen();
                },
              ),
              if (widget.canEdit && !widget.card.isCompleted)
                ListTile(
                  leading: const Icon(
                    Icons.archive_outlined,
                    color: AppColors.editorialYellow,
                  ),
                  title: const Text('Arquivar cartão'),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    _archiveCard();
                  },
                ),
              if (widget.canEdit && !widget.card.isCompleted)
                ListTile(
                  leading: const Icon(
                    Icons.check_circle_outline_rounded,
                    color: AppColors.urgencyLow,
                  ),
                  title: Text('Concluir (+$_expectedXp XP)'),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    _confirmAndDefeatCard();
                  },
                ),
              ListTile(
                leading: const Icon(
                  Icons.local_fire_department_rounded,
                  color: AppColors.urgencyHigh,
                ),
                title: const Text('Atacar com Pomodoro'),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _attackWithPomodoro();
                },
              ),
              if (widget.canEdit && widget.availableLists.length > 1)
                ListTile(
                  leading: const Icon(Icons.drive_file_move_outline),
                  title: const Text('Mover para outra coluna...'),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    _showMoveColumnDialog();
                  },
                ),
              if (widget.canEdit)
                ListTile(
                  leading: const Icon(
                    Icons.delete_outline_rounded,
                    color: AppColors.danger,
                  ),
                  title: const Text(
                    'Deletar cartão',
                    style: TextStyle(color: AppColors.danger),
                  ),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    confirmAndScheduleCardDeletion(
                      context: context,
                      ref: ref,
                      card: widget.card,
                      boardId: widget.boardId,
                    );
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showMoveColumnDialog() async {
    final target = await showDialog<BoardList>(
      context: context,
      builder: (ctx) => SimpleDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Mover para coluna'),
        children: [
          for (final list in widget.availableLists)
            if (list.id != widget.card.listId)
              SimpleDialogOption(
                onPressed: () => Navigator.of(ctx).pop(list),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(list.title),
                ),
              ),
        ],
      ),
    );
    if (target == null || !mounted) return;
    if (target.kind == ListKind.done && !widget.card.isCompleted) {
      await _runBossDefeatSequence();
      return;
    }
    await ref.read(boardsRepositoryProvider).updateCard(
      cardId: widget.card.id,
      listId: target.id,
      clearCompletedAt: target.kind != ListKind.done,
    );
    ref.invalidate(boardDetailProvider(widget.boardId));
    ref.invalidate(dailyFocusPlanProvider);
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.enter || key == LogicalKeyboardKey.space) {
      widget.onOpen();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.keyC && widget.canEdit) {
      _confirmAndDefeatCard();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.keyP) {
      _attackWithPomodoro();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final activeCardId = ref.watch(
      pomodoroControllerProvider.select((v) => v.asData?.value.session?.cardId),
    );
    final isInCombat =
        activeCardId != null && activeCardId == widget.card.id;

    Widget content = Stack(
      clipBehavior: Clip.none,
      children: [
        AnimatedBuilder(
          animation: _bossCtrl,
          builder: (context, child) {
            final t = _bossCtrl.value;
            final shakeX = _playingBossHit
                ? math.sin(t * math.pi * 6) * 10 * (1 - t)
                : 0.0;
            final flashOn = _playingBossHit && (t * 6).floor().isEven;

            return Transform.translate(
              offset: Offset(shakeX, 0),
              child: Stack(
                children: [
                  Container(
                    decoration: isInCombat
                        ? BoxDecoration(
                            borderRadius: BorderRadius.circular(AppRadii.card),
                            border: Border.all(
                              color: AppColors.xp,
                              width: 2.5,
                            ),
                          )
                        : null,
                    child: child,
                  ),
                  if (flashOn)
                    Positioned.fill(
                      child: IgnorePointer(
                        child: Container(
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.55),
                            borderRadius: BorderRadius.circular(AppRadii.card),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            );
          },
          child: widget.child,
        ),
        if (isInCombat)
          Positioned(
            top: -10,
            right: 16,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.bg,
                borderRadius: BorderRadius.circular(AppRadii.pill),
                border: Border.all(color: AppColors.xp, width: 1.5),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.local_fire_department_rounded,
                    size: 13,
                    color: AppColors.xp,
                  ),
                  SizedBox(width: 4),
                  Text(
                    'Em combate',
                    style: TextStyle(
                      color: AppColors.xp,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
        // Botões rápidos ao passar o mouse (Web)
        if (_hovered && !_playingBossHit)
          Positioned(
            right: 12,
            bottom: 12,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _HoverActionPill(
                  tooltip: 'Atacar com Pomodoro (P)',
                  icon: Icons.local_fire_department_rounded,
                  color: AppColors.urgencyHigh,
                  onTap: _attackWithPomodoro,
                ),
                if (widget.canEdit && !widget.card.isCompleted) ...[
                  const SizedBox(width: 6),
                  _HoverActionPill(
                    tooltip: 'Concluir (C)',
                    icon: Icons.check_rounded,
                    color: AppColors.urgencyLow,
                    onTap: _confirmAndDefeatCard,
                  ),
                ],
              ],
            ),
          ),
        // Número minimalista "+XP" subindo durante o dano de boss
        if (_playingBossHit)
          Positioned.fill(
            child: IgnorePointer(
              child: AnimatedBuilder(
                animation: _bossCtrl,
                builder: (context, _) {
                  final t = _bossCtrl.value;
                  final dy = -48.0 * Curves.easeOut.transform(t);
                  final opacity = (1.0 - Curves.easeIn.transform(t)).clamp(
                    0.0,
                    1.0,
                  );
                  return Center(
                    child: Transform.translate(
                      offset: Offset(0, dy),
                      child: Opacity(
                        opacity: opacity,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.bg.withValues(alpha: 0.92),
                            borderRadius: BorderRadius.circular(AppRadii.pill),
                            border: Border.all(color: AppColors.xp, width: 1.5),
                          ),
                          child: Text(
                            _floatingIsRaid
                                ? '+$_floatingXp XP · RAID!'
                                : '+$_floatingXp XP',
                            style: const TextStyle(
                              color: AppColors.xp,
                              fontWeight: FontWeight.w800,
                              fontSize: 18,
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
      ],
    );

    final semanticLabel = [
      widget.card.title,
      widget.card.isRaid
          ? 'Raid em grupo, XP multiplicado por 1,5'
          : 'Urgência ${widget.card.urgency.label}',
      if (isInCombat) 'Em combate com Pomodoro ativo',
      if (widget.card.isCompleted) 'Concluído',
    ].join(', ');

    final isPendingDelete = ref.watch(
      pendingDeletedCardIdsProvider.select(
        (ids) => ids.contains(widget.card.id),
      ),
    );
    if (isPendingDelete) return const SizedBox.shrink();

    final calmMode = ref.watch(calmModeProvider);

    return Semantics(
      label: semanticLabel,
      customSemanticsActions: {
        const CustomSemanticsAction(label: 'Abrir detalhes'):
            _openLiquidFullscreen,
        const CustomSemanticsAction(label: 'Atacar com Pomodoro'):
            _attackWithPomodoro,
        if (widget.canEdit && !widget.card.isCompleted)
          const CustomSemanticsAction(label: 'Concluir tarefa'):
              _confirmAndDefeatCard,
      },
      child: Focus(
        onKeyEvent: _handleKeyEvent,
        child: MouseRegion(
          onEnter: (_) => setState(() => _hovered = true),
          onExit: (_) => setState(() => _hovered = false),
          child: KeyedSubtree(
            key: _cardKey,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              // Toque simples: abre com animação líquida radial do centro até a tela cheia.
              onTap: _openLiquidFullscreen,
              // Segurar: abre menu extra (Abrir, Arquivar, Deletar, Pomodoro, Concluir).
              onLongPress: _showQuickMenu,
              child: Dismissible(
                key: ValueKey('swipe-${widget.card.id}'),
                direction: widget.canEdit && !widget.card.isCompleted
                    ? DismissDirection.horizontal
                    : DismissDirection.endToStart,
                onUpdate: (details) {
                  if (calmMode) return;
                  final target = details.progress <= 0.005
                      ? 0.0
                      : (details.direction == DismissDirection.startToEnd
                            ? (details.progress * 0.16).clamp(0.0, 0.09)
                            : -(details.progress * 0.16).clamp(0.0, 0.09));
                  if ((target - _dragTilt).abs() > 0.002) {
                    setState(() => _dragTilt = target);
                  }
                },
                confirmDismiss: (direction) async {
                  if (_dragTilt != 0.0 && mounted) {
                    setState(() => _dragTilt = 0.0);
                  }
                  if (direction == DismissDirection.startToEnd) {
                    await _confirmAndDefeatCard();
                  } else {
                    await _attackWithPomodoro();
                  }
                  // Nunca remove o widget abruptamente: o estado do provider atualiza após a animação
                  return false;
                },
                background: Container(
                  alignment: Alignment.centerLeft,
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  decoration: BoxDecoration(
                    color: AppColors.urgencyLow,
                    borderRadius: BorderRadius.circular(AppRadii.card),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.check_circle_rounded,
                        color: AppColors.textOnCard,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Concluir · +$_expectedXp XP',
                        style: const TextStyle(
                          color: AppColors.textOnCard,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
                secondaryBackground: Container(
                  alignment: Alignment.centerRight,
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  decoration: BoxDecoration(
                    color: AppColors.urgencyHigh,
                    borderRadius: BorderRadius.circular(AppRadii.card),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Atacar · Pomodoro',
                        style: TextStyle(
                          color: AppColors.textOnCard,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      SizedBox(width: 8),
                      Icon(
                        Icons.local_fire_department_rounded,
                        color: AppColors.textOnCard,
                      ),
                    ],
                  ),
                ),
                child: TweenAnimationBuilder<double>(
                  tween: Tween(end: _dragTilt),
                  duration: const Duration(milliseconds: 110),
                  curve: Curves.easeOutCubic,
                  builder: (context, angle, child) => Transform.rotate(
                    angle: angle,
                    alignment: Alignment.center,
                    child: child,
                  ),
                  child: content,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _HoverActionPill extends StatelessWidget {
  const _HoverActionPill({
    required this.tooltip,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  final String tooltip;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: AppColors.bg.withValues(alpha: 0.88),
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Icon(icon, size: 18, color: color),
          ),
        ),
      ),
    );
  }
}
