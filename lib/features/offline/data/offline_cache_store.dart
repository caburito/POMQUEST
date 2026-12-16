import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../boards/models/board_models.dart';
import '../models/offline_sync_models.dart';

/// Armazena cache local dos quadros/cards e a fila de alterações offline.
class OfflineCacheStore {
  static const _boardsKey = 'pomquest_offline_boards_v1';
  static const _detailPrefix = 'pomquest_offline_board_detail_v1_';
  static const _queueKey = 'pomquest_offline_sync_queue_v1';

  Future<SharedPreferences> get _prefs => SharedPreferences.getInstance();

  Future<void> saveBoards(List<Board> boards) async {
    final prefs = await _prefs;
    final payload = boards
        .map(
          (b) => {
            'id': b.id,
            'title': b.title,
            'owner_id': b.ownerId,
            'is_personal': b.isPersonal,
            'my_role': b.myRole,
          },
        )
        .toList();
    await prefs.setString(_boardsKey, jsonEncode(payload));
  }

  Future<List<Board>?> loadBoards() async {
    final prefs = await _prefs;
    final raw = prefs.getString(_boardsKey);
    if (raw == null) return null;
    final decoded = jsonDecode(raw) as List<dynamic>;
    return decoded
        .whereType<Map<String, dynamic>>()
        .map(
          (m) => Board.fromJson(
            m,
            myRole: (m['my_role'] as String?) ?? 'viewer',
          ),
        )
        .toList();
  }

  Future<void> saveBoardDetail(BoardDetailData detail) async {
    final prefs = await _prefs;
    final payload = {
      'board': {
        'id': detail.board.id,
        'title': detail.board.title,
        'owner_id': detail.board.ownerId,
        'is_personal': detail.board.isPersonal,
        'my_role': detail.board.myRole,
      },
      'members': detail.members
          .map((m) => {'user_id': m.userId, 'name': m.name, 'role': m.role})
          .toList(),
      'lists': detail.lists
          .map(
            (l) => {
              'id': l.id,
              'board_id': l.boardId,
              'title': l.title,
              'kind': l.kind.dbValue,
              'position': l.position,
              'cards': l.cards.map(_encodeCard).toList(),
            },
          )
          .toList(),
    };
    await prefs.setString(
      '$_detailPrefix${detail.board.id}',
      jsonEncode(payload),
    );
  }

  Future<BoardDetailData?> loadBoardDetail(String boardId) async {
    final prefs = await _prefs;
    final raw = prefs.getString('$_detailPrefix$boardId');
    if (raw == null) return null;
    final map = jsonDecode(raw) as Map<String, dynamic>;
    final boardMap = map['board'] as Map<String, dynamic>;
    final board = Board.fromJson(
      boardMap,
      myRole: (boardMap['my_role'] as String?) ?? 'viewer',
    );
    final members = ((map['members'] as List?) ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(
          (m) => BoardMemberInfo(
            userId: m['user_id'] as String,
            name: (m['name'] as String?) ?? 'Membro',
            role: (m['role'] as String?) ?? 'viewer',
          ),
        )
        .toList();
    final lists = ((map['lists'] as List?) ?? const [])
        .whereType<Map<String, dynamic>>()
        .map((l) {
          final cards = ((l['cards'] as List?) ?? const [])
              .whereType<Map<String, dynamic>>()
              .map(QuestCard.fromJson)
              .toList();
          return BoardList.fromJson(l, cards: cards);
        })
        .toList();
    return BoardDetailData(board: board, lists: lists, members: members);
  }

  Future<List<PendingSyncAction>> loadQueue() async {
    final prefs = await _prefs;
    final raw = prefs.getString(_queueKey);
    if (raw == null) return const [];
    final decoded = jsonDecode(raw) as List<dynamic>;
    return decoded
        .whereType<Map<String, dynamic>>()
        .map(PendingSyncAction.fromJson)
        .toList();
  }

  Future<void> saveQueue(List<PendingSyncAction> actions) async {
    final prefs = await _prefs;
    await prefs.setString(
      _queueKey,
      jsonEncode(actions.map((a) => a.toJson()).toList()),
    );
  }

  Future<int> enqueue(PendingSyncAction action) async {
    final queue = [...await loadQueue()];
    // Substitui ação anterior pendente para o mesmo alvo+tipo (evita toggles redundantes)
    queue.removeWhere(
      (a) => a.type == action.type && a.targetId == action.targetId,
    );
    queue.add(action);
    await saveQueue(queue);
    return queue.length;
  }

  /// Atualiza o cache local de forma otimista quando um item de checklist é marcado offline.
  Future<void> patchChecklistItemInCache(String itemId, bool done) async {
    final boards = await loadBoards();
    if (boards == null) return;
    for (final board in boards) {
      final detail = await loadBoardDetail(board.id);
      if (detail == null) continue;
      var changed = false;
      final nextLists = <BoardList>[];
      for (final list in detail.lists) {
        final nextCards = <QuestCard>[];
        for (final card in list.cards) {
          final idx = card.checklist.indexWhere((i) => i.id == itemId);
          if (idx == -1) {
            nextCards.add(card);
          } else {
            changed = true;
            final items = [...card.checklist];
            items[idx] = items[idx].copyWith(done: done);
            nextCards.add(card.copyWith(checklist: items));
          }
        }
        nextLists.add(list.copyWith(cards: nextCards));
      }
      if (changed) {
        await saveBoardDetail(
          BoardDetailData(
            board: detail.board,
            lists: nextLists,
            members: detail.members,
          ),
        );
        return;
      }
    }
  }

  /// Atualiza o cache local de forma otimista quando um card é concluído/reaberto offline.
  Future<CardCompletionResult> patchCardCompletionInCache(
    String cardId,
    bool complete,
  ) async {
    final boards = await loadBoards();
    if (boards == null) {
      return const CardCompletionResult(earnedXp: 0, isRaid: false);
    }
    for (final board in boards) {
      final detail = await loadBoardDetail(board.id);
      if (detail == null) continue;

      BoardList? doneList;
      BoardList? todoList;
      for (final l in detail.lists) {
        if (l.kind == ListKind.done) doneList ??= l;
        if (l.kind == ListKind.todo) todoList ??= l;
      }

      QuestCard? found;
      final nextLists = [...detail.lists];
      for (var i = 0; i < nextLists.length; i++) {
        final cIdx = nextLists[i].cards.indexWhere((c) => c.id == cardId);
        if (cIdx == -1) continue;
        found = nextLists[i].cards[cIdx];
        final updated = found.copyWith(
          listId: complete
              ? (doneList?.id ?? found.listId)
              : (todoList?.id ?? found.listId),
          completedAt: complete ? DateTime.now() : null,
          clearCompletedAt: !complete,
        );
        final targetId = updated.listId;
        if (targetId != nextLists[i].id) {
          final oldCards = [...nextLists[i].cards]..removeAt(cIdx);
          nextLists[i] = nextLists[i].copyWith(cards: oldCards);
          final tIdx = nextLists.indexWhere((l) => l.id == targetId);
          if (tIdx != -1) {
            nextLists[tIdx] = nextLists[tIdx].copyWith(
              cards: [...nextLists[tIdx].cards, updated],
            );
          }
        } else {
          final cards = [...nextLists[i].cards];
          cards[cIdx] = updated;
          nextLists[i] = nextLists[i].copyWith(cards: cards);
        }

        await saveBoardDetail(
          BoardDetailData(
            board: detail.board,
            lists: nextLists,
            members: detail.members,
          ),
        );

        final base = found.urgency == CardUrgency.high ? 30 : 20;
        final xp = found.isRaid ? (base * 1.5).round() : base;
        return CardCompletionResult(
          earnedXp: complete ? xp : -xp,
          isRaid: found.isRaid,
        );
      }
    }
    return const CardCompletionResult(earnedXp: 0, isRaid: false);
  }

  Map<String, dynamic> _encodeCard(QuestCard c) {
    String? dueDate;
    if (c.dueDate != null) {
      final d = c.dueDate!;
      dueDate =
          '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
    }
    String? dueTime;
    if (c.dueTime != null) {
      final t = c.dueTime!;
      dueTime =
          '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}:00';
    }
    return {
      'id': c.id,
      'list_id': c.listId,
      'title': c.title,
      'description': c.description,
      'urgency': c.urgency.dbValue,
      'due_date': dueDate,
      'due_time': dueTime,
      'completed_at': c.completedAt?.toUtc().toIso8601String(),
      'position': c.position,
      'card_assignees': c.assigneeIds.map((u) => {'user_id': u}).toList(),
      'checklist_items': c.checklist
          .map(
            (i) => {
              'id': i.id,
              'card_id': i.cardId,
              'text': i.text,
              'done': i.done,
              'position': i.position,
            },
          )
          .toList(),
    };
  }
}
