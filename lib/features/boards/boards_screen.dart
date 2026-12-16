import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../pomodoro/providers/pomodoro_providers.dart';
import '../today/models/today_models.dart';
import '../today/providers/today_providers.dart';
import '../today/widgets/customize_focus_sheet.dart';
import 'models/board_models.dart';
import 'providers/boards_providers.dart';
import 'widgets/interactive_quest_card.dart';

enum _TasksTab { tasks, boards }

class BoardsScreen extends ConsumerStatefulWidget {
  const BoardsScreen({super.key});

  @override
  ConsumerState<BoardsScreen> createState() => _BoardsScreenState();
}

class _BoardsScreenState extends ConsumerState<BoardsScreen> {
  _TasksTab _tab = _TasksTab.tasks;
  bool _showOtherTasks = false;
  bool _singleTaskMode = false;
  bool _capturing = false;
  final _quickCaptureCtrl = TextEditingController();

  @override
  void dispose() {
    _quickCaptureCtrl.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    ref.invalidate(dailyFocusPlanProvider);
    ref.invalidate(boardsListProvider);
    ref.invalidate(jobStatsProvider);
    ref.invalidate(userProfileProvider);
    await ref.read(dailyFocusPlanProvider.future);
  }

  /// Captura rápida sem fricção ("Despejo mental" para TDAH): 1 toque, zero campos obrigatórios.
  Future<void> _quickCapture() async {
    final title = _quickCaptureCtrl.text.trim();
    if (title.isEmpty || _capturing) return;
    setState(() => _capturing = true);
    try {
      final repo = ref.read(boardsRepositoryProvider);
      var boards = await ref.read(boardsListProvider.future);
      Board targetBoard;
      if (boards.isEmpty) {
        targetBoard = await repo.createBoard(title: 'Meu Quadro');
        ref.invalidate(boardsListProvider);
      } else {
        targetBoard = boards.firstWhere(
          (b) => b.isPersonal,
          orElse: () => boards.first,
        );
      }
      final detail = await repo.loadBoardDetail(targetBoard.id);
      if (detail.lists.isEmpty) return;
      final todoList = detail.lists.firstWhere(
        (l) => l.kind == ListKind.todo,
        orElse: () => detail.lists.first,
      );
      await repo.createCard(
        listId: todoList.id,
        title: title,
        dueDate: DateTime.now(),
      );
      _quickCaptureCtrl.clear();
      ref.invalidate(boardDetailProvider(targetBoard.id));
      ref.invalidate(dailyFocusPlanProvider);
      ref.invalidate(jobStatsProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            duration: const Duration(seconds: 2),
            content: Text('"$title" capturada na sua lista.'),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Não foi possível criar a tarefa: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _capturing = false);
    }
  }

  Widget _buildTaskItem(
    BuildContext context,
    TodayTaskItem item,
    DateTime today,
    String? activeCardId,
  ) {
    final card = item.card;
    final isOverdue = item.isOverdueOn(today);
    final isInCombat = activeCardId == card.id;
    final text = Theme.of(context).textTheme;
    final nextStep = card.nextStep;
    void openCard() =>
        context.push('/boards/${item.boardId}/cards/${card.id}');

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: InteractiveQuestCard(
        key: ValueKey('task-${card.id}'),
        card: card,
        boardId: item.boardId,
        onOpen: openCard,
        child: Material(
          color: card.cardColor,
          borderRadius: BorderRadius.circular(28),
          child: InkWell(
            borderRadius: BorderRadius.circular(28),
            onTap: openCard,
            child: Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(28),
                border: isInCombat
                    ? Border.all(color: AppColors.editorialLight, width: 2.2)
                    : null,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.textOnCard.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(AppRadii.pill),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              card.badgeIcon,
                              size: 13,
                              color: AppColors.textOnCard,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              isOverdue ? 'De ontem' : card.badgeLabel,
                              style: text.labelSmall?.copyWith(
                                color: AppColors.textOnCard,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Spacer(),
                      if (card.dueTime != null)
                        Text(
                          '${card.dueTime!.hour.toString().padLeft(2, '0')}:${card.dueTime!.minute.toString().padLeft(2, '0')}',
                          style: text.labelMedium?.copyWith(
                            color: AppColors.textOnCard.withValues(alpha: 0.78),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    card.title,
                    style: text.titleMedium?.copyWith(
                      color: AppColors.textOnCard,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (nextStep != null) ...[
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Icon(
                          Icons.subdirectory_arrow_right_rounded,
                          size: 15,
                          color: AppColors.textOnCard.withValues(alpha: 0.72),
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            nextStep.text,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: text.bodySmall?.copyWith(
                              color: AppColors.textOnCard.withValues(alpha: 0.8),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                  if (card.checklist.isNotEmpty ||
                      card.pomodorosCompleted > 0) ...[
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(AppRadii.pill),
                      child: LinearProgressIndicator(
                        value: card.hpRatio,
                        minHeight: 5,
                        backgroundColor: AppColors.textOnCard.withValues(
                          alpha: 0.14,
                        ),
                        color: AppColors.textOnCard,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showCreateBoardDialog() async {
    final ctrl = TextEditingController();
    final title = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Novo quadro'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Nome do quadro',
            hintText: 'Ex.: Estudos, Casa, Projeto X',
          ),
          onSubmitted: (v) => Navigator.of(ctx).pop(v),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(ctrl.text),
            child: const Text('Criar'),
          ),
        ],
      ),
    );
    ctrl.dispose();

    if (title == null || title.trim().isEmpty) return;
    try {
      final board = await ref
          .read(boardsRepositoryProvider)
          .createBoard(title: title.trim());
      ref.invalidate(boardsListProvider);
      if (mounted) {
        context.push('/boards/${board.id}');
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao criar quadro: $e')),
        );
      }
    }
  }

  Future<void> _showJoinInviteDialog() async {
    final ctrl = TextEditingController();
    final token = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Entrar por convite'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Código do convite',
            hintText: 'Cole o código recebido',
          ),
          onSubmitted: (v) => Navigator.of(ctx).pop(v),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(ctrl.text),
            child: const Text('Entrar'),
          ),
        ],
      ),
    );
    ctrl.dispose();

    if (token == null || token.trim().isEmpty) return;
    try {
      final boardId = await ref
          .read(boardsRepositoryProvider)
          .acceptInvite(token.trim());
      ref.invalidate(boardsListProvider);
      if (mounted) {
        context.push('/boards/$boardId');
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Não foi possível aceitar o convite: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final planAsync = ref.watch(dailyFocusPlanProvider);
    final boardsAsync = ref.watch(boardsListProvider);
    final activeCardId = ref.watch(
      pomodoroControllerProvider.select((s) => s.asData?.value.session?.cardId),
    );

    return Container(
      color: AppColors.editorialBg,
      child: RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 112),
          children: [
            // Cabeçalho limpo + seletor Tarefas | Quadros
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Tarefas',
                    style: text.headlineMedium?.copyWith(
                      color: AppColors.editorialLight,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(AppRadii.pill),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _TabChip(
                        label: 'Lista',
                        selected: _tab == _TasksTab.tasks,
                        onTap: () => setState(() => _tab = _TasksTab.tasks),
                      ),
                      _TabChip(
                        label: 'Quadros',
                        selected: _tab == _TasksTab.boards,
                        onTap: () => setState(() => _tab = _TasksTab.boards),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            if (_tab == _TasksTab.tasks) ...[
              // Captura rápida ("Despejo mental" — 1 toque, zero fricção)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.add_circle_outline_rounded,
                      color: AppColors.textSecondary,
                      size: 20,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _quickCaptureCtrl,
                        textInputAction: TextInputAction.done,
                        onSubmitted: (_) => _quickCapture(),
                        decoration: const InputDecoration(
                          filled: false,
                          border: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          hintText: 'Capturar tarefa rápida...',
                          isDense: true,
                          contentPadding: EdgeInsets.symmetric(vertical: 10),
                        ),
                      ),
                    ),
                    if (_capturing)
                      const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    else
                      IconButton(
                        tooltip: 'Adicionar tarefa',
                        onPressed: _quickCapture,
                        icon: const Icon(
                          Icons.arrow_upward_rounded,
                          color: AppColors.editorialLight,
                          size: 20,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              planAsync.when(
                loading: () => const Padding(
                  padding: EdgeInsets.all(40),
                  child: Center(child: CircularProgressIndicator()),
                ),
                error: (err, _) => Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: Text('Erro ao carregar tarefas: $err'),
                ),
                data: (plan) {
                  final visibleTop = _singleTaskMode && plan.topThree.isNotEmpty
                      ? [plan.topThree.first]
                      : plan.topThree;

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Barra de controle gentil: Só 1 tarefa (anti-paralisia) + Ajustar ordem
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          FilterChip(
                            selected: _singleTaskMode,
                            onSelected: (v) =>
                                setState(() => _singleTaskMode = v),
                            avatar: Icon(
                              _singleTaskMode
                                  ? Icons.center_focus_strong_rounded
                                  : Icons.center_focus_weak_rounded,
                              size: 16,
                            ),
                            label: const Text('Só 1 tarefa'),
                          ),
                          TextButton.icon(
                            onPressed: () =>
                                showCustomizeFocusSheet(context, plan),
                            icon: const Icon(Icons.tune_rounded, size: 17),
                            label: const Text('Ajustar foco'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),

                      if (visibleTop.isEmpty)
                        Container(
                          padding: const EdgeInsets.all(24),
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            borderRadius: BorderRadius.circular(28),
                          ),
                          child: Column(
                            children: [
                              const Icon(
                                Icons.check_circle_outline_rounded,
                                size: 34,
                                color: AppColors.urgencyLow,
                              ),
                              const SizedBox(height: 10),
                              Text(
                                'Tudo limpo por aqui',
                                style: text.titleMedium?.copyWith(
                                  color: AppColors.editorialLight,
                                ),
                              ),
                              const SizedBox(height: 4),
                              const Text(
                                'Use a barra acima para capturar uma tarefa sem complicação.',
                                textAlign: TextAlign.center,
                                style: TextStyle(color: AppColors.textSecondary),
                              ),
                            ],
                          ),
                        )
                      else ...[
                        for (final item in visibleTop)
                          _buildTaskItem(
                            context,
                            item,
                            plan.today,
                            activeCardId,
                          ),
                      ],

                      // Demais tarefas recolhidas (evita sobrecarga visual)
                      if (!_singleTaskMode && plan.remaining.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        InkWell(
                          borderRadius: BorderRadius.circular(18),
                          onTap: () => setState(
                            () => _showOtherTasks = !_showOtherTasks,
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: 10,
                              horizontal: 4,
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  _showOtherTasks
                                      ? Icons.expand_less_rounded
                                      : Icons.expand_more_rounded,
                                  color: AppColors.textSecondary,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  'Outras tarefas (${plan.remaining.length})',
                                  style: text.titleSmall?.copyWith(
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        if (_showOtherTasks)
                          for (final item in plan.remaining)
                            _buildTaskItem(
                              context,
                              item,
                              plan.today,
                              activeCardId,
                            ),
                      ],
                    ],
                  );
                },
              ),
            ] else ...[
              // Visão de Quadros (Trello / compartilhados)
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Quadros pessoais e compartilhados',
                      style: text.bodyMedium?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                  IconButton.filledTonal(
                    tooltip: 'Entrar por convite',
                    onPressed: _showJoinInviteDialog,
                    icon: const Icon(Icons.group_add_outlined),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    tooltip: 'Novo quadro',
                    onPressed: _showCreateBoardDialog,
                    icon: const Icon(Icons.add_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              boardsAsync.when(
                loading: () => const Center(
                  child: Padding(
                    padding: EdgeInsets.all(40),
                    child: CircularProgressIndicator(),
                  ),
                ),
                error: (err, _) => Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(AppRadii.card),
                  ),
                  child: Text('Erro ao carregar quadros: $err'),
                ),
                data: (boards) {
                  if (boards.isEmpty) {
                    return Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(AppRadii.card),
                      ),
                      child: Column(
                        children: [
                          const Text('Nenhum quadro ainda.'),
                          const SizedBox(height: 12),
                          FilledButton.icon(
                            onPressed: _showCreateBoardDialog,
                            icon: const Icon(Icons.add_rounded),
                            label: const Text('Criar meu primeiro quadro'),
                          ),
                        ],
                      ),
                    );
                  }
                  return Column(
                    children: [
                      for (final board in boards)
                        Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            borderRadius: BorderRadius.circular(24),
                          ),
                          child: ListTile(
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 8,
                            ),
                            leading: CircleAvatar(
                              backgroundColor: board.isPersonal
                                  ? AppColors.editorialYellow
                                  : AppColors.raid,
                              foregroundColor: AppColors.textOnCard,
                              child: Icon(
                                board.isPersonal
                                    ? Icons.shield_outlined
                                    : Icons.flag_outlined,
                                size: 20,
                              ),
                            ),
                            title: Text(
                              board.title,
                              style: text.titleMedium?.copyWith(
                                color: AppColors.editorialLight,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            subtitle: Text(
                              board.isPersonal ? 'Pessoal' : 'Compartilhado',
                              style: const TextStyle(
                                color: AppColors.textSecondary,
                              ),
                            ),
                            trailing: const Icon(
                              Icons.chevron_right_rounded,
                              color: AppColors.textSecondary,
                            ),
                            onTap: () => context.push('/boards/${board.id}'),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _TabChip extends StatelessWidget {
  const _TabChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? AppColors.editorialLight : Colors.transparent,
          borderRadius: BorderRadius.circular(AppRadii.pill),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? AppColors.textOnCard : AppColors.textSecondary,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}
