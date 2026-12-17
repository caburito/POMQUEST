import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../today/providers/today_providers.dart';
import '../models/board_models.dart';
import '../providers/boards_providers.dart';

/// IDs de cards aguardando a contagem regressiva de exclusão (podem ser restaurados com "Desfazer ação").
final pendingDeletedCardIdsProvider =
    NotifierProvider<PendingDeletedCardIdsNotifier, Set<String>>(
      PendingDeletedCardIdsNotifier.new,
    );

class PendingDeletedCardIdsNotifier extends Notifier<Set<String>> {
  @override
  Set<String> build() => const <String>{};

  void add(String cardId) {
    if (!ref.mounted) return;
    state = {...state, cardId};
  }

  void remove(String cardId) {
    if (!ref.mounted) return;
    if (!state.contains(cardId)) return;
    final next = {...state}..remove(cardId);
    state = next;
  }
}

/// Regra de proteção em 2 etapas para exclusão de cartão:
/// 1) Sempre pergunta ao usuário se realmente deseja excluir.
/// 2) Ao confirmar, oculta o card imediatamente e exibe uma barra no topo da tela
///    com contagem regressiva numérica + barra encolhendo da direita para a esquerda
///    + botão "Desfazer ação". Só exclui definitivamente quando a contagem zera.
///
/// Retorna `true` se o usuário confirmou a exclusão (iniciou a contagem).
Future<bool> confirmAndScheduleCardDeletion({
  required BuildContext context,
  required WidgetRef ref,
  required QuestCard card,
  required String boardId,
  Duration countdown = const Duration(seconds: 5),
}) async {
  final confirm = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: AppColors.surface,
      title: const Text('Excluir cartão?'),
      content: Text(
        'Tem certeza que deseja excluir "${card.title}"? Você ainda terá ${countdown.inSeconds} segundos para desfazer.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.danger,
            foregroundColor: AppColors.textOnCard,
          ),
          onPressed: () => Navigator.of(ctx).pop(true),
          child: const Text('Excluir'),
        ),
      ],
    ),
  );

  if (confirm != true || !context.mounted) return false;

  final container = ProviderScope.containerOf(context, listen: false);
  final overlay = Overlay.of(context, rootOverlay: true);
  final cardId = card.id;
  final cardTitle = card.title;

  container.read(pendingDeletedCardIdsProvider.notifier).add(cardId);

  late OverlayEntry entry;
  var finalized = false;

  void removeEntry() {
    if (entry.mounted) entry.remove();
  }

  void handleUndo() {
    if (finalized) return;
    finalized = true;
    removeEntry();
    container.read(pendingDeletedCardIdsProvider.notifier).remove(cardId);
  }

  Future<void> handleCommitDelete() async {
    if (finalized) return;
    finalized = true;
    removeEntry();
    try {
      await container.read(boardsRepositoryProvider).deleteCard(cardId);
      container.invalidate(boardDetailProvider(boardId));
      container.invalidate(dailyFocusPlanProvider);
      container.invalidate(jobStatsProvider);
    } finally {
      container.read(pendingDeletedCardIdsProvider.notifier).remove(cardId);
    }
  }

  entry = OverlayEntry(
    builder: (overlayContext) => _TopDeleteCountdownBar(
      cardTitle: cardTitle,
      duration: countdown,
      onUndo: handleUndo,
      onCompleted: handleCommitDelete,
    ),
  );

  overlay.insert(entry);
  return true;
}

class _TopDeleteCountdownBar extends StatefulWidget {
  const _TopDeleteCountdownBar({
    required this.cardTitle,
    required this.duration,
    required this.onUndo,
    required this.onCompleted,
  });

  final String cardTitle;
  final Duration duration;
  final VoidCallback onUndo;
  final VoidCallback onCompleted;

  @override
  State<_TopDeleteCountdownBar> createState() => _TopDeleteCountdownBarState();
}

class _TopDeleteCountdownBarState extends State<_TopDeleteCountdownBar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: widget.duration)
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed) {
          widget.onCompleted();
        }
      })
      ..forward();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
          child: Material(
            color: AppColors.surfaceHigh,
            elevation: 10,
            borderRadius: BorderRadius.circular(20),
            clipBehavior: Clip.antiAlias,
            child: AnimatedBuilder(
              animation: _ctrl,
              builder: (context, _) {
                final remainingFraction = (1.0 - _ctrl.value).clamp(0.0, 1.0);
                final remainingSeconds = (remainingFraction *
                        widget.duration.inSeconds)
                    .ceil()
                    .clamp(0, widget.duration.inSeconds);

                return Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
                      child: Row(
                        children: [
                          Container(
                            width: 30,
                            height: 30,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: AppColors.danger.withValues(alpha: 0.2),
                              shape: BoxShape.circle,
                            ),
                            child: Text(
                              '$remainingSeconds',
                              style: text.labelLarge?.copyWith(
                                color: AppColors.danger,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Cartão "${widget.cardTitle}" excluído',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: text.bodyMedium?.copyWith(
                                color: AppColors.editorialLight,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          TextButton(
                            style: TextButton.styleFrom(
                              foregroundColor: AppColors.editorialYellow,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(
                                  AppRadii.pill,
                                ),
                              ),
                              backgroundColor: AppColors.editorialYellow
                                  .withValues(alpha: 0.14),
                            ),
                            onPressed: widget.onUndo,
                            child: const Text(
                              'Desfazer ação',
                              style: TextStyle(fontWeight: FontWeight.w800),
                            ),
                          ),
                        ],
                      ),
                    ),
                    // Barra de contagem encolhendo suavemente da direita para a esquerda
                    Container(
                      height: 4,
                      color: AppColors.outline.withValues(alpha: 0.35),
                      alignment: Alignment.centerLeft,
                      child: FractionallySizedBox(
                        widthFactor: remainingFraction,
                        child: Container(color: AppColors.danger),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
