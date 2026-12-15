import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../today/models/today_models.dart';
import '../../today/providers/today_providers.dart';
import '../models/pomodoro_models.dart';
import '../providers/pomodoro_providers.dart';
import 'pomodoro_settings_sheet.dart';

Future<void> showPomodoroSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadii.sheet)),
    ),
    builder: (_) => const PomodoroSheet(),
  );
}

class PomodoroSheet extends ConsumerStatefulWidget {
  const PomodoroSheet({super.key});

  @override
  ConsumerState<PomodoroSheet> createState() => _PomodoroSheetState();
}

class _PomodoroSheetState extends ConsumerState<PomodoroSheet> {
  PomodoroPhase _selectedPhase = PomodoroPhase.focus;
  bool _pickingTask = false;
  TodayTaskItem? _chosenTask;

  @override
  Widget build(BuildContext context) {
    final viewAsync = ref.watch(pomodoroControllerProvider);
    final openCard = ref.watch(openCardContextProvider);

    return viewAsync.when(
      loading: () => const SizedBox(
        height: 220,
        child: Center(child: CircularProgressIndicator()),
      ),
      error: (err, _) => Padding(
        padding: const EdgeInsets.all(24),
        child: Text('Erro no Pomodoro: $err'),
      ),
      data: (view) {
        if (view.hasRunningSession) {
          return _buildRunningView(context, view);
        }
        if (_pickingTask) {
          return _buildTaskPickerView(context, view);
        }
        if (openCard != null &&
            _chosenTask == null &&
            view.lastCompleted == null) {
          return _buildOpenCardPromptView(context, view, openCard);
        }
        return _buildIdleStartView(context, view);
      },
    );
  }

  /// Quando um card está aberto na tela, identifica a tarefa e pergunta se o Pomodoro é para ela.
  Widget _buildOpenCardPromptView(
    BuildContext context,
    PomodoroViewState view,
    OpenCardContext openCard,
  ) {
    final text = Theme.of(context).textTheme;
    final focusMin = view.settings.focusMin;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(
                Icons.local_fire_department_rounded,
                color: AppColors.urgencyHigh,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text('Focar nesta tarefa?', style: text.titleLarge),
              ),
              IconButton(
                tooltip: 'Configurar durações',
                onPressed: () => showPomodoroSettingsSheet(context),
                icon: const Icon(Icons.tune_rounded),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.surfaceHigh,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppColors.xp, width: 1.4),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Tarefa aberta agora',
                  style: text.labelSmall?.copyWith(color: AppColors.xp),
                ),
                const SizedBox(height: 4),
                Text(openCard.cardTitle, style: text.titleMedium),
              ],
            ),
          ),
          const SizedBox(height: 18),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.urgencyHigh,
              foregroundColor: AppColors.textOnCard,
            ),
            onPressed: () async {
              await ref.read(pomodoroControllerProvider.notifier).start(
                phase: PomodoroPhase.focus,
                cardId: openCard.cardId,
                cardTitle: openCard.cardTitle,
                boardIdToInvalidate: openCard.boardId,
              );
              if (context.mounted) Navigator.of(context).pop();
            },
            icon: const Icon(Icons.play_arrow_rounded),
            label: Text('Sim, iniciar para esta tarefa ($focusMin min)'),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: () => setState(() => _pickingTask = true),
            icon: const Icon(Icons.list_alt_rounded),
            label: const Text('Escolher outra tarefa'),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: () async {
              await ref.read(pomodoroControllerProvider.notifier).start(
                phase: PomodoroPhase.focus,
              );
              if (context.mounted) Navigator.of(context).pop();
            },
            child: Text(
              'Só iniciar sem vincular ($focusMin min)',
              style: const TextStyle(color: AppColors.textSecondary),
            ),
          ),
        ],
      ),
    );
  }

  /// Na tela inicial / outras telas: permite "Só iniciar" ou "Selecionar uma tarefa".
  Widget _buildIdleStartView(BuildContext context, PomodoroViewState view) {
    final text = Theme.of(context).textTheme;
    final durationMin =
        view.settings.durationSecondsFor(_selectedPhase) ~/ 60;
    final completed = view.lastCompleted;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(_selectedPhase.icon, color: _selectedPhase.color),
              const SizedBox(width: 8),
              Expanded(child: Text('Pomodoro', style: text.titleLarge)),
              Text(
                'Ciclo ${view.currentCycleNumber}/${view.settings.cyclesBeforeLongBreak}',
                style: text.labelMedium?.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
              IconButton(
                tooltip: 'Configurar durações',
                onPressed: () => showPomodoroSettingsSheet(context),
                icon: const Icon(Icons.tune_rounded),
              ),
            ],
          ),
          if (completed != null) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.surfaceHigh,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AppColors.xp),
              ),
              child: Row(
                children: [
                  const Icon(Icons.auto_awesome, color: AppColors.xp, size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      completed.earnedXp > 0
                          ? '${completed.finishedPhase.label} concluído! +${completed.earnedXp} XP. Próximo: ${completed.suggestedNextPhase.label}.'
                          : '${completed.finishedPhase.label} finalizada! Pronto para voltar ao foco?',
                      style: text.bodySmall,
                    ),
                  ),
                  TextButton(
                    onPressed: () {
                      setState(
                        () => _selectedPhase = completed.suggestedNextPhase,
                      );
                      ref
                          .read(pomodoroControllerProvider.notifier)
                          .dismissCompletedNotice();
                    },
                    child: const Text('Usar'),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 16),
          SegmentedButton<PomodoroPhase>(
            segments: [
              for (final p in PomodoroPhase.values)
                ButtonSegment(value: p, label: Text(p.label)),
            ],
            selected: {_selectedPhase},
            onSelectionChanged: (s) => setState(() => _selectedPhase = s.first),
          ),
          const SizedBox(height: 20),
          Center(
            child: Text(
              '${durationMin.toString().padLeft(2, '0')}:00',
              style: text.displayMedium?.copyWith(
                fontWeight: FontWeight.w700,
                color: _selectedPhase.color,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          if (_chosenTask != null && _selectedPhase == PomodoroPhase.focus) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.surfaceHigh,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.task_alt_rounded,
                    size: 18,
                    color: AppColors.xp,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _chosenTask!.card.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    onPressed: () => setState(() => _chosenTask = null),
                    icon: const Icon(Icons.close_rounded, size: 18),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 20),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: _selectedPhase.color,
              foregroundColor: AppColors.textOnCard,
            ),
            onPressed: () async {
              final task = _selectedPhase == PomodoroPhase.focus
                  ? _chosenTask
                  : null;
              await ref.read(pomodoroControllerProvider.notifier).start(
                phase: _selectedPhase,
                cardId: task?.card.id,
                cardTitle: task?.card.title,
                boardIdToInvalidate: task?.boardId,
              );
              if (context.mounted) Navigator.of(context).pop();
            },
            icon: const Icon(Icons.play_arrow_rounded),
            label: Text(
              _chosenTask != null && _selectedPhase == PomodoroPhase.focus
                  ? 'Iniciar na tarefa ($durationMin min)'
                  : 'Só iniciar ($durationMin min)',
            ),
          ),
          if (_selectedPhase == PomodoroPhase.focus) ...[
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: () => setState(() => _pickingTask = true),
              icon: const Icon(Icons.playlist_add_check_rounded),
              label: Text(
                _chosenTask == null
                    ? 'Selecionar uma tarefa'
                    : 'Trocar tarefa selecionada',
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildTaskPickerView(BuildContext context, PomodoroViewState view) {
    final text = Theme.of(context).textTheme;
    final planAsync = ref.watch(dailyFocusPlanProvider);

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.72,
      maxChildSize: 0.92,
      minChildSize: 0.45,
      builder: (context, scrollCtrl) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  IconButton(
                    onPressed: () => setState(() => _pickingTask = false),
                    icon: const Icon(Icons.arrow_back_rounded),
                  ),
                  Expanded(
                    child: Text(
                      'Escolher tarefa para focar',
                      style: text.titleLarge,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Expanded(
                child: planAsync.when(
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (err, _) => Center(child: Text('Erro: $err')),
                  data: (plan) {
                    if (plan.allEligible.isEmpty) {
                      return Center(
                        child: Text(
                          'Nenhuma tarefa pendente nos seus quadros.',
                          style: text.bodyMedium?.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                      );
                    }
                    final topIds = {
                      for (final t in plan.topThree) t.card.id,
                    };
                    return ListView(
                      controller: scrollCtrl,
                      children: [
                        if (plan.topThree.isNotEmpty) ...[
                          Text(
                            'Suas 3 urgências de hoje',
                            style: text.labelLarge?.copyWith(
                              color: AppColors.xp,
                            ),
                          ),
                          const SizedBox(height: 8),
                          for (final item in plan.topThree)
                            _buildTaskChoiceTile(context, view, item),
                        ],
                        if (plan.remaining.isNotEmpty) ...[
                          const SizedBox(height: 14),
                          Text(
                            'Outras tarefas',
                            style: text.labelLarge?.copyWith(
                              color: AppColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 8),
                          for (final item in plan.allEligible)
                            if (!topIds.contains(item.card.id))
                              _buildTaskChoiceTile(context, view, item),
                        ],
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildTaskChoiceTile(
    BuildContext context,
    PomodoroViewState view,
    TodayTaskItem item,
  ) {
    final focusMin = view.settings.focusMin;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: AppColors.surfaceHigh,
        borderRadius: BorderRadius.circular(18),
        border: Border(
          left: BorderSide(color: item.card.cardColor, width: 4),
        ),
      ),
      child: ListTile(
        title: Text(item.card.title),
        subtitle: Text(
          '${item.boardTitle} · ${item.card.badgeLabel}',
          style: const TextStyle(color: AppColors.textSecondary, fontSize: 12),
        ),
        trailing: FilledButton.tonal(
          onPressed: () async {
            await ref.read(pomodoroControllerProvider.notifier).start(
              phase: PomodoroPhase.focus,
              cardId: item.card.id,
              cardTitle: item.card.title,
              boardIdToInvalidate: item.boardId,
            );
            if (context.mounted) Navigator.of(context).pop();
          },
          child: Text('Iniciar ($focusMin m)'),
        ),
      ),
    );
  }

  Widget _buildRunningView(BuildContext context, PomodoroViewState view) {
    final text = Theme.of(context).textTheme;
    final session = view.session!;
    final clock = PomodoroSession.formatClock(view.remainingSeconds);

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(session.phase.icon, color: session.phase.color),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  session.isPaused
                      ? '${session.phase.label} (pausado)'
                      : '${session.phase.label} em andamento',
                  style: text.titleLarge,
                ),
              ),
              Text(
                'Ciclo ${view.currentCycleNumber}/${view.settings.cyclesBeforeLongBreak}',
                style: text.labelMedium?.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
          if (session.cardTitle != null && session.cardTitle!.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.surfaceHigh,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.bolt_rounded,
                    size: 18,
                    color: AppColors.xp,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      session.cardTitle!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 24),
          Center(
            child: SizedBox(
              width: 196,
              height: 196,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  SizedBox.expand(
                    child: CircularProgressIndicator(
                      value: 1.0 - view.progress,
                      strokeWidth: 10,
                      backgroundColor: AppColors.surfaceHigh,
                      color: session.phase.color,
                    ),
                  ),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        clock,
                        style: text.displayMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      if (session.phase == PomodoroPhase.focus)
                        Text(
                          '+10 XP ao concluir',
                          style: text.labelSmall?.copyWith(
                            color: AppColors.xp,
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: session.phase.color,
              foregroundColor: AppColors.textOnCard,
            ),
            onPressed: () => ref
                .read(pomodoroControllerProvider.notifier)
                .togglePauseResume(),
            icon: Icon(
              session.isPaused
                  ? Icons.play_arrow_rounded
                  : Icons.pause_rounded,
            ),
            label: Text(session.isPaused ? 'Retomar' : 'Pausar'),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () async {
                    await ref
                        .read(pomodoroControllerProvider.notifier)
                        .completeCurrentSession();
                  },
                  icon: const Icon(Icons.check_rounded, size: 18),
                  label: const Text('Concluir ciclo'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () async {
                    await ref
                        .read(pomodoroControllerProvider.notifier)
                        .cancel();
                    if (context.mounted) Navigator.of(context).pop();
                  },
                  icon: const Icon(Icons.stop_rounded, size: 18),
                  label: const Text('Parar'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
