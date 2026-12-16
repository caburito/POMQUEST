import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/board_models.dart';

abstract class BoardsRepository {
  Future<List<Board>> listBoards();
  Future<Board> createBoard({required String title, bool isPersonal = true});
  Future<BoardDetailData> loadBoardDetail(String boardId);

  Future<BoardList> createList({
    required String boardId,
    required String title,
  });

  Future<QuestCard> createCard({
    required String listId,
    required String title,
    String description = '',
    CardUrgency urgency = CardUrgency.medium,
    DateTime? dueDate,
    TimeOfDay? dueTime,
  });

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
  });

  Future<void> deleteCard(String cardId);

  Future<CardCompletionResult> setCardCompleted({
    required String cardId,
    required bool complete,
  });

  Future<void> setCardAssignee({
    required String cardId,
    required String userId,
    required bool assigned,
  });

  Future<ChecklistItem> addChecklistItem({
    required String cardId,
    required String text,
  });

  /// Retorna o XP ganho (+5) ou estornado (-5).
  Future<int> toggleChecklistItem({
    required String itemId,
    required bool done,
  });

  Future<void> deleteChecklistItem(String itemId);

  Future<BoardInvite> createInvite({
    required String boardId,
    required String role,
    String? email,
  });

  Future<String> acceptInvite(String token);

  Future<CardAttachment> uploadAttachment({
    required String boardId,
    required String cardId,
    required String fileName,
    required Uint8List bytes,
    required String mimeType,
    required bool isImage,
  });

  Future<void> deleteAttachment(CardAttachment attachment);

  Future<void> setCardCover({
    required String cardId,
    String? attachmentId,
  });

  /// Registra localmente o dano de um Pomodoro concluído no card (no Supabase já ocorre na RPC).
  Future<void> recordPomodoroDamage(String cardId);
}

class SupabaseBoardsRepository implements BoardsRepository {
  SupabaseBoardsRepository(this._client);

  final SupabaseClient _client;

  String get _uid {
    final id = _client.auth.currentUser?.id;
    if (id == null) throw StateError('Usuário não autenticado');
    return id;
  }

  @override
  Future<List<Board>> listBoards() async {
    final rows = await _client
        .from('board_members')
        .select('role, boards(id, title, owner_id, is_personal)')
        .eq('user_id', _uid)
        .order('created_at', ascending: true);

    final result = <Board>[];
    for (final row in rows) {
      final boardMap = row['boards'] as Map<String, dynamic>?;
      if (boardMap == null) continue;
      result.add(
        Board.fromJson(
          boardMap,
          myRole: (row['role'] as String?) ?? 'viewer',
        ),
      );
    }
    return result;
  }

  @override
  Future<Board> createBoard({
    required String title,
    bool isPersonal = true,
  }) async {
    final inserted = await _client
        .from('boards')
        .insert({
          'title': title.trim(),
          'owner_id': _uid,
          'is_personal': isPersonal,
        })
        .select('id, title, owner_id, is_personal')
        .single();

    return Board.fromJson(inserted, myRole: 'owner');
  }

  @override
  Future<BoardDetailData> loadBoardDetail(String boardId) async {
    final memberRow = await _client
        .from('board_members')
        .select('role, boards(id, title, owner_id, is_personal)')
        .eq('board_id', boardId)
        .eq('user_id', _uid)
        .single();

    final board = Board.fromJson(
      memberRow['boards'] as Map<String, dynamic>,
      myRole: (memberRow['role'] as String?) ?? 'viewer',
    );

    final listRows = await _client
        .from('lists')
        .select('id, board_id, title, kind, position')
        .eq('board_id', boardId)
        .order('position', ascending: true);

    final listIds = listRows.map((r) => r['id'] as String).toList();
    final cardsByList = <String, List<QuestCard>>{};

    if (listIds.isNotEmpty) {
      final cardRows = await _client
          .from('cards')
          .select(
            'id, list_id, title, description, urgency, due_date, due_time, '
            'completed_at, position, pomodoros_completed, cover_attachment_id, '
            'checklist_items(id, card_id, text, done, position), '
            'card_assignees(user_id), '
            'card_attachments!card_attachments_card_id_fkey(id, card_id, board_id, file_name, mime_type, size_bytes, storage_path, is_image)',
          )
          .inFilter('list_id', listIds)
          .order('position', ascending: true);

      final parsedCards = <QuestCard>[];
      final storagePaths = <String>[];
      for (final row in cardRows) {
        final card = QuestCard.fromJson(row);
        parsedCards.add(card);
        for (final att in card.attachments) {
          if (att.storagePath.isNotEmpty) storagePaths.add(att.storagePath);
        }
      }

      final signedByPath = <String, String>{};
      if (storagePaths.isNotEmpty) {
        await Future.wait(
          storagePaths.map((path) async {
            try {
              final url = await _client.storage
                  .from('card-attachments')
                  .createSignedUrl(path, 3600);
              if (url.isNotEmpty) signedByPath[path] = url;
            } catch (_) {}
          }),
        );
      }

      for (final card in parsedCards) {
        final hydrated = card.attachments.isEmpty
            ? card
            : card.copyWith(
                attachments: card.attachments
                    .map(
                      (a) => a.copyWith(signedUrl: signedByPath[a.storagePath]),
                    )
                    .toList(),
              );
        cardsByList.putIfAbsent(hydrated.listId, () => []).add(hydrated);
      }
    }

    final lists = listRows
        .map(
          (r) => BoardList.fromJson(
            r,
            cards: cardsByList[r['id'] as String] ?? const [],
          ),
        )
        .toList();

    final members = <BoardMemberInfo>[];
    try {
      final memberRows = await _client
          .from('board_members')
          .select('user_id, role, profiles(name)')
          .eq('board_id', boardId);
      for (final m in memberRows) {
        final prof = m['profiles'] as Map<String, dynamic>?;
        final rawName = (prof?['name'] as String?)?.trim();
        members.add(
          BoardMemberInfo(
            userId: m['user_id'] as String,
            name: (rawName != null && rawName.isNotEmpty)
                ? rawName
                : 'Membro',
            role: (m['role'] as String?) ?? 'viewer',
          ),
        );
      }
    } catch (_) {}

    return BoardDetailData(board: board, lists: lists, members: members);
  }

  @override
  Future<BoardList> createList({
    required String boardId,
    required String title,
  }) async {
    final existing = await _client
        .from('lists')
        .select('position')
        .eq('board_id', boardId)
        .order('position', ascending: false)
        .limit(1);

    final nextPos = existing.isEmpty
        ? 1000.0
        : (((existing.first['position'] as num?) ?? 0).toDouble() + 1000.0);

    final row = await _client
        .from('lists')
        .insert({
          'board_id': boardId,
          'title': title.trim(),
          'kind': 'custom',
          'position': nextPos,
        })
        .select('id, board_id, title, kind, position')
        .single();

    return BoardList.fromJson(row);
  }

  @override
  Future<QuestCard> createCard({
    required String listId,
    required String title,
    String description = '',
    CardUrgency urgency = CardUrgency.medium,
    DateTime? dueDate,
    TimeOfDay? dueTime,
  }) async {
    final existing = await _client
        .from('cards')
        .select('position')
        .eq('list_id', listId)
        .order('position', ascending: false)
        .limit(1);

    final nextPos = existing.isEmpty
        ? 1000.0
        : (((existing.first['position'] as num?) ?? 0).toDouble() + 1000.0);

    final row = await _client
        .from('cards')
        .insert({
          'list_id': listId,
          'title': title.trim(),
          'description': description.trim(),
          'urgency': urgency.dbValue,
          'due_date': _formatDate(dueDate),
          'due_time': _formatTime(dueTime),
          'position': nextPos,
          'created_by': _uid,
        })
        .select(
          'id, list_id, title, description, urgency, due_date, due_time, '
          'completed_at, position',
        )
        .single();

    return QuestCard.fromJson(row);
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
  }) async {
    final payload = <String, dynamic>{
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    };
    if (listId != null) payload['list_id'] = listId;
    if (title != null) payload['title'] = title.trim();
    if (description != null) payload['description'] = description.trim();
    if (urgency != null) payload['urgency'] = urgency.dbValue;
    if (clearDueDate) {
      payload['due_date'] = null;
    } else if (dueDate != null) {
      payload['due_date'] = _formatDate(dueDate);
    }
    if (clearDueTime) {
      payload['due_time'] = null;
    } else if (dueTime != null) {
      payload['due_time'] = _formatTime(dueTime);
    }
    if (clearCompletedAt) {
      payload['completed_at'] = null;
    } else if (completedAt != null) {
      payload['completed_at'] = completedAt.toUtc().toIso8601String();
    }

    await _client.from('cards').update(payload).eq('id', cardId);
  }

  @override
  Future<void> deleteCard(String cardId) async {
    await _client.from('cards').delete().eq('id', cardId);
  }

  @override
  Future<CardCompletionResult> setCardCompleted({
    required String cardId,
    required bool complete,
  }) async {
    final res = await _client.rpc(
      'toggle_card_completion',
      params: {'p_card_id': cardId, 'p_complete': complete},
    );
    if (res is Map) {
      return CardCompletionResult(
        earnedXp: (res['earned_xp'] as num?)?.toInt() ?? 0,
        isRaid: (res['is_raid'] as bool?) ?? false,
      );
    }
    return const CardCompletionResult(earnedXp: 0, isRaid: false);
  }

  @override
  Future<void> setCardAssignee({
    required String cardId,
    required String userId,
    required bool assigned,
  }) async {
    if (assigned) {
      await _client.from('card_assignees').upsert({
        'card_id': cardId,
        'user_id': userId,
      });
    } else {
      await _client
          .from('card_assignees')
          .delete()
          .eq('card_id', cardId)
          .eq('user_id', userId);
    }
  }

  @override
  Future<ChecklistItem> addChecklistItem({
    required String cardId,
    required String text,
  }) async {
    final existing = await _client
        .from('checklist_items')
        .select('position')
        .eq('card_id', cardId)
        .order('position', ascending: false)
        .limit(1);

    final nextPos = existing.isEmpty
        ? 1000.0
        : (((existing.first['position'] as num?) ?? 0).toDouble() + 1000.0);

    final row = await _client
        .from('checklist_items')
        .insert({
          'card_id': cardId,
          'text': text.trim(),
          'done': false,
          'position': nextPos,
        })
        .select('id, card_id, text, done, position')
        .single();

    return ChecklistItem.fromJson(row);
  }

  @override
  Future<int> toggleChecklistItem({
    required String itemId,
    required bool done,
  }) async {
    try {
      final res = await _client.rpc(
        'toggle_checklist_item_xp',
        params: {'p_item_id': itemId, 'p_done': done},
      );
      return (res as num?)?.toInt() ?? 0;
    } catch (_) {
      await _client
          .from('checklist_items')
          .update({'done': done})
          .eq('id', itemId);
      return 0;
    }
  }

  @override
  Future<void> deleteChecklistItem(String itemId) async {
    await _client.from('checklist_items').delete().eq('id', itemId);
  }

  @override
  Future<BoardInvite> createInvite({
    required String boardId,
    required String role,
    String? email,
  }) async {
    final row = await _client
        .from('invites')
        .insert({
          'board_id': boardId,
          'role': role,
          'email': (email != null && email.trim().isNotEmpty)
              ? email.trim()
              : null,
          'created_by': _uid,
        })
        .select('id, board_id, token, role, email')
        .single();

    return BoardInvite.fromJson(row);
  }

  @override
  Future<String> acceptInvite(String token) async {
    final boardId = await _client.rpc(
      'accept_board_invite',
      params: {'p_token': token.trim()},
    );
    return boardId as String;
  }

  @override
  Future<CardAttachment> uploadAttachment({
    required String boardId,
    required String cardId,
    required String fileName,
    required Uint8List bytes,
    required String mimeType,
    required bool isImage,
  }) async {
    final sanitized = fileName
        .replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_')
        .replaceAll(RegExp(r'_+'), '_');
    final stamp = DateTime.now().microsecondsSinceEpoch;
    final storagePath = '$boardId/$cardId/${stamp}_$sanitized';

    await _client.storage.from('card-attachments').uploadBinary(
          storagePath,
          bytes,
          fileOptions: FileOptions(contentType: mimeType, upsert: false),
        );

    final row = await _client
        .from('card_attachments')
        .insert({
          'card_id': cardId,
          'board_id': boardId,
          'file_name': fileName,
          'mime_type': mimeType,
          'size_bytes': bytes.length,
          'storage_path': storagePath,
          'is_image': isImage,
          'uploaded_by': _uid,
        })
        .select(
          'id, card_id, board_id, file_name, mime_type, size_bytes, storage_path, is_image',
        )
        .single();

    String? signedUrl;
    try {
      signedUrl = await _client.storage
          .from('card-attachments')
          .createSignedUrl(storagePath, 3600);
    } catch (_) {}

    return CardAttachment.fromJson(row, signedUrl: signedUrl);
  }

  @override
  Future<void> deleteAttachment(CardAttachment attachment) async {
    if (attachment.storagePath.isNotEmpty) {
      try {
        await _client.storage
            .from('card-attachments')
            .remove([attachment.storagePath]);
      } catch (_) {}
    }
    await _client.from('card_attachments').delete().eq('id', attachment.id);
  }

  @override
  Future<void> setCardCover({
    required String cardId,
    String? attachmentId,
  }) async {
    await _client
        .from('cards')
        .update({
          'cover_attachment_id': attachmentId,
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        })
        .eq('id', cardId);
  }

  @override
  Future<void> recordPomodoroDamage(String cardId) async {
    // Já incrementado atomicamente pela RPC complete_pomodoro_session no servidor.
  }

  String? _formatDate(DateTime? d) {
    if (d == null) return null;
    final y = d.year.toString().padLeft(4, '0');
    final m = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    return '$y-$m-$day';
  }

  String? _formatTime(TimeOfDay? t) {
    if (t == null) return null;
    final h = t.hour.toString().padLeft(2, '0');
    final m = t.minute.toString().padLeft(2, '0');
    return '$h:$m:00';
  }
}

/// Repositório em memória para modo preview e testes de widget.
class InMemoryBoardsRepository implements BoardsRepository {
  InMemoryBoardsRepository() {
    _seed();
  }

  int _seq = 100;
  final List<Board> _boards = [];
  final Map<String, List<BoardList>> _listsByBoard = {};
  final Map<String, int> _awardedCardXp = {};
  void Function(int amount, String source, String? refId)? onLocalXpEvent;

  static const _previewMembers = [
    BoardMemberInfo(userId: 'preview-user', name: 'Você', role: 'owner'),
    BoardMemberInfo(userId: 'mate-2', name: 'Alex (Equipe)', role: 'editor'),
    BoardMemberInfo(userId: 'mate-3', name: 'Sam (Equipe)', role: 'editor'),
  ];

  String _nextId(String prefix) => '$prefix-${++_seq}';

  void _seed() {
    const boardId = 'preview-board-1';
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));

    _boards.add(
      const Board(
        id: boardId,
        title: 'Meu Quadro',
        ownerId: 'preview-user',
        isPersonal: true,
      ),
    );
    _listsByBoard[boardId] = [
      BoardList(
        id: 'list-todo',
        boardId: boardId,
        title: 'A fazer',
        kind: ListKind.todo,
        position: 1000,
        cards: [
          QuestCard(
            id: 'card-overdue',
            listId: 'list-todo',
            title: 'Responder e-mail do orientador',
            description: 'Ficou pendente ontem — leva menos de 10 minutos.',
            urgency: CardUrgency.medium,
            dueDate: yesterday,
            dueTime: const TimeOfDay(hour: 18, minute: 0),
            position: 500,
            checklist: const [
              ChecklistItem(
                id: 'chk-ov-1',
                cardId: 'card-overdue',
                text: 'Anexar rascunho atualizado e enviar',
                done: false,
                position: 1000,
              ),
            ],
          ),
          QuestCard(
            id: 'card-1',
            listId: 'list-todo',
            title: 'Entregar apresentação do projeto',
            description: 'Revisar slides e testar demo antes das 17h.',
            urgency: CardUrgency.high,
            dueDate: today,
            dueTime: const TimeOfDay(hour: 17, minute: 0),
            position: 1000,
            checklist: const [
              ChecklistItem(
                id: 'chk-1',
                cardId: 'card-1',
                text: 'Exportar gráficos finais',
                done: true,
                position: 1000,
              ),
              ChecklistItem(
                id: 'chk-2',
                cardId: 'card-1',
                text: 'Revisar os 3 pontos principais em voz alta',
                done: false,
                position: 2000,
              ),
            ],
          ),
          QuestCard(
            id: 'card-2',
            listId: 'list-todo',
            title: 'Planejar semana com a equipe',
            description: 'Definir entregas e dividir subtarefas.',
            urgency: CardUrgency.medium,
            dueDate: today,
            dueTime: const TimeOfDay(hour: 19, minute: 30),
            position: 2000,
            assigneeIds: const ['preview-user', 'mate-2'],
          ),
          const QuestCard(
            id: 'card-3',
            listId: 'list-todo',
            title: 'Organizar pasta de referências',
            description: 'Sem pressa — fica recolhida fora das 3 urgências.',
            urgency: CardUrgency.low,
            position: 3000,
          ),
        ],
      ),
      const BoardList(
        id: 'list-doing',
        boardId: boardId,
        title: 'Fazendo',
        kind: ListKind.doing,
        position: 2000,
      ),
      const BoardList(
        id: 'list-done',
        boardId: boardId,
        title: 'Concluído',
        kind: ListKind.done,
        position: 3000,
      ),
    ];
  }

  @override
  Future<List<Board>> listBoards() async => List.unmodifiable(_boards);

  @override
  Future<Board> createBoard({
    required String title,
    bool isPersonal = true,
  }) async {
    final id = _nextId('board');
    final board = Board(
      id: id,
      title: title.trim(),
      ownerId: 'preview-user',
      isPersonal: isPersonal,
    );
    _boards.add(board);
    _listsByBoard[id] = [
      BoardList(
        id: _nextId('list'),
        boardId: id,
        title: 'A fazer',
        kind: ListKind.todo,
        position: 1000,
      ),
      BoardList(
        id: _nextId('list'),
        boardId: id,
        title: 'Fazendo',
        kind: ListKind.doing,
        position: 2000,
      ),
      BoardList(
        id: _nextId('list'),
        boardId: id,
        title: 'Concluído',
        kind: ListKind.done,
        position: 3000,
      ),
    ];
    return board;
  }

  @override
  Future<BoardDetailData> loadBoardDetail(String boardId) async {
    final board = _boards.firstWhere((b) => b.id == boardId);
    final lists = _listsByBoard[boardId] ?? const [];
    return BoardDetailData(
      board: board,
      lists: List.unmodifiable(lists),
      members: _previewMembers,
    );
  }

  @override
  Future<BoardList> createList({
    required String boardId,
    required String title,
  }) async {
    final lists = _listsByBoard.putIfAbsent(boardId, () => []);
    final list = BoardList(
      id: _nextId('list'),
      boardId: boardId,
      title: title.trim(),
      kind: ListKind.custom,
      position: (lists.length + 1) * 1000.0,
    );
    lists.add(list);
    return list;
  }

  @override
  Future<QuestCard> createCard({
    required String listId,
    required String title,
    String description = '',
    CardUrgency urgency = CardUrgency.medium,
    DateTime? dueDate,
    TimeOfDay? dueTime,
  }) async {
    for (final lists in _listsByBoard.values) {
      final idx = lists.indexWhere((l) => l.id == listId);
      if (idx != -1) {
        final list = lists[idx];
        final card = QuestCard(
          id: _nextId('card'),
          listId: listId,
          title: title.trim(),
          description: description.trim(),
          urgency: urgency,
          dueDate: dueDate,
          dueTime: dueTime,
          position: (list.cards.length + 1) * 1000.0,
        );
        lists[idx] = list.copyWith(cards: [...list.cards, card]);
        return card;
      }
    }
    throw StateError('Lista não encontrada');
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
  }) async {
    for (final lists in _listsByBoard.values) {
      for (var i = 0; i < lists.length; i++) {
        final cIdx = lists[i].cards.indexWhere((c) => c.id == cardId);
        if (cIdx == -1) continue;
        final updated = lists[i].cards[cIdx].copyWith(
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
        if (listId != null && listId != lists[i].id) {
          final oldCards = [...lists[i].cards]..removeAt(cIdx);
          lists[i] = lists[i].copyWith(cards: oldCards);
          final targetIdx = lists.indexWhere((l) => l.id == listId);
          if (targetIdx != -1) {
            lists[targetIdx] = lists[targetIdx].copyWith(
              cards: [...lists[targetIdx].cards, updated],
            );
          }
        } else {
          final nextCards = [...lists[i].cards];
          nextCards[cIdx] = updated;
          lists[i] = lists[i].copyWith(cards: nextCards);
        }
        return;
      }
    }
  }

  @override
  Future<void> deleteCard(String cardId) async {
    for (final lists in _listsByBoard.values) {
      for (var i = 0; i < lists.length; i++) {
        final next = lists[i].cards.where((c) => c.id != cardId).toList();
        if (next.length != lists[i].cards.length) {
          lists[i] = lists[i].copyWith(cards: next);
          return;
        }
      }
    }
  }

  @override
  Future<CardCompletionResult> setCardCompleted({
    required String cardId,
    required bool complete,
  }) async {
    for (final lists in _listsByBoard.values) {
      BoardList? doneList;
      BoardList? todoList;
      for (final l in lists) {
        if (l.kind == ListKind.done) doneList ??= l;
        if (l.kind == ListKind.todo) todoList ??= l;
      }
      for (var i = 0; i < lists.length; i++) {
        final cIdx = lists[i].cards.indexWhere((c) => c.id == cardId);
        if (cIdx == -1) continue;
        final card = lists[i].cards[cIdx];
        if (complete && !card.isCompleted) {
          await updateCard(
            cardId: cardId,
            listId: doneList?.id ?? card.listId,
            completedAt: DateTime.now(),
          );
          final base = card.urgency == CardUrgency.high ? 30 : 20;
          final earned = card.isRaid ? (base * 1.5).round() : base;
          _awardedCardXp[cardId] = earned;
          onLocalXpEvent?.call(earned, card.isRaid ? 'raid' : 'card', cardId);
          return CardCompletionResult(earnedXp: earned, isRaid: card.isRaid);
        } else if (!complete && card.isCompleted) {
          await updateCard(
            cardId: cardId,
            listId: todoList?.id ?? card.listId,
            clearCompletedAt: true,
          );
          final prev = _awardedCardXp.remove(cardId) ?? 0;
          if (prev > 0) {
            onLocalXpEvent?.call(-prev, 'undo', cardId);
          }
          return CardCompletionResult(earnedXp: -prev, isRaid: false);
        }
      }
    }
    return const CardCompletionResult(earnedXp: 0, isRaid: false);
  }

  @override
  Future<void> setCardAssignee({
    required String cardId,
    required String userId,
    required bool assigned,
  }) async {
    for (final lists in _listsByBoard.values) {
      for (var i = 0; i < lists.length; i++) {
        final cIdx = lists[i].cards.indexWhere((c) => c.id == cardId);
        if (cIdx == -1) continue;
        final card = lists[i].cards[cIdx];
        final nextAssignees = [...card.assigneeIds];
        if (assigned) {
          if (!nextAssignees.contains(userId)) nextAssignees.add(userId);
        } else {
          nextAssignees.remove(userId);
        }
        final nextCards = [...lists[i].cards];
        nextCards[cIdx] = card.copyWith(assigneeIds: nextAssignees);
        lists[i] = lists[i].copyWith(cards: nextCards);
        return;
      }
    }
  }

  @override
  Future<ChecklistItem> addChecklistItem({
    required String cardId,
    required String text,
  }) async {
    for (final lists in _listsByBoard.values) {
      for (var i = 0; i < lists.length; i++) {
        final cIdx = lists[i].cards.indexWhere((c) => c.id == cardId);
        if (cIdx == -1) continue;
        final card = lists[i].cards[cIdx];
        final item = ChecklistItem(
          id: _nextId('chk'),
          cardId: cardId,
          text: text.trim(),
          done: false,
          position: (card.checklist.length + 1) * 1000.0,
        );
        final nextCards = [...lists[i].cards];
        nextCards[cIdx] = card.copyWith(checklist: [...card.checklist, item]);
        lists[i] = lists[i].copyWith(cards: nextCards);
        return item;
      }
    }
    throw StateError('Card não encontrado');
  }

  @override
  Future<int> toggleChecklistItem({
    required String itemId,
    required bool done,
  }) async {
    for (final lists in _listsByBoard.values) {
      for (var i = 0; i < lists.length; i++) {
        for (var c = 0; c < lists[i].cards.length; c++) {
          final card = lists[i].cards[c];
          final idx = card.checklist.indexWhere((it) => it.id == itemId);
          if (idx == -1) continue;
          final wasDone = card.checklist[idx].done;
          final items = [...card.checklist];
          items[idx] = items[idx].copyWith(done: done);
          final nextCards = [...lists[i].cards];
          nextCards[c] = card.copyWith(checklist: items);
          lists[i] = lists[i].copyWith(cards: nextCards);
          if (done && !wasDone) {
            onLocalXpEvent?.call(5, 'checklist_item', itemId);
            return 5;
          } else if (!done && wasDone) {
            onLocalXpEvent?.call(-5, 'undo', itemId);
            return -5;
          }
          return 0;
        }
      }
    }
    return 0;
  }

  @override
  Future<void> deleteChecklistItem(String itemId) async {
    for (final lists in _listsByBoard.values) {
      for (var i = 0; i < lists.length; i++) {
        for (var c = 0; c < lists[i].cards.length; c++) {
          final card = lists[i].cards[c];
          final next = card.checklist.where((it) => it.id != itemId).toList();
          if (next.length != card.checklist.length) {
            final nextCards = [...lists[i].cards];
            nextCards[c] = card.copyWith(checklist: next);
            lists[i] = lists[i].copyWith(cards: nextCards);
            return;
          }
        }
      }
    }
  }

  @override
  Future<BoardInvite> createInvite({
    required String boardId,
    required String role,
    String? email,
  }) async {
    return BoardInvite(
      id: _nextId('inv'),
      boardId: boardId,
      token: 'preview-token-${++_seq}',
      role: role,
      email: email,
    );
  }

  @override
  Future<String> acceptInvite(String token) async => _boards.first.id;

  @override
  Future<CardAttachment> uploadAttachment({
    required String boardId,
    required String cardId,
    required String fileName,
    required Uint8List bytes,
    required String mimeType,
    required bool isImage,
  }) async {
    final att = CardAttachment(
      id: _nextId('att'),
      cardId: cardId,
      boardId: boardId,
      fileName: fileName,
      mimeType: mimeType,
      sizeBytes: bytes.length,
      storagePath: 'local/$boardId/$cardId/$fileName',
      isImage: isImage,
      localBytes: bytes,
    );
    for (final lists in _listsByBoard.values) {
      for (var i = 0; i < lists.length; i++) {
        final cIdx = lists[i].cards.indexWhere((c) => c.id == cardId);
        if (cIdx == -1) continue;
        final card = lists[i].cards[cIdx];
        final nextCards = [...lists[i].cards];
        nextCards[cIdx] = card.copyWith(
          attachments: [att, ...card.attachments],
        );
        lists[i] = lists[i].copyWith(cards: nextCards);
        return att;
      }
    }
    return att;
  }

  @override
  Future<void> deleteAttachment(CardAttachment attachment) async {
    for (final lists in _listsByBoard.values) {
      for (var i = 0; i < lists.length; i++) {
        final cIdx = lists[i].cards.indexWhere(
          (c) => c.id == attachment.cardId,
        );
        if (cIdx == -1) continue;
        final card = lists[i].cards[cIdx];
        final nextCards = [...lists[i].cards];
        nextCards[cIdx] = card.copyWith(
          attachments:
              card.attachments.where((a) => a.id != attachment.id).toList(),
          clearCoverAttachmentId: card.coverAttachmentId == attachment.id,
        );
        lists[i] = lists[i].copyWith(cards: nextCards);
        return;
      }
    }
  }

  @override
  Future<void> setCardCover({
    required String cardId,
    String? attachmentId,
  }) async {
    for (final lists in _listsByBoard.values) {
      for (var i = 0; i < lists.length; i++) {
        final cIdx = lists[i].cards.indexWhere((c) => c.id == cardId);
        if (cIdx == -1) continue;
        final card = lists[i].cards[cIdx];
        final nextCards = [...lists[i].cards];
        nextCards[cIdx] = card.copyWith(
          coverAttachmentId: attachmentId,
          clearCoverAttachmentId: attachmentId == null,
        );
        lists[i] = lists[i].copyWith(cards: nextCards);
        return;
      }
    }
  }

  @override
  Future<void> recordPomodoroDamage(String cardId) async {
    for (final lists in _listsByBoard.values) {
      for (var i = 0; i < lists.length; i++) {
        final cIdx = lists[i].cards.indexWhere((c) => c.id == cardId);
        if (cIdx == -1) continue;
        final card = lists[i].cards[cIdx];
        final nextCards = [...lists[i].cards];
        nextCards[cIdx] = card.copyWith(
          pomodorosCompleted: card.pomodorosCompleted + 1,
        );
        lists[i] = lists[i].copyWith(cards: nextCards);
        return;
      }
    }
  }
}
