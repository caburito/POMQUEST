import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/config/supabase_provider.dart';
import '../../core/theme/app_colors.dart';
import '../pomodoro/providers/pomodoro_providers.dart';
import '../pomodoro/widgets/pomodoro_settings_sheet.dart';
import '../today/providers/today_providers.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  Future<void> _showChangeEmailDialog(
    BuildContext context,
    WidgetRef ref,
    String currentEmail,
  ) async {
    final ctrl = TextEditingController(text: currentEmail);
    final formKey = GlobalKey<FormState>();

    final newEmail = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Alterar e-mail'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Após confirmar, seu login passará a usar o novo endereço de e-mail.',
                style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: ctrl,
                autofocus: true,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(labelText: 'Novo e-mail'),
                validator: (v) {
                  final text = (v ?? '').trim();
                  if (text.isEmpty || !text.contains('@')) {
                    return 'Informe um e-mail válido';
                  }
                  if (text == currentEmail) {
                    return 'Informe um e-mail diferente do atual';
                  }
                  return null;
                },
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () {
              if (formKey.currentState!.validate()) {
                Navigator.of(ctx).pop(ctrl.text.trim());
              }
            },
            child: const Text('Salvar e-mail'),
          ),
        ],
      ),
    );
    ctrl.dispose();

    if (newEmail == null || !context.mounted) return;
    try {
      await ref.read(authRepositoryProvider).updateEmail(newEmail);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Solicitação enviada para $newEmail. Confirme no e-mail caso solicitado.',
            ),
          ),
        );
      }
    } on AuthException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.message)));
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao atualizar e-mail: $e')),
        );
      }
    }
  }

  Future<void> _showChangePasswordDialog(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final passCtrl = TextEditingController();
    final confirmCtrl = TextEditingController();
    final formKey = GlobalKey<FormState>();

    final newPassword = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Alterar senha'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: passCtrl,
                autofocus: true,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Nova senha (mín. 6 caracteres)',
                ),
                validator: (v) => (v == null || v.length < 6)
                    ? 'A nova senha deve ter pelo menos 6 caracteres'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: confirmCtrl,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Confirmar nova senha',
                ),
                validator: (v) =>
                    v != passCtrl.text ? 'As senhas não conferem' : null,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () {
              if (formKey.currentState!.validate()) {
                Navigator.of(ctx).pop(passCtrl.text);
              }
            },
            child: const Text('Salvar senha'),
          ),
        ],
      ),
    );
    passCtrl.dispose();
    confirmCtrl.dispose();

    if (newPassword == null || !context.mounted) return;
    try {
      await ref.read(authRepositoryProvider).updatePassword(newPassword);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Senha atualizada com sucesso!')),
        );
      }
    } on AuthException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.message)));
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao atualizar senha: $e')),
        );
      }
    }
  }

  String _reminderLabel(int minutes) {
    if (minutes <= 0) return 'Desativado';
    if (minutes == 60) return '1 hora antes da entrega';
    if (minutes == 120) return '2 horas antes da entrega';
    return '$minutes min antes da entrega';
  }

  Future<void> _showReminderPicker(
    BuildContext context,
    WidgetRef ref,
    int currentMinutes,
  ) async {
    const options = [
      (minutes: 0, label: 'Desativado'),
      (minutes: 15, label: '15 min antes'),
      (minutes: 30, label: '30 min antes'),
      (minutes: 60, label: '1 hora antes (padrão)'),
      (minutes: 120, label: '2 horas antes'),
    ];

    final picked = await showDialog<int>(
      context: context,
      builder: (ctx) => SimpleDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Lembrete antes da entrega'),
        children: [
          for (final opt in options)
            SimpleDialogOption(
              onPressed: () => Navigator.of(ctx).pop(opt.minutes),
              child: Row(
                children: [
                  Icon(
                    opt.minutes == currentMinutes
                        ? Icons.radio_button_checked_rounded
                        : Icons.radio_button_unchecked_rounded,
                    size: 18,
                    color: opt.minutes == currentMinutes
                        ? AppColors.xp
                        : AppColors.textSecondary,
                  ),
                  const SizedBox(width: 10),
                  Text(opt.label),
                ],
              ),
            ),
        ],
      ),
    );

    if (picked == null) return;
    await ref.read(todayRepositoryProvider).setDeadlineReminderMinutes(picked);
    ref.invalidate(userProfileProvider);
    ref.invalidate(dailyFocusPlanProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final isPreview = ref.watch(previewModeProvider);
    final session = ref.watch(currentSessionProvider);
    final profileAsync = ref.watch(userProfileProvider);
    final pomoAsync = ref.watch(pomodoroControllerProvider);
    final pomoSummary = pomoAsync.maybeWhen(
      data: (v) => v.settings.summaryLabel,
      orElse: () => '25 min foco · 5 min pausa · 15 min pausa longa',
    );
    final ritualEnabled = profileAsync.maybeWhen(
      data: (p) => p.dailyRitualEnabled,
      orElse: () => true,
    );
    final reminderMinutes = profileAsync.maybeWhen(
      data: (p) => p.deadlineReminderMin,
      orElse: () => 60,
    );
    final calmMode = ref.watch(calmModeProvider);
    final currentEmail = session?.user.email;

    return Scaffold(
      appBar: AppBar(title: const Text('Configurações')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 112),
        children: [
          Text(
            'Preferências',
            style: text.labelLarge?.copyWith(color: AppColors.textSecondary),
          ),
        const SizedBox(height: 10),
        ListTile(
          tileColor: AppColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          leading: const Icon(Icons.timer_outlined, color: AppColors.xp),
          title: const Text('Pomodoro'),
          subtitle: Text(pomoSummary),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () => showPomodoroSettingsSheet(context),
        ),
        const SizedBox(height: 12),
        ListTile(
          tileColor: AppColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          leading: const Icon(
            Icons.notifications_active_outlined,
            color: AppColors.urgencyLow,
          ),
          title: const Text('Lembrete de entrega'),
          subtitle: Text(_reminderLabel(reminderMinutes)),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () => _showReminderPicker(context, ref, reminderMinutes),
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
        const SizedBox(height: 12),
        SwitchListTile(
          tileColor: AppColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          secondary: const Icon(
            Icons.spa_outlined,
            color: AppColors.raid,
          ),
          title: const Text('Modo calmo (reduzir animações)'),
          subtitle: const Text(
            'Desativa animações líquidas e tremor de boss para menor estímulo visual',
          ),
          value: calmMode,
          onChanged: (value) =>
              ref.read(calmModeProvider.notifier).setEnabled(value),
        ),
        const SizedBox(height: 24),
        Text(
          'Minha Conta',
          style: text.labelLarge?.copyWith(color: AppColors.textSecondary),
        ),
        const SizedBox(height: 10),
        ListTile(
          tileColor: AppColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          leading: const Icon(
            Icons.alternate_email_rounded,
            color: AppColors.urgencyLow,
          ),
          title: const Text('Alterar e-mail'),
          subtitle: Text(
            isPreview
                ? 'Disponível ao entrar com uma conta'
                : (currentEmail ?? 'Sem e-mail'),
          ),
          trailing: const Icon(Icons.chevron_right_rounded),
          enabled: !isPreview && currentEmail != null,
          onTap: (!isPreview && currentEmail != null)
              ? () => _showChangeEmailDialog(context, ref, currentEmail)
              : null,
        ),
        const SizedBox(height: 12),
        ListTile(
          tileColor: AppColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          leading: const Icon(Icons.lock_outline_rounded, color: AppColors.raid),
          title: const Text('Alterar senha'),
          subtitle: Text(
            isPreview
                ? 'Disponível ao entrar com uma conta'
                : 'Definir uma nova senha de acesso',
          ),
          trailing: const Icon(Icons.chevron_right_rounded),
          enabled: !isPreview && session != null,
          onTap: (!isPreview && session != null)
              ? () => _showChangePasswordDialog(context, ref)
              : null,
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
          icon: Icon(
            isPreview ? Icons.login_rounded : Icons.logout_rounded,
          ),
          label: Text(isPreview ? 'Entrar ou criar conta' : 'Sair'),
        ),
      ],
      ),
    );
  }
}
