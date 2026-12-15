import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../today/providers/today_providers.dart';
import 'models/board_models.dart';
import 'providers/boards_providers.dart';
import 'widgets/interactive_quest_card.dart';
import 'widgets/quest_card_tile.dart';

class BoardDetailScreen extends ConsumerStatefulWidget {
  const BoardDetailScreen({required this.boardId, super.key});

  final String boardId;

  @override
  ConsumerState<BoardDetailScreen> createState() => _BoardDetailScreenState();
}

class _BoardDetailScreenState extends ConsumerState<BoardDetailScreen> {
  final _pageController = PageController();
  int _selectedColumn = 0;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _showCreateListDialog() async {
    final ctrl = TextEditingController();
    final title = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Nova coluna'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Nome da coluna',
            hintText: 'Ex.: Revisão, Ideias',
          ),
          onSubmitted: (v) => Navigator.of(ctx).pop(v),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(ctrl.text),
            child: const Text('Criar'),
          ),
        ],
      ),
    );
    ctrl.dispose();

    if (title == null || title.trim().isEmpty) return;
    await ref
        .read(boardsRepositoryProvider)
        .createList(boardId: widget.boardId, title: title.trim());
    ref.invalidate(boardDetailProvider(widget.boardId));
  }

  Future<void> _showCreateCardSheet(BoardList list) async {
    final titleCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    var urgency = CardUrgency.medium;
    DateTime? dueDate;
    TimeOfDay? dueTime;

    final created = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadii.sheet)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                20,
                20,
                MediaQuery.viewInsetsOf(ctx).bottom + 24,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Novo card em "${list.title}"',
                      style: Theme.of(ctx).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: titleCtrl,
                      autofocus: true,
                      decoration: const InputDecoration(
                        labelText: 'Título da tarefa',
                        hintText: 'Ex.: Revisar relatório',
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: descCtrl,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        labelText: 'Descrição (opcional)',
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Urgência',
                      style: Theme.of(ctx).textTheme.labelLarge?.copyWith(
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
                      selected: {urgency},
                      onSelectionChanged: (s) =>
                          setModalState(() => urgency = s.first),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () async {
                              final picked = await showDatePicker(
                                context: ctx,
                                initialDate: dueDate ?? DateTime.now(),
                                firstDate: DateTime(2024),
                                lastDate: DateTime(2035),
                              );
                              if (picked != null) {
                                setModalState(() => dueDate = picked);
                              }
                            },
                            icon: const Icon(Icons.calendar_today_rounded, size: 18),
                            label: Text(
                              dueDate == null
                                  ? 'Prazo'
                                  : '${dueDate!.day.toString().padLeft(2, '0')}/${dueDate!.month.toString().padLeft(2, '0')}',
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () async {
                              final picked = await showTimePicker(
                                context: ctx,
                                initialTime: dueTime ?? TimeOfDay.now(),
                              );
                              if (picked != null) {
                                setModalState(() => dueTime = picked);
                              }
                            },
                            icon: const Icon(Icons.schedule_rounded, size: 18),
                            label: Text(
                              dueTime == null
                                  ? 'Horário'
                                  : '${dueTime!.hour.toString().padLeft(2, '0')}:${dueTime!.minute.toString().padLeft(2, '0')}',
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    FilledButton(
                      onPressed: () async {
                        if (titleCtrl.text.trim().isEmpty) return;
                        await ref.read(boardsRepositoryProvider).createCard(
                          listId: list.id,
                          title: titleCtrl.text.trim(),
                          description: descCtrl.text.trim(),
                          urgency: urgency,
                          dueDate: dueDate,
                          dueTime: dueTime,
                        );
                        if (ctx.mounted) Navigator.of(ctx).pop(true);
                      },
                      child: const Text('Criar card'),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    titleCtrl.dispose();
    descCtrl.dispose();

    if (created == true) {
      ref.invalidate(boardDetailProvider(widget.boardId));
      ref.invalidate(dailyFocusPlanProvider);
    }
  }

  Future<void> _showShareDialog() async {
    var role = 'editor';
    BoardInvite? generated;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: AppColors.surface,
          title: const Text('Compartilhar quadro'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Gere um código de convite para outra pessoa entrar neste quadro.',
              ),
              const SizedBox(height: 14),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'editor', label: Text('Editor')),
                  ButtonSegment(value: 'viewer', label: Text('Leitor')),
                ],
                selected: {role},
                onSelectionChanged: (s) => setDialogState(() => role = s.first),
              ),
              if (generated != null) ...[
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceHigh,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: SelectableText(
                    generated!.token,
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      color: AppColors.xp,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: () async {
                    await Clipboard.setData(
                      ClipboardData(text: generated!.token),
                    );
                    if (ctx.mounted) {
                      ScaffoldMessenger.of(ctx).showSnackBar(
                        const SnackBar(content: Text('Código copiado!')),
                      );
                    }
                  },
                  icon: const Icon(Icons.copy_rounded, size: 18),
                  label: const Text('Copiar código'),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Fechar'),
            ),
            if (generated == null)
              FilledButton(
                onPressed: () async {
                  final invite = await ref
                      .read(boardsRepositoryProvider)
                      .createInvite(boardId: widget.boardId, role: role);
                  setDialogState(() => generated = invite);
                },
                child: const Text('Gerar convite'),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final detailAsync = ref.watch(boardDetailProvider(widget.boardId));
    final isWide = MediaQuery.sizeOf(context).width >= 840;

    return detailAsync.when(
      loading: () => const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      ),
      error: (err, _) => Scaffold(
        appBar: AppBar(title: const Text('Quadro')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Erro ao abrir quadro: $err'),
                const SizedBox(height: 12),
                OutlinedButton(
                  onPressed: () =>
                      ref.invalidate(boardDetailProvider(widget.boardId)),
                  child: const Text('Tentar novamente'),
                ),
              ],
            ),
          ),
        ),
      ),
      data: (detail) {
        final board = detail.board;
        final lists = detail.lists;

        return Scaffold(
          appBar: AppBar(
            title: Text(board.title),
            actions: [
              if (board.isOwner)
                IconButton(
                  tooltip: 'Compartilhar quadro',
                  onPressed: _showShareDialog,
                  icon: const Icon(Icons.person_add_alt_1_outlined),
                ),
              if (board.canEdit)
                IconButton(
                  tooltip: 'Nova coluna',
                  onPressed: _showCreateListDialog,
                  icon: const Icon(Icons.view_column_outlined),
                ),
            ],
          ),
          body: lists.isEmpty
              ? Center(
                  child: FilledButton.icon(
                    onPressed: board.canEdit ? _showCreateListDialog : null,
                    icon: const Icon(Icons.add_rounded),
                    label: const Text('Criar primeira coluna'),
                  ),
                )
              : isWide
              ? _buildWideKanban(board, lists)
              : _buildMobileColumns(board, lists),
        );
      },
    );
  }

  Future<void> _moveCardToList(
    Board board,
    QuestCard card,
    BoardList targetList,
  ) async {
    if (card.listId == targetList.id) return;
    final repo = ref.read(boardsRepositoryProvider);
    if (targetList.kind == ListKind.done && !card.isCompleted) {
      final res = await repo.setCardCompleted(cardId: card.id, complete: true);
      if (mounted && res.earnedXp > 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '"${card.title}" concluída! +${res.earnedXp} XP${res.isRaid ? ' (Raid ×1,5)' : ''}',
            ),
          ),
        );
      }
    } else if (targetList.kind != ListKind.done && card.isCompleted) {
      await repo.setCardCompleted(cardId: card.id, complete: false);
      await repo.updateCard(cardId: card.id, listId: targetList.id);
    } else {
      await repo.updateCard(cardId: card.id, listId: targetList.id);
    }
    ref.invalidate(boardDetailProvider(board.id));
    ref.invalidate(dailyFocusPlanProvider);
    ref.invalidate(userProfileProvider);
    ref.invalidate(xpHistoryProvider);
  }

  Widget _buildWideKanban(Board board, List<BoardList> lists) {
    return ListView.separated(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 96),
      itemCount: lists.length,
      separatorBuilder: (_, _) => const SizedBox(width: 16),
      itemBuilder: (context, index) {
        final list = lists[index];
        return SizedBox(
          width: 340,
          child: DragTarget<QuestCard>(
            onWillAcceptWithDetails: (details) =>
                board.canEdit && details.data.listId != list.id,
            onAcceptWithDetails: (details) =>
                _moveCardToList(board, details.data, list),
            builder: (context, candidateData, rejectedData) {
              final isDropping = candidateData.isNotEmpty;
              return AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(AppRadii.card),
                  border: isDropping
                      ? Border.all(color: AppColors.xp, width: 2)
                      : null,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${list.title} (${list.cards.length})',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ),
                        if (board.canEdit)
                          IconButton(
                            tooltip: 'Adicionar card',
                            onPressed: () => _showCreateCardSheet(list),
                            icon: const Icon(Icons.add_rounded),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Expanded(
                      child: ListView.separated(
                        itemCount: list.cards.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 12),
                        itemBuilder: (context, cIdx) {
                          final card = list.cards[cIdx];
                          void open() => context.push(
                            '/boards/${board.id}/cards/${card.id}',
                          );
                          final interactive = InteractiveQuestCard(
                            card: card,
                            boardId: board.id,
                            canEdit: board.canEdit,
                            availableLists: lists,
                            onOpen: open,
                            child: QuestCardTile(card: card, onTap: open),
                          );
                          if (!board.canEdit) return interactive;
                          return Draggable<QuestCard>(
                            data: card,
                            feedback: Material(
                              color: Colors.transparent,
                              child: SizedBox(
                                width: 312,
                                child: Opacity(
                                  opacity: 0.9,
                                  child: QuestCardTile(
                                    card: card,
                                    onTap: () {},
                                  ),
                                ),
                              ),
                            ),
                            childWhenDragging: Opacity(
                              opacity: 0.35,
                              child: interactive,
                            ),
                            child: interactive,
                          );
                        },
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        );
      },
    );
  }

  Widget _buildMobileColumns(Board board, List<BoardList> lists) {
    final safeIndex = _selectedColumn.clamp(0, lists.length - 1);

    return Column(
      children: [
        SizedBox(
          height: 52,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
            itemCount: lists.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              final list = lists[index];
              final selected = index == safeIndex;
              return DragTarget<QuestCard>(
                onWillAcceptWithDetails: (details) =>
                    board.canEdit && details.data.listId != list.id,
                onAcceptWithDetails: (details) =>
                    _moveCardToList(board, details.data, list),
                builder: (context, candidate, _) {
                  final highlighted = candidate.isNotEmpty;
                  return ChoiceChip(
                    label: Text('${list.title} (${list.cards.length})'),
                    selected: selected || highlighted,
                    side: highlighted
                        ? const BorderSide(color: AppColors.xp, width: 1.5)
                        : null,
                    onSelected: (_) {
                      setState(() => _selectedColumn = index);
                      _pageController.animateToPage(
                        index,
                        duration: const Duration(milliseconds: 240),
                        curve: Curves.easeOut,
                      );
                    },
                  );
                },
              );
            },
          ),
        ),
        Expanded(
          child: PageView.builder(
            controller: _pageController,
            itemCount: lists.length,
            onPageChanged: (index) => setState(() => _selectedColumn = index),
            itemBuilder: (context, index) {
              final list = lists[index];
              return RefreshIndicator(
                onRefresh: () async =>
                    ref.invalidate(boardDetailProvider(widget.boardId)),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 112),
                  children: [
                    for (final card in list.cards) ...[
                      InteractiveQuestCard(
                        card: card,
                        boardId: board.id,
                        canEdit: board.canEdit,
                        availableLists: lists,
                        onOpen: () => context.push(
                          '/boards/${board.id}/cards/${card.id}',
                        ),
                        child: QuestCardTile(
                          card: card,
                          onTap: () => context.push(
                            '/boards/${board.id}/cards/${card.id}',
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    if (board.canEdit)
                      OutlinedButton.icon(
                        onPressed: () => _showCreateCardSheet(list),
                        icon: const Icon(Icons.add_rounded),
                        label: Text('Adicionar card em "${list.title}"'),
                      ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
