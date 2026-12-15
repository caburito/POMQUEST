import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../models/pomodoro_models.dart';
import '../providers/pomodoro_providers.dart';

Future<void> showPomodoroSettingsSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadii.sheet)),
    ),
    builder: (_) => const PomodoroSettingsSheet(),
  );
}

class PomodoroSettingsSheet extends ConsumerStatefulWidget {
  const PomodoroSettingsSheet({super.key});

  @override
  ConsumerState<PomodoroSettingsSheet> createState() =>
      _PomodoroSettingsSheetState();
}

class _PomodoroSettingsSheetState extends ConsumerState<PomodoroSettingsSheet> {
  PomodoroSettings _draft = const PomodoroSettings();
  bool _initialized = false;
  bool _saving = false;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final viewAsync = ref.watch(pomodoroControllerProvider);

    if (!_initialized && viewAsync.hasValue) {
      _draft = viewAsync.value!.settings;
      _initialized = true;
    }

    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        20,
        20,
        MediaQuery.viewInsetsOf(context).bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Durações do Pomodoro', style: text.titleLarge),
            const SizedBox(height: 4),
            Text(
              'Escolha um modo pronto ou ajuste cada tempo ao seu ritmo.',
              style: text.bodySmall?.copyWith(color: AppColors.textSecondary),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ActionChip(
                  avatar: const Icon(Icons.flash_on_rounded, size: 16),
                  label: const Text('Dia difícil (10/2)'),
                  onPressed: () =>
                      setState(() => _draft = PomodoroSettings.shortFocus),
                ),
                ActionChip(
                  avatar: const Icon(Icons.timer_outlined, size: 16),
                  label: const Text('Clássico (25/5)'),
                  onPressed: () =>
                      setState(() => _draft = PomodoroSettings.classic),
                ),
                ActionChip(
                  avatar: const Icon(Icons.psychology_outlined, size: 16),
                  label: const Text('Imersão (50/10)'),
                  onPressed: () =>
                      setState(() => _draft = PomodoroSettings.deepWork),
                ),
              ],
            ),
            const SizedBox(height: 18),
            _StepperRow(
              label: 'Foco',
              unit: 'min',
              value: _draft.focusMin,
              min: 5,
              max: 120,
              step: 5,
              onChanged: (v) =>
                  setState(() => _draft = _draft.copyWith(focusMin: v)),
            ),
            const SizedBox(height: 10),
            _StepperRow(
              label: 'Pausa curta',
              unit: 'min',
              value: _draft.shortBreakMin,
              min: 1,
              max: 30,
              step: 1,
              onChanged: (v) =>
                  setState(() => _draft = _draft.copyWith(shortBreakMin: v)),
            ),
            const SizedBox(height: 10),
            _StepperRow(
              label: 'Pausa longa',
              unit: 'min',
              value: _draft.longBreakMin,
              min: 5,
              max: 60,
              step: 5,
              onChanged: (v) =>
                  setState(() => _draft = _draft.copyWith(longBreakMin: v)),
            ),
            const SizedBox(height: 10),
            _StepperRow(
              label: 'Ciclos até pausa longa',
              unit: 'ciclos',
              value: _draft.cyclesBeforeLongBreak,
              min: 2,
              max: 8,
              step: 1,
              onChanged: (v) => setState(
                () => _draft = _draft.copyWith(cyclesBeforeLongBreak: v),
              ),
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: _saving
                  ? null
                  : () async {
                      setState(() => _saving = true);
                      try {
                        await ref
                            .read(pomodoroControllerProvider.notifier)
                            .updateSettings(_draft);
                        if (context.mounted) Navigator.of(context).pop();
                      } finally {
                        if (mounted) setState(() => _saving = false);
                      }
                    },
              child: const Text('Salvar durações'),
            ),
          ],
        ),
      ),
    );
  }
}

class _StepperRow extends StatelessWidget {
  const _StepperRow({
    required this.label,
    required this.unit,
    required this.value,
    required this.min,
    required this.max,
    required this.step,
    required this.onChanged,
  });

  final String label;
  final String unit;
  final int value;
  final int min;
  final int max;
  final int step;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.surfaceHigh,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          Expanded(child: Text(label)),
          IconButton(
            onPressed: value > min
                ? () => onChanged((value - step).clamp(min, max))
                : null,
            icon: const Icon(Icons.remove_circle_outline_rounded),
          ),
          SizedBox(
            width: 68,
            child: Text(
              '$value $unit',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                color: AppColors.xp,
              ),
            ),
          ),
          IconButton(
            onPressed: value < max
                ? () => onChanged((value + step).clamp(min, max))
                : null,
            icon: const Icon(Icons.add_circle_outline_rounded),
          ),
        ],
      ),
    );
  }
}
