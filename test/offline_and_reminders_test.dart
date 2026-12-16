import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pomquest/features/boards/data/boards_repository.dart';
import 'package:pomquest/features/boards/models/board_models.dart';
import 'package:pomquest/features/offline/data/offline_boards_repository.dart';
import 'package:pomquest/features/offline/data/offline_cache_store.dart';
import 'package:pomquest/features/reminders/deadline_reminder_models.dart';
import 'package:pomquest/features/today/models/today_models.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FlakyBoardsRepository implements BoardsRepository {
  _FlakyBoardsRepository(this._inner);

  final InMemoryBoardsRepository _inner;
  bool failNetwork = false;

  void _check() {
    if (failNetwork) throw Exception('Sem conexão');
  }

  @override
  Future<List<Board>> listBoards() async {
    _check();
    return _inner.listBoards();
  }

  @override
  Future<BoardDetailData> loadBoardDetail(String boardId) async {
    _check();
    return _inner.loadBoardDetail(boardId);
  }

  @override
  Future<int> toggleChecklistItem({
    required String itemId,
    required bool done,
  }) async {
    _check();
    return _inner.toggleChecklistItem(itemId: itemId, done: done);
  }

  @override
  Future<CardCompletionResult> setCardCompleted({
    required String cardId,
    required bool complete,
  }) async {
    _check();
    return _inner.setCardCompleted(cardId: cardId, complete: complete);
  }

  @override
  Future<Board> createBoard({required String title, bool isPersonal = true}) {
    _check();
    return _inner.createBoard(title: title, isPersonal: isPersonal);
  }

  @override
  Future<BoardList> createList({
    required String boardId,
    required String title,
  }) {
    _check();
    return _inner.createList(boardId: boardId, title: title);
  }

  @override
  Future<QuestCard> createCard({
    required String listId,
    required String title,
    String description = '',
    CardUrgency urgency = CardUrgency.medium,
    DateTime? dueDate,
    TimeOfDay? dueTime,
  }) {
    _check();
    return _inner.createCard(
      listId: listId,
      title: title,
      description: description,
      urgency: urgency,
      dueDate: dueDate,
      dueTime: dueTime,
    );
  }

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
  }) {
    _check();
    return _inner.updateCard(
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
  }

  @override
  Future<void> deleteCard(String cardId) {
    _check();
    return _inner.deleteCard(cardId);
  }

  @override
  Future<void> setCardAssignee({
    required String cardId,
    required String userId,
    required bool assigned,
  }) {
    _check();
    return _inner.setCardAssignee(
      cardId: cardId,
      userId: userId,
      assigned: assigned,
    );
  }

  @override
  Future<ChecklistItem> addChecklistItem({
    required String cardId,
    required String text,
  }) {
    _check();
    return _inner.addChecklistItem(cardId: cardId, text: text);
  }

  @override
  Future<void> deleteChecklistItem(String itemId) {
    _check();
    return _inner.deleteChecklistItem(itemId);
  }

  @override
  Future<BoardInvite> createInvite({
    required String boardId,
    required String role,
    String? email,
  }) {
    _check();
    return _inner.createInvite(boardId: boardId, role: role, email: email);
  }

  @override
  Future<String> acceptInvite(String token) {
    _check();
    return _inner.acceptInvite(token);
  }

  @override
  Future<CardAttachment> uploadAttachment({
    required String boardId,
    required String cardId,
    required String fileName,
    required Uint8List bytes,
    required String mimeType,
    required bool isImage,
  }) {
    _check();
    return _inner.uploadAttachment(
      boardId: boardId,
      cardId: cardId,
      fileName: fileName,
      bytes: bytes,
      mimeType: mimeType,
      isImage: isImage,
    );
  }

  @override
  Future<void> deleteAttachment(CardAttachment attachment) {
    _check();
    return _inner.deleteAttachment(attachment);
  }

  @override
  Future<void> setCardCover({required String cardId, String? attachmentId}) {
    _check();
    return _inner.setCardCover(cardId: cardId, attachmentId: attachmentId);
  }

  @override
  Future<void> recordPomodoroDamage(String cardId) {
    _check();
    return _inner.recordPomodoroDamage(cardId);
  }
}

void main() {
  test('agenda lembretes antes do horário de entrega e respeita filtro de 7 dias', () {
    final now = DateTime(2026, 12, 16, 10, 0);
    final items = [
      TodayTaskItem(
        boardId: 'b1',
        boardTitle: 'Meu Quadro',
        listKind: ListKind.todo,
        isPersonalBoard: true,
        card: QuestCard(
          id: 'c-soon',
          listId: 'l1',
          title: 'Entregar relatório',
          dueDate: DateTime(2026, 12, 16),
          dueTime: const TimeOfDay(hour: 14, minute: 0),
        ),
      ),
      TodayTaskItem(
        boardId: 'b1',
        boardTitle: 'Meu Quadro',
        listKind: ListKind.todo,
        isPersonalBoard: true,
        card: QuestCard(
          id: 'c-past',
          listId: 'l1',
          title: 'Já passou',
          dueDate: DateTime(2026, 12, 16),
          dueTime: const TimeOfDay(hour: 10, minute: 30),
        ),
      ),
      TodayTaskItem(
        boardId: 'b1',
        boardTitle: 'Meu Quadro',
        listKind: ListKind.todo,
        isPersonalBoard: true,
        card: QuestCard(
          id: 'c-far',
          listId: 'l1',
          title: 'Mês que vem',
          dueDate: DateTime(2027, 1, 20),
          dueTime: const TimeOfDay(hour: 12, minute: 0),
        ),
      ),
    ];

    final scheduled = computeDeadlineReminders(
      items,
      minutesBefore: 60,
      now: now,
    );
    expect(scheduled.length, 1);
    expect(scheduled.first.cardId, 'c-soon');
    expect(scheduled.first.fireAt, DateTime(2026, 12, 16, 13, 0));

    // Desativado (0 min)
    expect(
      computeDeadlineReminders(items, minutesBefore: 0, now: now),
      isEmpty,
    );
  });

  test('cache local funciona offline, enfileira checklist/conclusão e sincroniza ao voltar', () async {
    SharedPreferences.setMockInitialValues({});
    final inner = InMemoryBoardsRepository();
    final flaky = _FlakyBoardsRepository(inner);
    final cache = OfflineCacheStore();

    var offlineFlag = false;
    var lastPending = 0;

    final repo = OfflineResilientBoardsRepository(
      remote: flaky,
      cache: cache,
      onStatusChanged: ({
        bool? isOffline,
        int? pendingCount,
        bool? isSyncing,
        DateTime? lastSyncedAt,
      }) {
        if (isOffline != null) offlineFlag = isOffline;
        if (pendingCount != null) lastPending = pendingCount;
      },
    );

    // 1) Carrega online -> popula cache
    final boards = await repo.listBoards();
    expect(boards.length, 1);
    final detail = await repo.loadBoardDetail(boards.first.id);
    expect(detail.lists.first.cards.isNotEmpty, isTrue);

    // 2) Simula queda de internet
    flaky.failNetwork = true;
    final cachedBoards = await repo.listBoards();
    expect(cachedBoards.length, 1);
    expect(offlineFlag, isTrue);

    // Marca checklist e conclui card offline
    await repo.toggleChecklistItem(itemId: 'chk-ov-1', done: true);
    await repo.setCardCompleted(cardId: 'card-overdue', complete: true);

    final queued = await cache.loadQueue();
    expect(queued.length, 2);

    // Cache já reflete otimisticamente a conclusão
    final cachedDetail = await repo.loadBoardDetail(boards.first.id);
    final doneList = cachedDetail.lists.firstWhere(
      (l) => l.kind == ListKind.done,
    );
    expect(doneList.cards.any((c) => c.id == 'card-overdue'), isTrue);

    // 3) Conexão volta -> sincroniza fila pendente no remoto
    flaky.failNetwork = false;
    final syncedCount = await repo.flushPendingQueue();
    expect(syncedCount, 2);
    expect(offlineFlag, isFalse);
    expect(await cache.loadQueue(), isEmpty);

    // Verifica que chegou no repositório remoto
    final remoteDetail = await inner.loadBoardDetail(boards.first.id);
    final remoteDone = remoteDetail.lists.firstWhere(
      (l) => l.kind == ListKind.done,
    );
    expect(remoteDone.cards.any((c) => c.id == 'card-overdue'), isTrue);
    expect(lastPending, 0);
  });
}
