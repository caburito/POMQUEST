import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../models/pomodoro_models.dart';
import '../providers/pomodoro_providers.dart';
import 'pomodoro_sheet.dart';

/// Botão flutuante do Pomodoro visível em todas as telas:
/// - Ocioso: FAB circular (com indicador quando há um card aberto).
/// - Em andamento: vira um mini timer flutuante com anel de progresso, tempo MM:SS e botão pausar/retomar.
class PomodoroFloatingButton extends ConsumerWidget {
  const PomodoroFloatingButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final viewAsync = ref.watch(pomodoroControllerProvider);
    final openCard = ref.watch(openCardContextProvider);
    final view = viewAsync.asData?.value;

    if (view != null && view.hasRunningSession) {
      final session = view.session!;
      final clock = PomodoroSession.formatClock(view.remainingSeconds);

      return Semantics(
        button: true,
        label:
            '${session.phase.label}, restam $clock${session.isPaused ? ', pausado' : ''}. Toque para abrir controles do Pomodoro.',
        child: Material(
          color: session.phase.color,
          elevation: 6,
          borderRadius: BorderRadius.circular(AppRadii.pill),
          child: InkWell(
            borderRadius: BorderRadius.circular(AppRadii.pill),
            onTap: () => showPomodoroSheet(context),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 6, 4, 6),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: 24,
                      height: 24,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          CircularProgressIndicator(
                            value: 1.0 - view.progress,
                            strokeWidth: 2.8,
                            backgroundColor: AppColors.textOnCard.withValues(
                              alpha: 0.2,
                            ),
                            color: AppColors.textOnCard,
                          ),
                          Icon(
                            session.phase.icon,
                            size: 13,
                            color: AppColors.textOnCard,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      clock,
                      style: const TextStyle(
                        color: AppColors.textOnCard,
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(width: 4),
                    IconButton(
                      constraints: const BoxConstraints(
                        minWidth: 48,
                        minHeight: 48,
                      ),
                      tooltip: session.isPaused ? 'Retomar' : 'Pausar',
                      onPressed: () => ref
                          .read(pomodoroControllerProvider.notifier)
                          .togglePauseResume(),
                      icon: Icon(
                        session.isPaused
                            ? Icons.play_arrow_rounded
                            : Icons.pause_rounded,
                        color: AppColors.textOnCard,
                        size: 22,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Stack(
      clipBehavior: Clip.none,
      children: [
        FloatingActionButton(
          tooltip: openCard != null
              ? 'Pomodoro para "${openCard.cardTitle}"'
              : 'Iniciar Pomodoro',
          onPressed: () => showPomodoroSheet(context),
          child: const Icon(Icons.timer_rounded, size: 28),
        ),
        if (openCard != null)
          Positioned(
            right: -2,
            top: -2,
            child: Container(
              width: 16,
              height: 16,
              decoration: BoxDecoration(
                color: AppColors.xp,
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.bg, width: 2),
              ),
            ),
          ),
      ],
    );
  }
}
