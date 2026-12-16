import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../pomodoro/models/pomodoro_models.dart';
import '../pomodoro/providers/pomodoro_providers.dart';
import '../pomodoro/widgets/pomodoro_floating_button.dart';
import '../today/providers/today_providers.dart';
import 'models/board_models.dart';
import 'providers/boards_providers.dart';

class CardDetailScreen extends ConsumerStatefulWidget {
  const CardDetailScreen({
    required this.boardId,
    required this.cardId,
    this.fullscreenOverlay = false,
    super.key,
  });

  final String boardId;
  final String cardId;
  final bool fullscreenOverlay;

  @override
  ConsumerState<CardDetailScreen> createState() => _CardDetailScreenState();
}

class _CardDetailScreenState extends ConsumerState<CardDetailScreen> {
  final _newStepCtrl = TextEditingController();
  late final OpenCardContextNotifier _openCardNotifier;
  String? _publishedTitle;

  @override
  void initState() {
    super.initState();
    _openCardNotifier = ref.read(openCardContextProvider.notifier);
  }

  @override
  void dispose() {
    final cardId = widget.cardId;
    Future.microtask(() => _openCardNotifier.clearIfMatches(cardId));
    _newStepCtrl.dispose();
    super.dispose();
  }

  void _syncOpenCardContext(QuestCard card) {
    if (_publishedTitle == card.title &&
        ref.read(openCardContextProvider)?.cardId == card.id) {
      return;
    }
    _publishedTitle = card.title;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _openCardNotifier.setCard(
        OpenCardContext(
          boardId: widget.boardId,
          cardId: card.id,
          cardTitle: card.title,
        ),
      );
    });
  }

  Future<void> _addStep(QuestCard card) async {
    final text = _newStepCtrl.text.trim();
    if (text.isEmpty) return;
    _newStepCtrl.clear();
    await ref
        .read(boardsRepositoryProvider)
        .addChecklistItem(cardId: card.id, text: text);
    ref.invalidate(boardDetailProvider(widget.boardId));
    ref.invalidate(dailyFocusPlanProvider);
  }

  Future<void> _showEditTitleDesc(QuestCard card) async {
    final titleCtrl = TextEditingController(text: card.title);
    final descCtrl = TextEditingController(text: card.description);

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Editar card'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: titleCtrl,
              decoration: const InputDecoration(labelText: 'Título'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: descCtrl,
              maxLines: 4,
              decoration: const InputDecoration(labelText: 'Descrição'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () async {
              if (titleCtrl.text.trim().isEmpty) return;
              await ref.read(boardsRepositoryProvider).updateCard(
                cardId: card.id,
                title: titleCtrl.text.trim(),
                description: descCtrl.text.trim(),
              );
              if (ctx.mounted) Navigator.of(ctx).pop(true);
            },
            child: const Text('Salvar'),
          ),
        ],
      ),
    );

    titleCtrl.dispose();
    descCtrl.dispose();

    if (saved == true) {
      ref.invalidate(boardDetailProvider(widget.boardId));
      ref.invalidate(dailyFocusPlanProvider);
    }
  }

  @override
  Widget build(BuildContext context) {
    final detailAsync = ref.watch(boardDetailProvider(widget.boardId));

    return detailAsync.when(
      loading: () => const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      ),
      error: (err, _) => Scaffold(
        appBar: AppBar(),
        body: Center(child: Text('Erro: $err')),
      ),
      data: (detail) {
        QuestCard? card;
        for (final list in detail.lists) {
          for (final c in list.cards) {
            if (c.id == widget.cardId) {
              card = c;
              break;
            }
          }
        }

        if (card == null) {
          return Scaffold(
            appBar: AppBar(),
            body: const Center(child: Text('Card não encontrado.')),
          );
        }

        final currentCard = card;
        _syncOpenCardContext(currentCard);
        final canEdit = detail.board.canEdit;
        final text = Theme.of(context).textTheme;
        final nextStep = currentCard.nextStep;

        return Scaffold(
          floatingActionButton: widget.fullscreenOverlay
              ? const PomodoroFloatingButton()
              : null,
          appBar: AppBar(
            backgroundColor: currentCard.cardColor,
            foregroundColor: AppColors.textOnCard,
            title: Text(currentCard.badgeLabel),
            actions: [
              if (canEdit) ...[
                IconButton(
                  tooltip: 'Editar título/descrição',
                  onPressed: () => _showEditTitleDesc(currentCard),
                  icon: const Icon(Icons.edit_outlined),
                ),
                IconButton(
                  tooltip: 'Excluir card',
                  onPressed: () async {
                    final confirm = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        backgroundColor: AppColors.surface,
                        title: const Text('Excluir card?'),
                        content: const Text('Essa ação não pode ser desfeita.'),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.of(ctx).pop(false),
                            child: const Text('Cancelar'),
                          ),
                          FilledButton(
                            onPressed: () => Navigator.of(ctx).pop(true),
                            child: const Text('Excluir'),
                          ),
                        ],
                      ),
                    );
                    if (confirm != true) return;
                    await ref
                        .read(boardsRepositoryProvider)
                        .deleteCard(currentCard.id);
                    ref.invalidate(boardDetailProvider(widget.boardId));
                    ref.invalidate(dailyFocusPlanProvider);
                    if (context.mounted) Navigator.of(context).pop();
                  },
                  icon: const Icon(Icons.delete_outline_rounded),
                ),
              ],
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.only(bottom: 112),
            children: [
              Container(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                decoration: BoxDecoration(
                  color: currentCard.cardColor,
                  borderRadius: const BorderRadius.vertical(
                    bottom: Radius.circular(AppRadii.sheet),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      currentCard.title,
                      style: text.headlineMedium?.copyWith(
                        color: AppColors.textOnCard,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (currentCard.description.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Text(
                        currentCard.description,
                        style: text.bodyLarge?.copyWith(
                          color: AppColors.textOnCard.withValues(alpha: 0.85),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (canEdit) ...[
                      Text(
                        'Prazo e horário de entrega',
                        style: text.labelLarge?.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () async {
                                final picked = await showDatePicker(
                                  context: context,
                                  initialDate:
                                      currentCard.dueDate ?? DateTime.now(),
                                  firstDate: DateTime(2024),
                                  lastDate: DateTime(2035),
                                );
                                if (picked == null) return;
                                await ref
                                    .read(boardsRepositoryProvider)
                                    .updateCard(
                                      cardId: currentCard.id,
                                      dueDate: picked,
                                    );
                                ref.invalidate(
                                  boardDetailProvider(widget.boardId),
                                );
                                ref.invalidate(dailyFocusPlanProvider);
                              },
                              icon: const Icon(
                                Icons.calendar_today_rounded,
                                size: 17,
                              ),
                              label: Text(
                                currentCard.dueDate == null
                                    ? 'Definir data'
                                    : '${currentCard.dueDate!.day.toString().padLeft(2, '0')}/${currentCard.dueDate!.month.toString().padLeft(2, '0')}/${currentCard.dueDate!.year}',
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () async {
                                final picked = await showTimePicker(
                                  context: context,
                                  initialTime:
                                      currentCard.dueTime ?? TimeOfDay.now(),
                                );
                                if (picked == null) return;
                                await ref
                                    .read(boardsRepositoryProvider)
                                    .updateCard(
                                      cardId: currentCard.id,
                                      dueTime: picked,
                                    );
                                ref.invalidate(
                                  boardDetailProvider(widget.boardId),
                                );
                                ref.invalidate(dailyFocusPlanProvider);
                              },
                              icon: const Icon(
                                Icons.schedule_rounded,
                                size: 17,
                              ),
                              label: Text(
                                currentCard.dueTime == null
                                    ? 'Horário'
                                    : '${currentCard.dueTime!.hour.toString().padLeft(2, '0')}:${currentCard.dueTime!.minute.toString().padLeft(2, '0')}',
                              ),
                            ),
                          ),
                          if (currentCard.dueDate != null ||
                              currentCard.dueTime != null) ...[
                            const SizedBox(width: 6),
                            IconButton(
                              tooltip: 'Limpar prazo',
                              onPressed: () async {
                                await ref
                                    .read(boardsRepositoryProvider)
                                    .updateCard(
                                      cardId: currentCard.id,
                                      clearDueDate: true,
                                      clearDueTime: true,
                                    );
                                ref.invalidate(
                                  boardDetailProvider(widget.boardId),
                                );
                                ref.invalidate(dailyFocusPlanProvider);
                              },
                              icon: const Icon(Icons.close_rounded, size: 18),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 20),
                      Text(
                        'Coluna',
                        style: text.labelLarge?.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final list in detail.lists)
                            ChoiceChip(
                              label: Text(list.title),
                              selected: list.id == currentCard.listId,
                              onSelected: (_) async {
                                if (list.id == currentCard.listId) return;
                                final repo = ref.read(boardsRepositoryProvider);
                                if (list.kind == ListKind.done &&
                                    !currentCard.isCompleted) {
                                  final res = await repo.setCardCompleted(
                                    cardId: currentCard.id,
                                    complete: true,
                                  );
                                  if (context.mounted && res.earnedXp > 0) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          'Concluído! +${res.earnedXp} XP${res.isRaid ? ' (Raid ×1,5)' : ''}',
                                        ),
                                      ),
                                    );
                                  }
                                } else if (list.kind != ListKind.done &&
                                    currentCard.isCompleted) {
                                  await repo.setCardCompleted(
                                    cardId: currentCard.id,
                                    complete: false,
                                  );
                                  await repo.updateCard(
                                    cardId: currentCard.id,
                                    listId: list.id,
                                  );
                                } else {
                                  await repo.updateCard(
                                    cardId: currentCard.id,
                                    listId: list.id,
                                  );
                                }
                                ref.invalidate(
                                  boardDetailProvider(widget.boardId),
                                );
                                ref.invalidate(dailyFocusPlanProvider);
                                ref.invalidate(userProfileProvider);
                                ref.invalidate(xpHistoryProvider);
                              },
                            ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      Text(
                        'Urgência',
                        style: text.labelLarge?.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      SegmentedButton<CardUrgency>(
                        segments: [
                          for (final u in CardUrgency.values)
                            ButtonSegment(
                              value: u,
                              label: Text(u.label),
                              icon: Icon(u.icon, size: 18),
                            ),
                        ],
                        selected: {currentCard.urgency},
                        onSelectionChanged: (s) async {
                          await ref.read(boardsRepositoryProvider).updateCard(
                            cardId: currentCard.id,
                            urgency: s.first,
                          );
                          ref.invalidate(boardDetailProvider(widget.boardId));
                          ref.invalidate(dailyFocusPlanProvider);
                        },
                      ),
                      if (detail.members.isNotEmpty) ...[
                        const SizedBox(height: 20),
                        Text(
                          currentCard.isRaid
                              ? 'Responsáveis (Raid ativa · XP ×1,5)'
                              : 'Responsáveis (2+ ativa Raid · XP ×1,5)',
                          style: text.labelLarge?.copyWith(
                            color: currentCard.isRaid
                                ? AppColors.raid
                                : AppColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final member in detail.members)
                              FilterChip(
                                avatar: const Icon(
                                  Icons.person_outline_rounded,
                                  size: 16,
                                ),
                                label: Text(member.name),
                                selected: currentCard.assigneeIds.contains(
                                  member.userId,
                                ),
                                onSelected: (selected) async {
                                  await ref
                                      .read(boardsRepositoryProvider)
                                      .setCardAssignee(
                                        cardId: currentCard.id,
                                        userId: member.userId,
                                        assigned: selected,
                                      );
                                  ref.invalidate(
                                    boardDetailProvider(widget.boardId),
                                  );
                                  ref.invalidate(dailyFocusPlanProvider);
                                },
                              ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 24),
                    ],
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Passos (Checklist)',
                            style: text.titleLarge,
                          ),
                        ),
                        if (currentCard.checklist.isNotEmpty)
                          Text(
                            '${currentCard.completedChecklistCount}/${currentCard.checklist.length}',
                            style: text.labelLarge?.copyWith(
                              color: AppColors.xp,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (currentCard.checklist.isEmpty)
                      Text(
                        'Quebre essa tarefa em passos bem pequenos para facilitar começar.',
                        style: text.bodyMedium?.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                    for (final item in currentCard.checklist) ...[
                      Builder(
                        builder: (context) {
                          final isNext = nextStep?.id == item.id;
                          return Container(
                            margin: const EdgeInsets.only(bottom: 10),
                            decoration: BoxDecoration(
                              color: isNext
                                  ? AppColors.surfaceHigh
                                  : AppColors.surface,
                              borderRadius: BorderRadius.circular(18),
                              border: isNext
                                  ? Border.all(
                                      color: AppColors.xp,
                                      width: 1.5,
                                    )
                                  : null,
                            ),
                            child: ListTile(
                              leading: Checkbox(
                                value: item.done,
                                onChanged: canEdit
                                    ? (val) async {
                                        final xpDelta = await ref
                                            .read(boardsRepositoryProvider)
                                            .toggleChecklistItem(
                                              itemId: item.id,
                                              done: val ?? false,
                                            );
                                        ref.invalidate(
                                          boardDetailProvider(widget.boardId),
                                        );
                                        ref.invalidate(dailyFocusPlanProvider);
                                        ref.invalidate(userProfileProvider);
                                        ref.invalidate(xpHistoryProvider);
                                        if (context.mounted && xpDelta > 0) {
                                          ScaffoldMessenger.of(
                                            context,
                                          ).showSnackBar(
                                            SnackBar(
                                              duration: const Duration(
                                                seconds: 2,
                                              ),
                                              content: Text(
                                                '+$xpDelta XP · Passo concluído!',
                                              ),
                                            ),
                                          );
                                        }
                                      }
                                    : null,
                              ),
                              title: Text(
                                item.text,
                                style: TextStyle(
                                  decoration: item.done
                                      ? TextDecoration.lineThrough
                                      : null,
                                  color: item.done
                                      ? AppColors.textSecondary
                                      : AppColors.textPrimary,
                                  fontWeight: isNext
                                      ? FontWeight.w600
                                      : FontWeight.w400,
                                ),
                              ),
                              subtitle: isNext
                                  ? const Text(
                                      'Próximo passo',
                                      style: TextStyle(
                                        color: AppColors.xp,
                                        fontSize: 12,
                                      ),
                                    )
                                  : null,
                              trailing: canEdit
                                  ? IconButton(
                                      icon: const Icon(
                                        Icons.close_rounded,
                                        size: 18,
                                      ),
                                      onPressed: () async {
                                        await ref
                                            .read(boardsRepositoryProvider)
                                            .deleteChecklistItem(item.id);
                                        ref.invalidate(
                                          boardDetailProvider(widget.boardId),
                                        );
                                        ref.invalidate(dailyFocusPlanProvider);
                                      },
                                    )
                                  : null,
                            ),
                          );
                        },
                      ),
                    ],
                    if (canEdit) ...[
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _newStepCtrl,
                              decoration: const InputDecoration(
                                hintText: 'Adicionar próximo passo...',
                              ),
                              onSubmitted: (_) => _addStep(currentCard),
                            ),
                          ),
                          const SizedBox(width: 10),
                          IconButton.filled(
                            tooltip: 'Adicionar passo',
                            onPressed: () => _addStep(currentCard),
                            icon: const Icon(Icons.add_rounded),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
