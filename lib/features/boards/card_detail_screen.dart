import 'package:file_picker/file_picker.dart';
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

const _maxAttachmentBytes = 15 * 1024 * 1024; // 15 MB

String _inferMimeType(String fileName) {
  final ext = fileName.contains('.') ? fileName.split('.').last.toLowerCase() : '';
  return switch (ext) {
    'png' => 'image/png',
    'jpg' || 'jpeg' => 'image/jpeg',
    'webp' => 'image/webp',
    'gif' => 'image/gif',
    'pdf' => 'application/pdf',
    'txt' => 'text/plain',
    'md' => 'text/markdown',
    'json' => 'application/json',
    'csv' => 'text/csv',
    'zip' => 'application/zip',
    'doc' => 'application/msword',
    'docx' =>
      'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
    'xls' => 'application/vnd.ms-excel',
    'xlsx' =>
      'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
    _ => 'application/octet-stream',
  };
}

bool _isImageMimeOrExt(String fileName, String mimeType) {
  if (mimeType.startsWith('image/')) return true;
  final ext = fileName.contains('.') ? fileName.split('.').last.toLowerCase() : '';
  return const {'png', 'jpg', 'jpeg', 'webp', 'gif', 'bmp'}.contains(ext);
}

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
  final _titleCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _titleFocus = FocusNode();
  final _descFocus = FocusNode();
  final _newStepCtrl = TextEditingController();

  late final OpenCardContextNotifier _openCardNotifier;
  String? _publishedTitle;
  String? _syncedCardId;
  String _lastSavedTitle = '';
  String _lastSavedDesc = '';
  bool _uploadingAttachment = false;

  @override
  void initState() {
    super.initState();
    _openCardNotifier = ref.read(openCardContextProvider.notifier);
    _titleFocus.addListener(() {
      if (mounted) setState(() {});
      if (!_titleFocus.hasFocus) _saveInlineFieldsIfChanged();
    });
    _descFocus.addListener(() {
      if (mounted) setState(() {});
      if (!_descFocus.hasFocus) _saveInlineFieldsIfChanged();
    });
  }

  @override
  void dispose() {
    final cardId = widget.cardId;
    Future.microtask(() => _openCardNotifier.clearIfMatches(cardId));
    _titleCtrl.dispose();
    _descCtrl.dispose();
    _titleFocus.dispose();
    _descFocus.dispose();
    _newStepCtrl.dispose();
    super.dispose();
  }

  void _syncControllers(QuestCard card) {
    if (_syncedCardId != card.id) {
      _syncedCardId = card.id;
      _titleCtrl.text = card.title;
      _descCtrl.text = card.description;
      _lastSavedTitle = card.title;
      _lastSavedDesc = card.description;
    }
  }

  Future<void> _saveInlineFieldsIfChanged() async {
    final nextTitle = _titleCtrl.text.trim();
    final nextDesc = _descCtrl.text.trim();
    if (nextTitle.isEmpty) {
      _titleCtrl.text = _lastSavedTitle;
      return;
    }
    if (nextTitle == _lastSavedTitle && nextDesc == _lastSavedDesc) return;
    _lastSavedTitle = nextTitle;
    _lastSavedDesc = nextDesc;

    await ref.read(boardsRepositoryProvider).updateCard(
      cardId: widget.cardId,
      title: nextTitle,
      description: nextDesc,
    );
    ref.invalidate(boardDetailProvider(widget.boardId));
    ref.invalidate(dailyFocusPlanProvider);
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

  /// Combate a paralisia inicial (TDAH): cria 3 micro-passos editáveis em 1 toque.
  Future<void> _createStarterMicroSteps(QuestCard card) async {
    final repo = ref.read(boardsRepositoryProvider);
    const steps = [
      'Abrir o material e revisar em 2 min',
      'Fazer a primeira parte sem buscar perfeição (10 min)',
      'Revisar o essencial e finalizar',
    ];
    for (final s in steps) {
      await repo.addChecklistItem(cardId: card.id, text: s);
    }
    ref.invalidate(boardDetailProvider(widget.boardId));
    ref.invalidate(dailyFocusPlanProvider);
  }

  Future<void> _showAddAttachmentSheet(QuestCard card) async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppRadii.sheet),
        ),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Anexar imagem ou arquivo',
                style: Theme.of(ctx).textTheme.titleLarge,
              ),
              const SizedBox(height: 4),
              const Text(
                'Até 15 MB por arquivo. Imagens podem ser usadas como capa ao abrir o card.',
                style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
              ),
              const SizedBox(height: 14),
              ListTile(
                leading: const Icon(
                  Icons.image_outlined,
                  color: AppColors.raid,
                ),
                title: const Text('Escolher imagem'),
                subtitle: const Text('PNG, JPG, WEBP — pode virar capa'),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _pickAndUploadAttachment(card, imagesOnly: true);
                },
              ),
              ListTile(
                leading: const Icon(
                  Icons.attach_file_rounded,
                  color: AppColors.urgencyLow,
                ),
                title: const Text('Escolher arquivo'),
                subtitle: const Text('PDF, documentos, planilhas ou outros'),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _pickAndUploadAttachment(card, imagesOnly: false);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _pickAndUploadAttachment(
    QuestCard card, {
    required bool imagesOnly,
  }) async {
    if (_uploadingAttachment) return;
    final container = ProviderScope.containerOf(context, listen: false);
    try {
      final file = await FilePicker.pickFile(
        type: imagesOnly ? FileType.image : FileType.any,
      );
      if (file == null) return;
      final sizeHint = await file.length();
      if (sizeHint != null && sizeHint > _maxAttachmentBytes) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Arquivo excede o limite de 15 MB.'),
            ),
          );
        }
        return;
      }
      final bytes = await file.readAsBytes();
      if (bytes.length > _maxAttachmentBytes) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Arquivo excede o limite de 15 MB.'),
            ),
          );
        }
        return;
      }

      setState(() => _uploadingAttachment = true);
      final mimeType = _inferMimeType(file.name);
      final isImage = imagesOnly || _isImageMimeOrExt(file.name, mimeType);
      final uploaded = await ref.read(boardsRepositoryProvider).uploadAttachment(
            boardId: widget.boardId,
            cardId: card.id,
            fileName: file.name,
            bytes: bytes,
            mimeType: mimeType,
            isImage: isImage,
          );

      ref.invalidate(boardDetailProvider(widget.boardId));
      ref.invalidate(dailyFocusPlanProvider);

      if (mounted) {
        final messenger = ScaffoldMessenger.of(context);
        messenger.hideCurrentSnackBar();
        messenger.showSnackBar(
          SnackBar(
            content: Text('Anexo "${uploaded.fileName}" enviado.'),
            action: (uploaded.isImage && card.coverAttachmentId == null)
                ? SnackBarAction(
                    label: 'Usar como capa',
                    onPressed: () async {
                      await container
                          .read(boardsRepositoryProvider)
                          .setCardCover(
                            cardId: card.id,
                            attachmentId: uploaded.id,
                          );
                      container.invalidate(boardDetailProvider(widget.boardId));
                    },
                  )
                : null,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao enviar anexo: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _uploadingAttachment = false);
    }
  }

  Widget _buildImagePreview(CardAttachment att, {BoxFit fit = BoxFit.cover}) {
    if (att.localBytes != null) {
      return Image.memory(att.localBytes!, fit: fit);
    }
    if (att.signedUrl != null && att.signedUrl!.isNotEmpty) {
      return Image.network(
        att.signedUrl!,
        fit: fit,
        errorBuilder: (_, _, _) => const Center(
          child: Icon(Icons.broken_image_outlined, color: Colors.white70),
        ),
      );
    }
    return const Center(
      child: Icon(Icons.image_outlined, color: Colors.white70),
    );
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
        _syncControllers(currentCard);
        _syncOpenCardContext(currentCard);

        final canEdit = detail.board.canEdit;
        final text = Theme.of(context).textTheme;
        final nextStep = currentCard.nextStep;
        final attachments = currentCard.attachments;
        final cover = currentCard.coverAttachment;

        // Barra de vida (HP) híbrida: Checklist + Pomodoros concluídos
        final totalSteps = currentCard.checklist.length;
        final doneSteps = currentCard.completedChecklistCount;
        final hpRatio = currentCard.hpRatio;
        final hpPercent = currentCard.hpPercent;

        return Scaffold(
          floatingActionButton: widget.fullscreenOverlay
              ? const PomodoroFloatingButton()
              : null,
          appBar: AppBar(
            backgroundColor: currentCard.cardColor,
            foregroundColor: AppColors.textOnCard,
            title: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(currentCard.badgeIcon, size: 18),
                const SizedBox(width: 6),
                Text(currentCard.badgeLabel),
              ],
            ),
            actions: [
              if (canEdit)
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
          ),
          body: ListView(
            padding: const EdgeInsets.only(bottom: 112),
            children: [
              // Cabeçalho colorido com capa opcional + edição inline direta no título e descrição
              Container(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 22),
                decoration: BoxDecoration(
                  color: currentCard.cardColor,
                  borderRadius: const BorderRadius.vertical(
                    bottom: Radius.circular(AppRadii.sheet),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (cover != null) ...[
                      Container(
                        height: 164,
                        width: double.infinity,
                        margin: const EdgeInsets.only(bottom: 14),
                        clipBehavior: Clip.antiAlias,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(20),
                          color: AppColors.bg,
                        ),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            _buildImagePreview(cover),
                            DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [
                                    Colors.black.withValues(alpha: 0.35),
                                    Colors.transparent,
                                    Colors.black.withValues(alpha: 0.65),
                                  ],
                                ),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.all(12),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: Colors.black54,
                                          borderRadius: BorderRadius.circular(
                                            AppRadii.pill,
                                          ),
                                        ),
                                        child: const Text(
                                          'Capa do projeto',
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                      const Spacer(),
                                      if (canEdit)
                                        IconButton(
                                          visualDensity: VisualDensity.compact,
                                          tooltip: 'Remover capa',
                                          onPressed: () async {
                                            await ref
                                                .read(boardsRepositoryProvider)
                                                .setCardCover(
                                                  cardId: currentCard.id,
                                                  attachmentId: null,
                                                );
                                            ref.invalidate(
                                              boardDetailProvider(
                                                widget.boardId,
                                              ),
                                            );
                                          },
                                          icon: const Icon(
                                            Icons.close_rounded,
                                            color: Colors.white,
                                            size: 18,
                                          ),
                                        ),
                                    ],
                                  ),
                                  const Spacer(),
                                  Text(
                                    cover.fileName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    // Título editável ao tocar (com destaque visual claro ao editar)
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      padding: _titleFocus.hasFocus
                          ? const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            )
                          : EdgeInsets.zero,
                      decoration: BoxDecoration(
                        color: _titleFocus.hasFocus
                            ? Colors.white.withValues(alpha: 0.42)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(16),
                        border: _titleFocus.hasFocus
                            ? Border.all(
                                color: AppColors.textOnCard.withValues(
                                  alpha: 0.45,
                                ),
                                width: 1.4,
                              )
                            : null,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (_titleFocus.hasFocus)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 4),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.edit_rounded,
                                    size: 13,
                                    color: AppColors.textOnCard,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    'Editando título',
                                    style: text.labelSmall?.copyWith(
                                      color: AppColors.textOnCard.withValues(
                                        alpha: 0.72,
                                      ),
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const Spacer(),
                                  GestureDetector(
                                    onTap: () => _titleFocus.unfocus(),
                                    child: Text(
                                      'Concluir',
                                      style: text.labelSmall?.copyWith(
                                        color: AppColors.textOnCard,
                                        fontWeight: FontWeight.w800,
                                        decoration: TextDecoration.underline,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          TextField(
                            controller: _titleCtrl,
                            focusNode: _titleFocus,
                            readOnly: !canEdit,
                            maxLines: null,
                            textInputAction: TextInputAction.done,
                            onSubmitted: (_) {
                              _saveInlineFieldsIfChanged();
                              _titleFocus.unfocus();
                            },
                            style: text.headlineMedium?.copyWith(
                              color: AppColors.textOnCard,
                              fontWeight: FontWeight.w700,
                            ),
                            decoration: const InputDecoration(
                              filled: false,
                              border: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              contentPadding: EdgeInsets.zero,
                              isDense: true,
                              hintText: 'Título da tarefa',
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    // Subtítulo/descrição editável ao tocar (com destaque visual ao editar)
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      padding: _descFocus.hasFocus
                          ? const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            )
                          : EdgeInsets.zero,
                      decoration: BoxDecoration(
                        color: _descFocus.hasFocus
                            ? Colors.white.withValues(alpha: 0.42)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(16),
                        border: _descFocus.hasFocus
                            ? Border.all(
                                color: AppColors.textOnCard.withValues(
                                  alpha: 0.45,
                                ),
                                width: 1.4,
                              )
                            : null,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (_descFocus.hasFocus)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 4),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.edit_rounded,
                                    size: 13,
                                    color: AppColors.textOnCard,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    'Editando descrição',
                                    style: text.labelSmall?.copyWith(
                                      color: AppColors.textOnCard.withValues(
                                        alpha: 0.72,
                                      ),
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const Spacer(),
                                  GestureDetector(
                                    onTap: () => _descFocus.unfocus(),
                                    child: Text(
                                      'Concluir',
                                      style: text.labelSmall?.copyWith(
                                        color: AppColors.textOnCard,
                                        fontWeight: FontWeight.w800,
                                        decoration: TextDecoration.underline,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          TextField(
                            controller: _descCtrl,
                            focusNode: _descFocus,
                            readOnly: !canEdit,
                            maxLines: null,
                            style: text.bodyLarge?.copyWith(
                              color: AppColors.textOnCard.withValues(
                                alpha: 0.84,
                              ),
                            ),
                            decoration: InputDecoration(
                              filled: false,
                              border: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              contentPadding: EdgeInsets.zero,
                              isDense: true,
                              hintText: canEdit
                                  ? 'Toque para adicionar uma descrição...'
                                  : '',
                              hintStyle: TextStyle(
                                color: AppColors.textOnCard.withValues(
                                  alpha: 0.45,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    // Barra de vida (HP) híbrida da tarefa (Checklist + Pomodoros)
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'HP da tarefa · ${currentCard.hpSummaryLabel}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: text.labelSmall?.copyWith(
                              color: AppColors.textOnCard.withValues(
                                alpha: 0.78,
                              ),
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '$hpPercent%',
                          style: text.labelSmall?.copyWith(
                            color: AppColors.textOnCard,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(AppRadii.pill),
                      child: LinearProgressIndicator(
                        value: hpRatio,
                        minHeight: 7,
                        backgroundColor: AppColors.textOnCard.withValues(
                          alpha: 0.16,
                        ),
                        color: AppColors.textOnCard,
                      ),
                    ),
                  ],
                ),
              ),

              Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Bloco compacto: Status, Urgência e Prazo
                    if (canEdit)
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(24),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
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
                                      final repo = ref.read(
                                        boardsRepositoryProvider,
                                      );
                                      if (list.kind == ListKind.done &&
                                          !currentCard.isCompleted) {
                                        final res = await repo.setCardCompleted(
                                          cardId: currentCard.id,
                                          complete: true,
                                        );
                                        if (context.mounted &&
                                            res.earnedXp > 0) {
                                          ScaffoldMessenger.of(
                                            context,
                                          ).showSnackBar(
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
                            const SizedBox(height: 12),
                            SegmentedButton<CardUrgency>(
                              showSelectedIcon: false,
                              style: SegmentedButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                              ),
                              segments: [
                                for (final u in CardUrgency.values)
                                  ButtonSegment(
                                    value: u,
                                    label: Text(u.label),
                                    icon: Icon(u.icon, size: 16),
                                  ),
                              ],
                              selected: {currentCard.urgency},
                              onSelectionChanged: (s) async {
                                await ref
                                    .read(boardsRepositoryProvider)
                                    .updateCard(
                                      cardId: currentCard.id,
                                      urgency: s.first,
                                    );
                                ref.invalidate(
                                  boardDetailProvider(widget.boardId),
                                );
                                ref.invalidate(dailyFocusPlanProvider);
                              },
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton.icon(
                                    style: OutlinedButton.styleFrom(
                                      minimumSize: const Size.fromHeight(44),
                                    ),
                                    onPressed: () async {
                                      final picked = await showDatePicker(
                                        context: context,
                                        initialDate:
                                            currentCard.dueDate ??
                                            DateTime.now(),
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
                                      size: 16,
                                    ),
                                    label: Text(
                                      currentCard.dueDate == null
                                          ? 'Prazo'
                                          : '${currentCard.dueDate!.day.toString().padLeft(2, '0')}/${currentCard.dueDate!.month.toString().padLeft(2, '0')}',
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: OutlinedButton.icon(
                                    style: OutlinedButton.styleFrom(
                                      minimumSize: const Size.fromHeight(44),
                                    ),
                                    onPressed: () async {
                                      final picked = await showTimePicker(
                                        context: context,
                                        initialTime:
                                            currentCard.dueTime ??
                                            TimeOfDay.now(),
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
                                      size: 16,
                                    ),
                                    label: Text(
                                      currentCard.dueTime == null
                                          ? 'Horário'
                                          : '${currentCard.dueTime!.hour.toString().padLeft(2, '0')}:${currentCard.dueTime!.minute.toString().padLeft(2, '0')}',
                                    ),
                                  ),
                                ),
                                if (currentCard.dueDate != null ||
                                    currentCard.dueTime != null)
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
                                    icon: const Icon(
                                      Icons.close_rounded,
                                      size: 18,
                                    ),
                                  ),
                              ],
                            ),
                            if (detail.members.length > 1) ...[
                              const SizedBox(height: 12),
                              Wrap(
                                spacing: 8,
                                runSpacing: 6,
                                children: [
                                  for (final member in detail.members)
                                    FilterChip(
                                      label: Text(member.name),
                                      selected: currentCard.assigneeIds
                                          .contains(member.userId),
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
                          ],
                        ),
                      ),

                    const SizedBox(height: 22),

                    // Checklist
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
                            '$doneSteps/$totalSteps',
                            style: text.labelLarge?.copyWith(
                              color: AppColors.xp,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    for (final item in currentCard.checklist) ...[
                      Builder(
                        builder: (context) {
                          final isNext = nextStep?.id == item.id;
                          return Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            decoration: BoxDecoration(
                              color: isNext
                                  ? AppColors.surfaceHigh
                                  : AppColors.surface,
                              borderRadius: BorderRadius.circular(18),
                              border: isNext
                                  ? Border.all(color: AppColors.xp, width: 1.4)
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
                      if (currentCard.checklist.isEmpty) ...[
                        OutlinedButton.icon(
                          onPressed: () => _createStarterMicroSteps(currentCard),
                          icon: const Icon(Icons.auto_fix_high_rounded, size: 17),
                          label: const Text('Dividir em 3 passos iniciais'),
                        ),
                        const SizedBox(height: 10),
                      ],
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _newStepCtrl,
                              decoration: const InputDecoration(
                                hintText: 'Adicionar passo...',
                              ),
                              onSubmitted: (_) => _addStep(currentCard),
                            ),
                          ),
                          const SizedBox(width: 8),
                          IconButton.filled(
                            tooltip: 'Adicionar passo',
                            onPressed: () => _addStep(currentCard),
                            icon: const Icon(Icons.add_rounded),
                          ),
                        ],
                      ),
                    ],

                    const SizedBox(height: 24),

                    // Seção de Anexos (upload real no Storage + opção de capa)
                    Row(
                      children: [
                        Expanded(
                          child: Text('Anexos', style: text.titleLarge),
                        ),
                        if (canEdit)
                          _uploadingAttachment
                              ? const Padding(
                                  padding: EdgeInsets.symmetric(horizontal: 12),
                                  child: SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  ),
                                )
                              : TextButton.icon(
                                  onPressed: () =>
                                      _showAddAttachmentSheet(currentCard),
                                  icon: const Icon(
                                    Icons.attach_file_rounded,
                                    size: 18,
                                  ),
                                  label: const Text('Anexar'),
                                ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    if (attachments.isEmpty)
                      Text(
                        'Nenhum arquivo ou imagem anexada.',
                        style: text.bodySmall?.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      )
                    else
                      for (final att in attachments)
                        Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: ListTile(
                            leading: ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: SizedBox(
                                width: 44,
                                height: 44,
                                child: att.isImage
                                    ? _buildImagePreview(att)
                                    : Container(
                                        color: AppColors.surfaceHigh,
                                        child: const Icon(
                                          Icons.insert_drive_file_outlined,
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                              ),
                            ),
                            title: Text(
                              att.fileName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            subtitle: Text(
                              att.isImage
                                  ? (cover?.id == att.id
                                        ? '${att.formattedSize} · Capa ativa (visível ao abrir)'
                                        : '${att.formattedSize} · Toque para usar como capa')
                                  : att.formattedSize,
                              style: const TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 12,
                              ),
                            ),
                            onTap: (canEdit && att.isImage)
                                ? () async {
                                    await ref
                                        .read(boardsRepositoryProvider)
                                        .setCardCover(
                                          cardId: currentCard.id,
                                          attachmentId: cover?.id == att.id
                                              ? null
                                              : att.id,
                                        );
                                    ref.invalidate(
                                      boardDetailProvider(widget.boardId),
                                    );
                                  }
                                : null,
                            trailing: canEdit
                                ? IconButton(
                                    tooltip: 'Remover anexo',
                                    icon: const Icon(
                                      Icons.close_rounded,
                                      size: 18,
                                    ),
                                    onPressed: () async {
                                      await ref
                                          .read(boardsRepositoryProvider)
                                          .deleteAttachment(att);
                                      ref.invalidate(
                                        boardDetailProvider(widget.boardId),
                                      );
                                    },
                                  )
                                : null,
                          ),
                        ),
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
