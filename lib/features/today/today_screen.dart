import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/config/daily_messages.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../boards/widgets/interactive_quest_card.dart';
import 'models/today_models.dart';
import 'providers/today_providers.dart';
import 'widgets/customize_focus_sheet.dart';
import 'widgets/today_focus_card_tile.dart';

enum _StatsPeriod { week, month }

class TodayScreen extends ConsumerStatefulWidget {
  const TodayScreen({super.key});

  @override
  ConsumerState<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends ConsumerState<TodayScreen> {
  final _scrollCtrl = ScrollController();
  final _urgenciesKey = GlobalKey();
  bool _showRemaining = false;
  bool _introHolding = false;
  Timer? _introTimer;
  _StatsPeriod _statsPeriod = _StatsPeriod.month;

  @override
  void dispose() {
    _introTimer?.cancel();
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _ensureIntroScheduled({
    required bool shouldShowRitual,
    required bool calmMode,
  }) {
    if (!shouldShowRitual) {
      _introHolding = false;
      return;
    }
    if (calmMode) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          ref.read(ritualSeenDayProvider.notifier).markSeenToday();
        }
      });
      return;
    }
    if (_introTimer != null) return;
    _introHolding = true;
    _introTimer = Timer(const Duration(milliseconds: 1400), () {
      if (!mounted) return;
      setState(() => _introHolding = false);
      ref.read(ritualSeenDayProvider.notifier).markSeenToday();
    });
  }

  void _skipIntro() {
    _introTimer?.cancel();
    _introTimer = null;
    if (mounted) setState(() => _introHolding = false);
    ref.read(ritualSeenDayProvider.notifier).markSeenToday();
  }

  void _replayIntro() {
    _introTimer?.cancel();
    _introTimer = null;
    ref.read(ritualSeenDayProvider.notifier).replayRitual();
    setState(() => _introHolding = true);
    _introTimer = Timer(const Duration(milliseconds: 1400), () {
      if (!mounted) return;
      setState(() => _introHolding = false);
      ref.read(ritualSeenDayProvider.notifier).markSeenToday();
    });
  }

  void _openCard(TodayTaskItem item) {
    context.push('/boards/${item.boardId}/cards/${item.card.id}');
  }

  void _scrollToUrgencies() {
    final ctx = _urgenciesKey.currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(
        ctx,
        duration: const Duration(milliseconds: 420),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final planAsync = ref.watch(dailyFocusPlanProvider);
    final profileAsync = ref.watch(userProfileProvider);
    final statsAsync = ref.watch(jobStatsProvider);
    final seenDay = ref.watch(ritualSeenDayProvider);
    final calmMode = ref.watch(calmModeProvider);
    final todayKey = RitualSeenDayNotifier.todayKey();

    final ritualEnabled = profileAsync.maybeWhen(
      data: (p) => p.dailyRitualEnabled,
      orElse: () => true,
    );

    return planAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (err, _) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Erro ao carregar seu dia: $err'),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: () => ref.invalidate(dailyFocusPlanProvider),
                child: const Text('Tentar novamente'),
              ),
            ],
          ),
        ),
      ),
      data: (plan) {
        final shouldShowRitual = ritualEnabled && seenDay != todayKey;
        _ensureIntroScheduled(
          shouldShowRitual: shouldShowRitual,
          calmMode: calmMode,
        );

        final profile = profileAsync.asData?.value;
        final stats = statsAsync.asData?.value;
        final userName = profile?.name ?? 'Aventureiro';
        final dailyMessage = DailyMessages.forDay(plan.today);

        // Fase 1 da entrada calma: tela cheia off-white só com a mensagem de boas-vindas
        if (_introHolding && shouldShowRitual) {
          return _FullScreenCalmHello(
            userName: userName,
            dailyMessage: dailyMessage,
            onSkip: _skipIntro,
          );
        }

        return _buildEditorialHome(
          context: context,
          plan: plan,
          profile: profile,
          stats: stats,
          userName: userName,
          dailyMessage: dailyMessage,
          calmMode: calmMode,
        );
      },
    );
  }

  Widget _buildEditorialHome({
    required BuildContext context,
    required DailyFocusPlan plan,
    required UserProfileSummary? profile,
    required PeriodJobStats? stats,
    required String userName,
    required String dailyMessage,
    required bool calmMode,
  }) {
    final text = Theme.of(context).textTheme;
    final progress = profile?.levelProgress;
    final missingXp = progress == null
        ? 100
        : (progress.neededForNext - progress.currentInLevel).clamp(0, 99999);
    final xpRatio = (progress == null || progress.neededForNext == 0)
        ? 0.0
        : (progress.currentInLevel / progress.neededForNext).clamp(0.0, 1.0);

    final now = plan.today;
    final daysInMonth = DateTime(now.year, now.month + 1, 0).day;
    final monthPct = ((now.day / daysInMonth) * 100).round().clamp(1, 100);
    final weekPct = ((now.weekday / 7) * 100).round().clamp(1, 100);

    final activeCounters = _statsPeriod == _StatsPeriod.week
        ? (stats?.week ??
              const JobCounters(todoCount: 0, doingCount: 0, doneCount: 0))
        : (stats?.month ??
              const JobCounters(todoCount: 0, doingCount: 0, doneCount: 0));

    final animDuration = calmMode
        ? Duration.zero
        : const Duration(milliseconds: 480);

    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(dailyFocusPlanProvider);
        ref.invalidate(userProfileProvider);
        ref.invalidate(jobStatsProvider);
      },
      child: ListView(
        controller: _scrollCtrl,
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 112),
        children: [
          // 1) Cartão off-white editorial ("Olá, [Nome]" + mensagem diária)
          TweenAnimationBuilder<double>(
            tween: Tween(begin: calmMode ? 1.0 : 0.0, end: 1.0),
            duration: animDuration,
            curve: Curves.easeOutCubic,
            builder: (context, value, child) => Transform.translate(
              offset: Offset(0, (1 - value) * 28),
              child: Opacity(opacity: value, child: child),
            ),
            child: Container(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
              decoration: BoxDecoration(
                color: AppColors.textPrimary, // off-white quente #F4F1EA
                borderRadius: BorderRadius.circular(32),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      // Ícone topo esquerdo -> Perfil
                      Material(
                        color: AppColors.textOnCard,
                        shape: const CircleBorder(),
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: () => context.push('/profile'),
                          child: const SizedBox(
                            width: 40,
                            height: 40,
                            child: Icon(
                              Icons.person_rounded,
                              color: AppColors.textPrimary,
                              size: 20,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      // Ícone/pílula topo direito -> Nível & XP faltante
                      Expanded(
                        child: Align(
                          alignment: Alignment.centerRight,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(AppRadii.pill),
                            onTap: () => context.push('/profile'),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.textOnCard.withValues(
                                  alpha: 0.08,
                                ),
                                borderRadius: BorderRadius.circular(
                                  AppRadii.pill,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.auto_awesome,
                                    size: 15,
                                    color: AppColors.textOnCard,
                                  ),
                                  const SizedBox(width: 6),
                                  Flexible(
                                    child: Text(
                                      'Nv. ${profile?.level ?? 1} · faltam $missingXp XP',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: text.labelMedium?.copyWith(
                                        color: AppColors.textOnCard,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Text(
                    'Um passo de cada vez · ${now.day.toString().padLeft(2, '0')}/${now.month.toString().padLeft(2, '0')}',
                    style: text.labelMedium?.copyWith(
                      color: AppColors.textOnCard.withValues(alpha: 0.6),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Olá, $userName',
                    style: text.displaySmall?.copyWith(
                      color: AppColors.textOnCard,
                      fontWeight: FontWeight.w700,
                      height: 1.08,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    dailyMessage,
                    style: text.titleMedium?.copyWith(
                      color: AppColors.textOnCard.withValues(alpha: 0.78),
                      height: 1.3,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            _LightPillChip(
                              label: '${plan.topThree.length} urgências',
                              onTap: _scrollToUrgencies,
                            ),
                            _LightPillChip(
                              label: 'Ajustar',
                              onTap: () =>
                                  showCustomizeFocusSheet(context, plan),
                            ),
                            _LightPillChip(
                              label: 'Rever',
                              onTap: _replayIntro,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Material(
                        color: AppColors.textOnCard,
                        shape: const CircleBorder(),
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: _scrollToUrgencies,
                          child: const SizedBox(
                            width: 40,
                            height: 40,
                            child: Icon(
                              Icons.north_east_rounded,
                              color: AppColors.textPrimary,
                              size: 20,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),

          // 2) Card Amarelo — Barra de progresso de XP
          TweenAnimationBuilder<double>(
            tween: Tween(begin: calmMode ? 1.0 : 0.0, end: 1.0),
            duration: calmMode
                ? Duration.zero
                : const Duration(milliseconds: 560),
            curve: Curves.easeOutCubic,
            builder: (context, value, child) => Transform.translate(
              offset: Offset(0, (1 - value) * 36),
              child: Opacity(opacity: value, child: child),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(AppRadii.card),
              onTap: () => context.push('/profile'),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 16,
                ),
                decoration: BoxDecoration(
                  color: AppColors.urgencyMedium, // amarelo #FFD45C
                  borderRadius: BorderRadius.circular(AppRadii.card),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.shield_outlined,
                          color: AppColors.textOnCard,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Nível ${profile?.level ?? 1} · ${profile?.xpTotal ?? 0} XP',
                            style: text.titleSmall?.copyWith(
                              color: AppColors.textOnCard,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        Text(
                          'Faltam $missingXp XP',
                          style: text.labelMedium?.copyWith(
                            color: AppColors.textOnCard.withValues(alpha: 0.78),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(AppRadii.pill),
                      child: LinearProgressIndicator(
                        value: xpRatio,
                        minHeight: 8,
                        backgroundColor: AppColors.textOnCard.withValues(
                          alpha: 0.16,
                        ),
                        color: AppColors.textOnCard,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),

          // 3) Card Azul — Seletor Semana / Mês + Contadores de Jobs + % do mês concluído
          TweenAnimationBuilder<double>(
            tween: Tween(begin: calmMode ? 1.0 : 0.0, end: 1.0),
            duration: calmMode
                ? Duration.zero
                : const Duration(milliseconds: 640),
            curve: Curves.easeOutCubic,
            builder: (context, value, child) => Transform.translate(
              offset: Offset(0, (1 - value) * 44),
              child: Opacity(opacity: value, child: child),
            ),
            child: Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: const Color(0xFFA4E3F3),
                borderRadius: BorderRadius.circular(AppRadii.card),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: AppColors.textPrimary.withValues(alpha: 0.75),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.show_chart_rounded,
                          size: 18,
                          color: AppColors.textOnCard,
                        ),
                      ),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          color: AppColors.textOnCard.withValues(alpha: 0.10),
                          borderRadius: BorderRadius.circular(AppRadii.pill),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _PeriodPill(
                              label: 'Semana',
                              selected: _statsPeriod == _StatsPeriod.week,
                              onTap: () => setState(
                                () => _statsPeriod = _StatsPeriod.week,
                              ),
                            ),
                            _PeriodPill(
                              label: 'Mês',
                              selected: _statsPeriod == _StatsPeriod.month,
                              onTap: () => setState(
                                () => _statsPeriod = _StatsPeriod.month,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _statsPeriod == _StatsPeriod.month
                                  ? 'Resumo do mês · dia ${now.day}/$daysInMonth'
                                  : 'Resumo da semana · dia ${now.weekday}/7',
                              style: text.labelMedium?.copyWith(
                                color: AppColors.textOnCard.withValues(
                                  alpha: 0.7,
                                ),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 12,
                              runSpacing: 6,
                              children: [
                                _JobStatNumber(
                                  label: 'A fazer',
                                  value: activeCounters.todoCount,
                                ),
                                _JobStatNumber(
                                  label: 'Fazendo',
                                  value: activeCounters.doingCount,
                                ),
                                _JobStatNumber(
                                  label: 'Feitos',
                                  value: activeCounters.doneCount,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${_statsPeriod == _StatsPeriod.month ? monthPct : weekPct}%',
                        style: text.displaySmall?.copyWith(
                          color: AppColors.textOnCard,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          // 4) Seção das 3 urgências do dia
          const SizedBox(height: 24),
          Row(
            key: _urgenciesKey,
            children: [
              Expanded(
                child: Text('3 urgências de hoje', style: text.titleLarge),
              ),
              if (plan.allEligible.isNotEmpty)
                TextButton(
                  onPressed: () => showCustomizeFocusSheet(context, plan),
                  child: const Text('Ajustar'),
                ),
            ],
          ),
          const SizedBox(height: 10),
          if (plan.topThree.isEmpty)
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(AppRadii.card),
              ),
              child: Column(
                children: [
                  const Icon(
                    Icons.wb_sunny_outlined,
                    size: 40,
                    color: AppColors.urgencyLow,
                  ),
                  const SizedBox(height: 10),
                  Text('Tudo tranquilo por aqui', style: text.titleLarge),
                  const SizedBox(height: 6),
                  Text(
                    'Adicione tarefas na aba Tarefas ou agende no Calendário.',
                    textAlign: TextAlign.center,
                    style: text.bodyMedium?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 14),
                  FilledButton.icon(
                    onPressed: () => context.go('/boards'),
                    icon: const Icon(Icons.view_kanban_rounded),
                    label: const Text('Ir para Tarefas'),
                  ),
                ],
              ),
            )
          else ...[
            for (var i = 0; i < plan.topThree.length; i++) ...[
              InteractiveQuestCard(
                card: plan.topThree[i].card,
                boardId: plan.topThree[i].boardId,
                onOpen: () => _openCard(plan.topThree[i]),
                child: TodayFocusCardTile(
                  item: plan.topThree[i],
                  today: plan.today,
                  rank: i + 1,
                  onTap: () => _openCard(plan.topThree[i]),
                ),
              ),
              const SizedBox(height: 12),
            ],
          ],
          if (plan.remaining.isNotEmpty) ...[
            const SizedBox(height: 6),
            Material(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(20),
              child: InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: () => setState(() => _showRemaining = !_showRemaining),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 14,
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.layers_outlined,
                        size: 20,
                        color: AppColors.textSecondary,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Outras tarefas guardadas (${plan.remaining.length})',
                          style: text.titleSmall?.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                      Icon(
                        _showRemaining
                            ? Icons.expand_less_rounded
                            : Icons.expand_more_rounded,
                        color: AppColors.textSecondary,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (_showRemaining) ...[
              const SizedBox(height: 12),
              for (final extra in plan.remaining) ...[
                InteractiveQuestCard(
                  card: extra.card,
                  boardId: extra.boardId,
                  onOpen: () => _openCard(extra),
                  child: TodayFocusCardTile(
                    item: extra,
                    today: plan.today,
                    onTap: () => _openCard(extra),
                  ),
                ),
                const SizedBox(height: 12),
              ],
            ],
          ],
        ],
      ),
    );
  }
}

/// Tela cheia calma inicial (off-white quente, sem menus) exibindo apenas "Olá" + mensagem do dia.
class _FullScreenCalmHello extends StatelessWidget {
  const _FullScreenCalmHello({
    required this.userName,
    required this.dailyMessage,
    required this.onSkip,
  });

  final String userName;
  final String dailyMessage;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;

    return ColoredBox(
      color: AppColors.textPrimary,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Align(
                alignment: Alignment.topRight,
                child: TextButton(
                  onPressed: onSkip,
                  child: const Text(
                    'Pular',
                    style: TextStyle(color: AppColors.textOnCard),
                  ),
                ),
              ),
              Expanded(
                child: Center(
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0.0, end: 1.0),
                    duration: const Duration(milliseconds: 700),
                    curve: Curves.easeOutCubic,
                    builder: (context, value, child) => Opacity(
                      opacity: value,
                      child: Transform.translate(
                        offset: Offset(0, (1 - value) * 20),
                        child: child,
                      ),
                    ),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 420),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Um passo de cada vez',
                            style: text.labelLarge?.copyWith(
                              color: AppColors.textOnCard.withValues(
                                alpha: 0.55,
                              ),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'Olá, $userName',
                            style: text.displayMedium?.copyWith(
                              color: AppColors.textOnCard,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            dailyMessage,
                            style: text.headlineSmall?.copyWith(
                              color: AppColors.textOnCard.withValues(
                                alpha: 0.78,
                              ),
                              height: 1.3,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LightPillChip extends StatelessWidget {
  const _LightPillChip({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(AppRadii.pill),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: AppColors.textOnCard.withValues(alpha: 0.07),
          borderRadius: BorderRadius.circular(AppRadii.pill),
        ),
        child: Text(
          label,
          style: const TextStyle(
            color: AppColors.textOnCard,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class _PeriodPill extends StatelessWidget {
  const _PeriodPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(AppRadii.pill),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? AppColors.textOnCard : Colors.transparent,
          borderRadius: BorderRadius.circular(AppRadii.pill),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? AppColors.textPrimary : AppColors.textOnCard,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class _JobStatNumber extends StatelessWidget {
  const _JobStatNumber({required this.label, required this.value});

  final String label;
  final int value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '$value',
          style: const TextStyle(
            color: AppColors.textOnCard,
            fontSize: 18,
            fontWeight: FontWeight.w800,
          ),
        ),
        Text(
          label,
          style: TextStyle(
            color: AppColors.textOnCard.withValues(alpha: 0.72),
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}
