import 'package:supabase_flutter/supabase_flutter.dart';

import '../../boards/data/boards_repository.dart';
import '../../boards/models/board_models.dart';
import '../models/today_models.dart';

abstract class TodayRepository {
  String get currentUserId;
  Future<UserProfileSummary> loadProfile();
  Future<List<XpEventEntry>> loadRecentXpEvents();
  Future<void> setDailyRitualEnabled(bool enabled);
  Future<void> setDeadlineReminderMinutes(int minutes);
  Future<int> claimDailyFocusBonus(DateTime day);

  Future<List<TodayTaskItem>> loadCandidates();
  Future<PeriodJobStats> loadJobStats();
  Future<SavedDailyFocus?> loadSavedFocus(DateTime day);
  Future<void> saveCustomFocus(DateTime day, List<String> cardIds);
  Future<void> resetCustomFocus(DateTime day);
}

class SupabaseTodayRepository implements TodayRepository {
  SupabaseTodayRepository(this._client);

  final SupabaseClient _client;

  @override
  String get currentUserId {
    final id = _client.auth.currentUser?.id;
    if (id == null) throw StateError('Usuário não autenticado');
    return id;
  }

  @override
  Future<UserProfileSummary> loadProfile() async {
    final row = await _client
        .from('profiles')
        .select('id, name, xp_total, level, prefs')
        .eq('id', currentUserId)
        .single();
    return UserProfileSummary.fromJson(row);
  }

  @override
  Future<List<XpEventEntry>> loadRecentXpEvents() async {
    final rows = await _client
        .from('xp_events')
        .select('id, source, amount, created_at')
        .eq('user_id', currentUserId)
        .order('created_at', ascending: false)
        .limit(20);
    return rows.map(XpEventEntry.fromJson).toList();
  }

  @override
  Future<void> setDailyRitualEnabled(bool enabled) async {
    await _patchPref('daily_ritual_enabled', enabled);
  }

  @override
  Future<void> setDeadlineReminderMinutes(int minutes) async {
    await _patchPref('deadline_reminder_min', minutes);
  }

  Future<void> _patchPref(String key, Object value) async {
    final current = await _client
        .from('profiles')
        .select('prefs')
        .eq('id', currentUserId)
        .single();
    final prefs = Map<String, dynamic>.from(
      (current['prefs'] as Map<String, dynamic>?) ?? const {},
    );
    prefs[key] = value;

    await _client
        .from('profiles')
        .update({
          'prefs': prefs,
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        })
        .eq('id', currentUserId);
  }

  @override
  Future<int> claimDailyFocusBonus(DateTime day) async {
    try {
      final res = await _client.rpc(
        'claim_daily_focus_bonus',
        params: {'p_day': _formatDay(day)},
      );
      return (res as num?)?.toInt() ?? 0;
    } catch (_) {
      return 0;
    }
  }

  @override
  Future<List<TodayTaskItem>> loadCandidates() async {
    final memberRows = await _client
        .from('board_members')
        .select('role, boards(id, title, owner_id, is_personal)')
        .eq('user_id', currentUserId);

    final boardsById = <String, Board>{};
    for (final row in memberRows) {
      final map = row['boards'] as Map<String, dynamic>?;
      if (map == null) continue;
      final board = Board.fromJson(
        map,
        myRole: (row['role'] as String?) ?? 'viewer',
      );
      boardsById[board.id] = board;
    }

    if (boardsById.isEmpty) return const [];

    final listRows = await _client
        .from('lists')
        .select('id, board_id, title, kind, position')
        .inFilter('board_id', boardsById.keys.toList());

    final listsById = <String, BoardList>{
      for (final row in listRows)
        row['id'] as String: BoardList.fromJson(row),
    };

    final activeListIds = listsById.values
        .where((l) => l.kind != ListKind.done)
        .map((l) => l.id)
        .toList();

    if (activeListIds.isEmpty) return const [];

    final cardRows = await _client
        .from('cards')
        .select(
          'id, list_id, title, description, urgency, due_date, due_time, '
          'completed_at, position, pomodoros_completed, cover_attachment_id, '
          'checklist_items(id, card_id, text, done, position), '
          'card_assignees(user_id)',
        )
        .inFilter('list_id', activeListIds)
        .isFilter('completed_at', null);

    final items = <TodayTaskItem>[];
    for (final row in cardRows) {
      final card = QuestCard.fromJson(row);
      final list = listsById[card.listId];
      if (list == null) continue;
      final board = boardsById[list.boardId];
      if (board == null) continue;
      items.add(
        TodayTaskItem(
          card: card,
          boardId: board.id,
          boardTitle: board.title,
          listKind: list.kind,
          isPersonalBoard: board.isPersonal,
        ),
      );
    }

    return items;
  }

  @override
  Future<PeriodJobStats> loadJobStats() async {
    final now = DateTime.now();
    final startOfWeek = DateTime(
      now.year,
      now.month,
      now.day,
    ).subtract(Duration(days: now.weekday - 1));
    final startOfMonth = DateTime(now.year, now.month, 1);

    final memberRows = await _client
        .from('board_members')
        .select('board_id')
        .eq('user_id', currentUserId);
    final boardIds = memberRows.map((r) => r['board_id'] as String).toList();
    if (boardIds.isEmpty) {
      const zero = JobCounters(todoCount: 0, doingCount: 0, doneCount: 0);
      return const PeriodJobStats(week: zero, month: zero);
    }

    final listRows = await _client
        .from('lists')
        .select('id, kind')
        .inFilter('board_id', boardIds);
    final kindByList = {
      for (final r in listRows)
        r['id'] as String: ListKind.fromDb(r['kind'] as String?),
    };
    if (kindByList.isEmpty) {
      const zero = JobCounters(todoCount: 0, doingCount: 0, doneCount: 0);
      return const PeriodJobStats(week: zero, month: zero);
    }

    final cardRows = await _client
        .from('cards')
        .select('list_id, completed_at')
        .inFilter('list_id', kindByList.keys.toList());

    var todo = 0;
    var doing = 0;
    var doneWeek = 0;
    var doneMonth = 0;

    for (final row in cardRows) {
      final kind = kindByList[row['list_id'] as String] ?? ListKind.todo;
      final completedStr = row['completed_at'] as String?;
      if (completedStr != null || kind == ListKind.done) {
        final completedAt = completedStr != null
            ? DateTime.tryParse(completedStr)?.toLocal()
            : now;
        if (completedAt != null) {
          if (!completedAt.isBefore(startOfWeek)) doneWeek++;
          if (!completedAt.isBefore(startOfMonth)) doneMonth++;
        }
      } else if (kind == ListKind.doing) {
        doing++;
      } else {
        todo++;
      }
    }

    return PeriodJobStats(
      week: JobCounters(todoCount: todo, doingCount: doing, doneCount: doneWeek),
      month: JobCounters(
        todoCount: todo,
        doingCount: doing,
        doneCount: doneMonth,
      ),
    );
  }

  @override
  Future<SavedDailyFocus?> loadSavedFocus(DateTime day) async {
    final row = await _client
        .from('daily_focus')
        .select('card_ids, customized')
        .eq('user_id', currentUserId)
        .eq('day', _formatDay(day))
        .maybeSingle();

    if (row == null) return null;
    final rawIds = (row['card_ids'] as List?) ?? const [];
    return SavedDailyFocus(
      cardIds: rawIds.map((e) => e.toString()).toList(),
      customized: (row['customized'] as bool?) ?? false,
    );
  }

  @override
  Future<void> saveCustomFocus(DateTime day, List<String> cardIds) async {
    await _client.from('daily_focus').upsert({
      'user_id': currentUserId,
      'day': _formatDay(day),
      'card_ids': cardIds,
      'customized': true,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    });
  }

  @override
  Future<void> resetCustomFocus(DateTime day) async {
    await _client
        .from('daily_focus')
        .delete()
        .eq('user_id', currentUserId)
        .eq('day', _formatDay(day));
  }

  String _formatDay(DateTime d) {
    final y = d.year.toString().padLeft(4, '0');
    final m = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    return '$y-$m-$day';
  }
}

class InMemoryTodayRepository implements TodayRepository {
  InMemoryTodayRepository(this._boardsRepo) {
    _boardsRepo.onLocalXpEvent = (amount, source, _) {
      awardLocalXp(amount, source: source);
    };
  }

  final InMemoryBoardsRepository _boardsRepo;
  final List<XpEventEntry> _xpHistory = [];
  int _xpSeq = 1;

  UserProfileSummary _profile = const UserProfileSummary(
    id: 'preview-user',
    name: 'Aventureiro',
    xpTotal: 35,
    level: 1,
    dailyRitualEnabled: true,
    deadlineReminderMin: 60,
  );

  final Map<String, SavedDailyFocus> _savedByDay = {};
  final Set<String> _claimedBonusDays = {};

  @override
  String get currentUserId => 'preview-user';

  @override
  Future<UserProfileSummary> loadProfile() async => _profile;

  @override
  Future<List<XpEventEntry>> loadRecentXpEvents() async =>
      List.unmodifiable(_xpHistory);

  @override
  Future<void> setDailyRitualEnabled(bool enabled) async {
    _profile = _profile.copyWith(dailyRitualEnabled: enabled);
  }

  @override
  Future<void> setDeadlineReminderMinutes(int minutes) async {
    _profile = _profile.copyWith(deadlineReminderMin: minutes);
  }

  @override
  Future<int> claimDailyFocusBonus(DateTime day) async {
    final key = _dayKey(day);
    if (!_claimedBonusDays.add(key)) return 0;
    awardLocalXp(30, source: 'daily_bonus');
    return 30;
  }

  void awardLocalXp(int amount, {String source = 'pomodoro'}) {
    final nextTotal = (_profile.xpTotal + amount) < 0
        ? 0
        : (_profile.xpTotal + amount);
    var lvl = 1;
    var rem = nextTotal;
    while (rem >= 100 * lvl) {
      rem -= 100 * lvl;
      lvl++;
    }
    _profile = _profile.copyWith(xpTotal: nextTotal, level: lvl);
    _xpHistory.insert(
      0,
      XpEventEntry(
        id: 'xp-${_xpSeq++}',
        source: source,
        amount: amount,
        createdAt: DateTime.now(),
      ),
    );
  }

  @override
  Future<List<TodayTaskItem>> loadCandidates() async {
    final boards = await _boardsRepo.listBoards();
    final items = <TodayTaskItem>[];
    for (final board in boards) {
      final detail = await _boardsRepo.loadBoardDetail(board.id);
      for (final list in detail.lists) {
        if (list.kind == ListKind.done) continue;
        for (final card in list.cards) {
          if (card.isCompleted) continue;
          items.add(
            TodayTaskItem(
              card: card,
              boardId: board.id,
              boardTitle: board.title,
              listKind: list.kind,
              isPersonalBoard: board.isPersonal,
            ),
          );
        }
      }
    }
    return items;
  }

  @override
  Future<PeriodJobStats> loadJobStats() async {
    final boards = await _boardsRepo.listBoards();
    var todo = 0;
    var doing = 0;
    var done = 0;
    for (final b in boards) {
      final detail = await _boardsRepo.loadBoardDetail(b.id);
      for (final l in detail.lists) {
        for (final c in l.cards) {
          if (c.isCompleted || l.kind == ListKind.done) {
            done++;
          } else if (l.kind == ListKind.doing) {
            doing++;
          } else {
            todo++;
          }
        }
      }
    }
    final counters = JobCounters(
      todoCount: todo,
      doingCount: doing,
      doneCount: done,
    );
    return PeriodJobStats(week: counters, month: counters);
  }

  @override
  Future<SavedDailyFocus?> loadSavedFocus(DateTime day) async {
    return _savedByDay[_dayKey(day)];
  }

  @override
  Future<void> saveCustomFocus(DateTime day, List<String> cardIds) async {
    _savedByDay[_dayKey(day)] = SavedDailyFocus(
      cardIds: List.unmodifiable(cardIds),
      customized: true,
    );
  }

  @override
  Future<void> resetCustomFocus(DateTime day) async {
    _savedByDay.remove(_dayKey(day));
  }

  String _dayKey(DateTime d) => '${d.year}-${d.month}-${d.day}';
}
