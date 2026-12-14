import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/config/supabase_provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final session = ref.watch(currentSessionProvider);
    final email = session?.user.email ?? 'Modo preview';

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
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(AppRadii.card),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.auto_awesome, color: AppColors.xp),
                  const SizedBox(width: 8),
                  Text('Nível 1', style: text.titleLarge),
                  const Spacer(),
                  Text(
                    '0 / 100 XP',
                    style: text.labelLarge?.copyWith(color: AppColors.xp),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              ClipRRect(
                borderRadius: BorderRadius.circular(AppRadii.pill),
                child: const LinearProgressIndicator(
                  value: 0.08,
                  minHeight: 10,
                  backgroundColor: AppColors.surfaceHigh,
                  color: AppColors.xp,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
