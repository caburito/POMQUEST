import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/config/supabase_provider.dart';
import '../../core/theme/app_colors.dart';
import '../today/providers/today_providers.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final isPreview = ref.watch(previewModeProvider);
    final profileAsync = ref.watch(userProfileProvider);
    final ritualEnabled = profileAsync.maybeWhen(
      data: (p) => p.dailyRitualEnabled,
      orElse: () => true,
    );

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 112),
      children: [
        Text('Configurações', style: text.headlineMedium),
        const SizedBox(height: 20),
        ListTile(
          tileColor: AppColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          leading: const Icon(Icons.timer_outlined, color: AppColors.xp),
          title: const Text('Pomodoro'),
          subtitle: const Text('25 min foco · 5 min pausa · 15 min pausa longa'),
        ),
        const SizedBox(height: 12),
        SwitchListTile(
          tileColor: AppColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          secondary: const Icon(
            Icons.wb_sunny_outlined,
            color: AppColors.urgencyMedium,
          ),
          title: const Text('Ritual "Um passo de cada vez"'),
          subtitle: const Text('Animação calmante na primeira abertura do dia'),
          value: ritualEnabled,
          onChanged: (value) async {
            await ref
                .read(todayRepositoryProvider)
                .setDailyRitualEnabled(value);
            ref.invalidate(userProfileProvider);
          },
        ),
        const SizedBox(height: 24),
        OutlinedButton.icon(
          onPressed: () async {
            if (isPreview) {
              ref.read(previewModeProvider.notifier).exit();
            } else {
              await ref.read(authRepositoryProvider).signOut();
            }
          },
          icon: const Icon(Icons.logout_rounded),
          label: Text(isPreview ? 'Voltar para tela de login' : 'Sair'),
        ),
      ],
    );
  }
}
