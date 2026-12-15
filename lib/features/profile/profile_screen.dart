import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/config/supabase_provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../today/providers/today_providers.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final session = ref.watch(currentSessionProvider);
    final profileAsync = ref.watch(userProfileProvider);
    final historyAsync = ref.watch(xpHistoryProvider);
    final email = session?.user.email ?? 'Acesso sem conta (dados locais)';

    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(userProfileProvider);
        ref.invalidate(xpHistoryProvider);
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 112),
        children: [
          Text('Perfil & XP', style: text.headlineMedium),
          const SizedBox(height: 6),
          Text(
            email,
            style: text.bodyMedium?.copyWith(color: AppColors.textSecondary),
          ),
          const SizedBox(height: 24),
          profileAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (err, _) => Text('Erro ao carregar perfil: $err'),
            data: (profile) {
              final progress = profile.levelProgress;
              final ratio = progress.neededForNext == 0
                  ? 0.0
                  : (progress.currentInLevel / progress.neededForNext).clamp(
                      0.0,
                      1.0,
                    );

              return Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(AppRadii.card),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      profile.name,
                      style: text.titleMedium?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        const Icon(Icons.auto_awesome, color: AppColors.xp),
                        const SizedBox(width: 8),
                        Text('Nível ${profile.level}', style: text.titleLarge),
                        const Spacer(),
                        Text(
                          '${progress.currentInLevel} / ${progress.neededForNext} XP',
                          style: text.labelLarge?.copyWith(color: AppColors.xp),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(AppRadii.pill),
                      child: LinearProgressIndicator(
                        value: ratio,
                        minHeight: 10,
                        backgroundColor: AppColors.surfaceHigh,
                        color: AppColors.xp,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Total acumulado: ${profile.xpTotal} XP',
                      style: text.labelSmall?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: 24),
          Text('Atividade recente de XP', style: text.titleLarge),
          const SizedBox(height: 12),
          historyAsync.when(
            loading: () => const Center(
              child: Padding(
                padding: EdgeInsets.all(20),
                child: CircularProgressIndicator(),
              ),
            ),
            error: (err, _) => Text('Erro ao carregar histórico: $err'),
            data: (events) {
              if (events.isEmpty) {
                return Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    'Conclua passos de checklist (+5 XP), cards (+20/+30 XP), Raids (×1,5) ou Pomodoros (+10 XP) para ver sua evolução aqui.',
                    style: text.bodyMedium?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                );
              }

              return Column(
                children: [
                  for (final ev in events)
                    Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: ListTile(
                        leading: Icon(
                          _iconForSource(ev.source),
                          color: _colorForSource(ev.source),
                        ),
                        title: Text(ev.label),
                        trailing: Text(
                          ev.amount >= 0 ? '+${ev.amount} XP' : '${ev.amount} XP',
                          style: text.labelLarge?.copyWith(
                            color: ev.amount >= 0
                                ? AppColors.xp
                                : AppColors.textSecondary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  IconData _iconForSource(String source) => switch (source) {
    'checklist_item' => Icons.checklist_rounded,
    'card' => Icons.bolt_rounded,
    'raid' => Icons.flag_outlined,
    'pomodoro' => Icons.local_fire_department_rounded,
    'daily_bonus' => Icons.auto_awesome,
    _ => Icons.undo_rounded,
  };

  Color _colorForSource(String source) => switch (source) {
    'checklist_item' => AppColors.urgencyLow,
    'card' => AppColors.urgencyHigh,
    'raid' => AppColors.raid,
    'pomodoro' => AppColors.xp,
    'daily_bonus' => AppColors.xp,
    _ => AppColors.textSecondary,
  };
}
