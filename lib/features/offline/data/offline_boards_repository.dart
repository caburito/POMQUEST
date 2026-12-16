import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../boards/data/boards_repository.dart';
import '../../boards/models/board_models.dart';
import '../models/offline_sync_models.dart';
import 'offline_cache_store.dart';

/// Envolve o repositório remoto (Supabase) com cache local + fila offline:
/// - Permite visualizar quadros/cards sem internet;
/// - Permite marcar checklist e concluir cards offline (enfileirando para sync);
/// - Sincroniza a fila automaticamente assim que a conexão volta.
class OfflineResilientBoardsRepository implements BoardsRepository {
  OfflineResilientBoardsRepository({
    required this.remote,
    required this.cache,
    required this.onStatusChanged,
  });

  final BoardsRepository remote;
  final OfflineCacheStore cache;
  final void Function({
    bool? isOffline,
    int? pendingCount,
    bool? isSyncing,
    DateTime? lastSyncedAt,
  })
  onStatusChanged;

  /// Processa ações pendentes em ordem FIFO; para na primeira falha de rede.
  Future<int> flushPendingQueue() async {
    final queue = await cache.loadQueue();
    if (queue.isEmpty) {
      onStatusChanged(pendingCount: 0, isSyncing: false);
      return 0;
    }

    onStatusChanged(isSyncing: true, pendingCount: queue.length);
    final remaining = [...queue];
    var synced = 0;

    while (remaining.isNotEmpty) {
      final action = remaining.first;
      try {
        switch (action.type) {
          case PendingSyncType.toggleChecklist:
            await remote.toggleChecklistItem(
              itemId: action.targetId,
              done: action.value,
            );
          case PendingSyncType.setCardCompleted:
            await remote.setCardCompleted(
              cardId: action.targetId,
              complete: action.value,
            );
        }
        remaining.removeAt(0);
        synced++;
        await cache.saveQueue(remaining);
      } catch (_) {
        onStatusChanged(
          isOffline: true,
          isSyncing: false,
          pendingCount: remaining.length,
        );
        return synced;
      }
    }

    onStatusChanged(
      isOffline: false,
      isSyncing: false,
      pendingCount: 0,
      lastSyncedAt: DateTime.now(),
    );
    return synced;
  }

  @override
  Future<List<Board>> listBoards() async {
    try {
      await flushPendingQueue();
      final boards = await remote.listBoards();
      await cache.saveBoards(boards);
      onStatusChanged(isOffline: false, lastSyncedAt: DateTime.now());
      return boards;
    } catch (_) {
      final cached = await cache.loadBoards();
      if (cached != null) {
        final queue = await cache.loadQueue();
        onStatusChanged(isOffline: true, pendingCount: queue.length);
        return cached;
      }
      rethrow;
    }
  }

  @override
  Future<BoardDetailData> loadBoardDetail(String boardId) async {
    try {
      await flushPendingQueue();
      final detail = await remote.loadBoardDetail(boardId);
      await cache.saveBoardDetail(detail);
      onStatusChanged(isOffline: false, lastSyncedAt: DateTime.now());
      return detail;
    } catch (_) {
      final cached = await cache.loadBoardDetail(boardId);
      if (cached != null) {
        final queue = await cache.loadQueue();
        onStatusChanged(isOffline: true, pendingCount: queue.length);
        return cached;
      }
      rethrow;
    }
  }

  @override
  Future<int> toggleChecklistItem({
    required String itemId,
    required bool done,
  }) async {
    try {
      final xp = await remote.toggleChecklistItem(itemId: itemId, done: done);
      await cache.patchChecklistItemInCache(itemId, done);
      onStatusChanged(isOffline: false);
      return xp;
    } catch (_) {
      await cache.patchChecklistItemInCache(itemId, done);
      final count = await cache.enqueue(
        PendingSyncAction(
          id: 'chk-${DateTime.now().microsecondsSinceEpoch}',
          type: PendingSyncType.toggleChecklist,
          targetId: itemId,
          value: done,
          createdAt: DateTime.now().toUtc(),
        ),
      );
      onStatusChanged(isOffline: true, pendingCount: count);
      return done ? 5 : -5;
    }
  }

  @override
  Future<CardCompletionResult> setCardCompleted({
    required String cardId,
    required bool complete,
  }) async {
    try {
      final res = await remote.setCardCompleted(
        cardId: cardId,
        complete: complete,
      );
      await cache.patchCardCompletionInCache(cardId, complete);
      onStatusChanged(isOffline: false);
      return res;
    } catch (_) {
      final optimistic = await cache.patchCardCompletionInCache(
        cardId,
        complete,
      );
      final count = await cache.enqueue(
        PendingSyncAction(
          id: 'card-${DateTime.now().microsecondsSinceEpoch}',
          type: PendingSyncType.setCardCompleted,
          targetId: cardId,
          value: complete,
          createdAt: DateTime.now().toUtc(),
        ),
      );
      onStatusChanged(isOffline: true, pendingCount: count);
      return optimistic;
    }
  }

  // Demais operações de escrita exigem conexão
  @override
  Future<Board> createBoard({required String title, bool isPersonal = true}) =>
      remote.createBoard(title: title, isPersonal: isPersonal);

  @override
  Future<BoardList> createList({
    required String boardId,
    required String title,
  }) => remote.createList(boardId: boardId, title: title);

  @override
  Future<QuestCard> createCard({
    required String listId,
    required String title,
    String description = '',
    CardUrgency urgency = CardUrgency.medium,
    DateTime? dueDate,
    TimeOfDay? dueTime,
  }) => remote.createCard(
    listId: listId,
    title: title,
    description: description,
    urgency: urgency,
    dueDate: dueDate,
    dueTime: dueTime,
  );

  @override
  Future<void> updateCard({
    required String cardId,
    String? listId,
    String? title,
    String? description,
    CardUrgency? urgency,
    DateTime? dueDate,
    bool clearDueDate = false,
    TimeOfDay? dueTime,
    bool clearDueTime = false,
    DateTime? completedAt,
    bool clearCompletedAt = false,
  }) => remote.updateCard(
    cardId: cardId,
    listId: listId,
    title: title,
    description: description,
    urgency: urgency,
    dueDate: dueDate,
    clearDueDate: clearDueDate,
    dueTime: dueTime,
    clearDueTime: clearDueTime,
    completedAt: completedAt,
    clearCompletedAt: clearCompletedAt,
  );

  @override
  Future<void> deleteCard(String cardId) => remote.deleteCard(cardId);

  @override
  Future<void> setCardAssignee({
    required String cardId,
    required String userId,
    required bool assigned,
  }) => remote.setCardAssignee(
    cardId: cardId,
    userId: userId,
    assigned: assigned,
  );

  @override
  Future<ChecklistItem> addChecklistItem({
    required String cardId,
    required String text,
  }) => remote.addChecklistItem(cardId: cardId, text: text);

  @override
  Future<void> deleteChecklistItem(String itemId) =>
      remote.deleteChecklistItem(itemId);

  @override
  Future<BoardInvite> createInvite({
    required String boardId,
    required String role,
    String? email,
  }) => remote.createInvite(boardId: boardId, role: role, email: email);

  @override
  Future<String> acceptInvite(String token) => remote.acceptInvite(token);

  @override
  Future<CardAttachment> uploadAttachment({
    required String boardId,
    required String cardId,
    required String fileName,
    required Uint8List bytes,
    required String mimeType,
    required bool isImage,
  }) => remote.uploadAttachment(
    boardId: boardId,
    cardId: cardId,
    fileName: fileName,
    bytes: bytes,
    mimeType: mimeType,
    isImage: isImage,
  );

  @override
  Future<void> deleteAttachment(CardAttachment attachment) =>
      remote.deleteAttachment(attachment);

  @override
  Future<void> setCardCover({
    required String cardId,
    String? attachmentId,
  }) => remote.setCardCover(cardId: cardId, attachmentId: attachmentId);

  @override
  Future<void> recordPomodoroDamage(String cardId) =>
      remote.recordPomodoroDamage(cardId);
}
