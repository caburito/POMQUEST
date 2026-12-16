import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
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
    final userName = profileAsync.asData?.value.name ?? 'Aventureiro';
    final initials = userName.isNotEmpty ? userName[0].toUpperCase() : 'A';

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 8,
        title: Row(
          children: [
            CircleAvatar(
              radius: 20,
              backgroundColor: AppColors.xp,
              foregroundColor: AppColors.textOnCard,
              child: Text(
                initials,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 16,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    userName,
                    style: text.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    email,
                    style: text.labelSmall?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Configurações',
            onPressed: () => context.push('/settings'),
            icon: const Icon(Icons.settings_outlined),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(userProfileProvider);
          ref.invalidate(xpHistoryProvider);
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 112),
          children: [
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
                final missing = (progress.neededForNext -
                        progress.currentInLevel)
                    .clamp(0, 99999);

                return Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: AppColors.urgencyMedium,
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
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Nível ${profile.level}',
                            style: text.titleLarge?.copyWith(
                              color: AppColors.textOnCard,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            '${progress.currentInLevel} / ${progress.neededForNext} XP',
                            style: text.labelLarge?.copyWith(
                              color: AppColors.textOnCard,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(AppRadii.pill),
                        child: LinearProgressIndicator(
                          value: ratio,
                          minHeight: 10,
                          backgroundColor: AppColors.textOnCard.withValues(
                            alpha: 0.16,
                          ),
                          color: AppColors.textOnCard,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'Faltam $missing XP para o nível ${profile.level + 1} · Total: ${profile.xpTotal} XP',
                        style: text.labelSmall?.copyWith(
                          color: AppColors.textOnCard.withValues(alpha: 0.78),
                          fontWeight: FontWeight.w600,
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
                            ev.amount >= 0
                                ? '+${ev.amount} XP'
                                : '${ev.amount} XP',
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
