import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../pomodoro/providers/pomodoro_providers.dart';
import '../today/providers/today_providers.dart';

enum StatsPeriod { week, month }

class StatsScreen extends ConsumerStatefulWidget {
  const StatsScreen({this.initialPeriod = StatsPeriod.month, super.key});

  final StatsPeriod initialPeriod;

  @override
  ConsumerState<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends ConsumerState<StatsScreen> {
  late StatsPeriod _period;

  @override
  void initState() {
    super.initState();
    _period = widget.initialPeriod;
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final statsAsync = ref.watch(jobStatsProvider);
    final profileAsync = ref.watch(userProfileProvider);
    final historyAsync = ref.watch(xpHistoryProvider);
    final pomoState = ref.watch(pomodoroControllerProvider).asData?.value;

    final now = DateTime.now();
    final daysInMonth = DateTime(now.year, now.month + 1, 0).day;
    final monthPct = ((now.day / daysInMonth) * 100).round().clamp(1, 100);
    final weekPct = ((now.weekday / 7) * 100).round().clamp(1, 100);
    final activePct = _period == StatsPeriod.month ? monthPct : weekPct;

    final stats = statsAsync.asData?.value;
    final counters = _period == StatsPeriod.month ? stats?.month : stats?.week;
    final todoCount = counters?.todoCount ?? 0;
    final doingCount = counters?.doingCount ?? 0;
    final doneCount = counters?.doneCount ?? 0;
    final totalJobs = todoCount + doingCount + doneCount;
    final completionRate = totalJobs == 0
        ? 0
        : ((doneCount / totalJobs) * 100).round();

    final profile = profileAsync.asData?.value;
    final focusToday = pomoState?.completedFocusToday ?? 0;

    return Scaffold(
      backgroundColor: AppColors.editorialBg,
      appBar: AppBar(
        backgroundColor: AppColors.editorialBg,
        foregroundColor: AppColors.editorialLight,
        title: const Text('Estatísticas'),
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(jobStatsProvider);
          ref.invalidate(userProfileProvider);
          ref.invalidate(xpHistoryProvider);
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
          children: [
            // Card azul principal — Progresso do período + seletor Semana | Mês
            Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                color: AppColors.editorialBlue,
                borderRadius: BorderRadius.circular(32),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: const BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.show_chart_rounded,
                          color: AppColors.textOnCard,
                          size: 20,
                        ),
                      ),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          color: Colors.transparent,
                          border: Border.all(
                            color: AppColors.textOnCard.withValues(alpha: 0.35),
                          ),
                          borderRadius: BorderRadius.circular(AppRadii.pill),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _PeriodPill(
                              label: 'Semana',
                              selected: _period == StatsPeriod.week,
                              onTap: () =>
                                  setState(() => _period = StatsPeriod.week),
                            ),
                            _PeriodPill(
                              label: 'Mês',
                              selected: _period == StatsPeriod.month,
                              onTap: () =>
                                  setState(() => _period = StatsPeriod.month),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _period == StatsPeriod.month
                                  ? 'Mês em andamento'
                                  : 'Semana em andamento',
                              style: text.labelLarge?.copyWith(
                                color: AppColors.textOnCard.withValues(
                                  alpha: 0.72,
                                ),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              _period == StatsPeriod.month
                                  ? 'Dia ${now.day} de $daysInMonth'
                                  : 'Dia ${now.weekday} de 7',
                              style: text.headlineSmall?.copyWith(
                                color: AppColors.textOnCard,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        '$activePct%',
                        style: text.displayMedium?.copyWith(
                          color: AppColors.textOnCard,
                          fontWeight: FontWeight.w400,
                          height: 1.0,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(AppRadii.pill),
                    child: LinearProgressIndicator(
                      value: activePct / 100,
                      minHeight: 8,
                      backgroundColor: AppColors.textOnCard.withValues(
                        alpha: 0.14,
                      ),
                      color: AppColors.textOnCard,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),

            // Contadores objetivos de Jobs (sem culpa)
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: AppColors.editorialLight,
                borderRadius: BorderRadius.circular(30),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        'Jobs no período',
                        style: text.titleMedium?.copyWith(
                          color: AppColors.textOnCard,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.textOnCard.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(AppRadii.pill),
                        ),
                        child: Text(
                          '$completionRate% entregues',
                          style: text.labelSmall?.copyWith(
                            color: AppColors.textOnCard,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: _CounterBox(
                          label: 'A fazer',
                          value: todoCount,
                          accent: AppColors.editorialYellow,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _CounterBox(
                          label: 'Fazendo',
                          value: doingCount,
                          accent: AppColors.editorialBlue,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _CounterBox(
                          label: 'Feitos',
                          value: doneCount,
                          accent: AppColors.urgencyLow,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),

            // Bloco amarelo — Ritmo de Foco e XP
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: AppColors.editorialYellow,
                borderRadius: BorderRadius.circular(30),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.timer_outlined,
                        color: AppColors.textOnCard,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Ritmo de foco & XP',
                        style: text.titleMedium?.copyWith(
                          color: AppColors.textOnCard,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '$focusToday',
                              style: text.headlineMedium?.copyWith(
                                color: AppColors.textOnCard,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              'Pomodoros hoje',
                              style: text.labelMedium?.copyWith(
                                color: AppColors.textOnCard.withValues(
                                  alpha: 0.72,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Nível ${profile?.level ?? 1}',
                              style: text.headlineMedium?.copyWith(
                                color: AppColors.textOnCard,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              '${profile?.xpTotal ?? 0} XP acumulados',
                              style: text.labelMedium?.copyWith(
                                color: AppColors.textOnCard.withValues(
                                  alpha: 0.72,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Progresso real é constância gentil — cada bloco concluído já conta.',
                    style: text.bodySmall?.copyWith(
                      color: AppColors.textOnCard.withValues(alpha: 0.78),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Histórico recente de XP
            Text(
              'Conquistas recentes',
              style: text.titleMedium?.copyWith(
                color: AppColors.editorialLight,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            historyAsync.when(
              loading: () => const Padding(
                padding: EdgeInsets.all(20),
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (_, _) => const SizedBox.shrink(),
              data: (events) {
                if (events.isEmpty) {
                  return Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: const Text(
                      'Conclua um passo, tarefa ou Pomodoro para ver seu histórico aqui.',
                      style: TextStyle(color: AppColors.textSecondary),
                    ),
                  );
                }
                return Column(
                  children: [
                    for (final e in events.take(6))
                      Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                e.label,
                                style: text.bodyMedium?.copyWith(
                                  color: AppColors.editorialLight,
                                ),
                              ),
                            ),
                            Text(
                              '${e.amount >= 0 ? '+' : ''}${e.amount} XP',
                              style: text.labelLarge?.copyWith(
                                color: e.amount >= 0
                                    ? AppColors.urgencyLow
                                    : AppColors.textSecondary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                );
              },
            ),
          ],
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
    return GestureDetector(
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
            color: selected ? Colors.white : AppColors.textOnCard,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class _CounterBox extends StatelessWidget {
  const _CounterBox({
    required this.label,
    required this.value,
    required this.accent,
  });

  final String label;
  final int value;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$value',
            style: text.headlineSmall?.copyWith(
              color: AppColors.textOnCard,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: text.labelSmall?.copyWith(
              color: AppColors.textOnCard.withValues(alpha: 0.78),
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
