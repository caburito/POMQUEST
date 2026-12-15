import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../boards/widgets/interactive_quest_card.dart';
import 'models/today_models.dart';
import 'providers/today_providers.dart';
import 'widgets/customize_focus_sheet.dart';
import 'widgets/daily_ritual_overlay.dart';
import 'widgets/today_focus_card_tile.dart';

class TodayScreen extends ConsumerStatefulWidget {
  const TodayScreen({super.key});

  @override
  ConsumerState<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends ConsumerState<TodayScreen> {
  bool _showRemaining = false;

  void _openCard(TodayTaskItem item) {
    context.push('/boards/${item.boardId}/cards/${item.card.id}');
  }

  @override
  Widget build(BuildContext context) {
    final planAsync = ref.watch(dailyFocusPlanProvider);
    final profileAsync = ref.watch(userProfileProvider);
    final seenDay = ref.watch(ritualSeenDayProvider);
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

        if (shouldShowRitual) {
          return DailyRitualOverlay(
            plan: plan,
            onFinish: () =>
                ref.read(ritualSeenDayProvider.notifier).markSeenToday(),
            onCustomize: () async {
              ref.read(ritualSeenDayProvider.notifier).markSeenToday();
              await showCustomizeFocusSheet(context, plan);
            },
            onOpenCard: (item) {
              ref.read(ritualSeenDayProvider.notifier).markSeenToday();
              _openCard(item);
            },
          );
        }

        return _buildMainTodayView(context, plan, profileAsync.asData?.value);
      },
    );
  }

  Widget _buildMainTodayView(
    BuildContext context,
    DailyFocusPlan plan,
    UserProfileSummary? profile,
  ) {
    final text = Theme.of(context).textTheme;

    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(dailyFocusPlanProvider);
        ref.invalidate(userProfileProvider);
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 112),
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Um passo de cada vez', style: text.headlineMedium),
                    const SizedBox(height: 4),
                    Text(
                      plan.customized
                          ? 'Suas 3 prioridades (ordem personalizada)'
                          : 'Suas 3 urgências do dia (atrasadas primeiro)',
                      style: text.bodyMedium?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              if (profile != null)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(AppRadii.pill),
                    border: Border.all(color: AppColors.outline),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.auto_awesome,
                        size: 16,
                        color: AppColors.xp,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'Nv. ${profile.level} · ${profile.xpTotal} XP',
                        style: text.labelMedium?.copyWith(
                          color: AppColors.xp,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: [
              if (plan.allEligible.isNotEmpty)
                ActionChip(
                  avatar: const Icon(Icons.tune_rounded, size: 17),
                  label: const Text('Ajustar as 3 do dia'),
                  onPressed: () => showCustomizeFocusSheet(context, plan),
                ),
              ActionChip(
                avatar: const Icon(Icons.self_improvement_rounded, size: 17),
                label: const Text('Rever ritual'),
                onPressed: () =>
                    ref.read(ritualSeenDayProvider.notifier).replayRitual(),
              ),
            ],
          ),
          const SizedBox(height: 20),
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
                    size: 44,
                    color: AppColors.urgencyLow,
                  ),
                  const SizedBox(height: 12),
                  Text('Tudo tranquilo por aqui', style: text.titleLarge),
                  const SizedBox(height: 6),
                  Text(
                    'Adicione tarefas em um quadro para que suas 3 urgências apareçam aqui.',
                    textAlign: TextAlign.center,
                    style: text.bodyMedium?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: () => context.go('/boards'),
                    icon: const Icon(Icons.view_kanban_rounded),
                    label: const Text('Ir para meus quadros'),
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
              const SizedBox(height: 14),
            ],
          ],
          if (plan.remaining.isNotEmpty) ...[
            const SizedBox(height: 8),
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
