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
    final email = session?.user.email ?? 'Acesso sem conta (dados locais)';

    return ListView(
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
                ],
              ),
            );
          },
        ),
      ],
    );
  }
}
