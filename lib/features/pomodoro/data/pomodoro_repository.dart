import 'package:supabase_flutter/supabase_flutter.dart';

import '../../boards/data/boards_repository.dart';
import '../../boards/models/board_models.dart';
import '../../today/data/today_repository.dart';
import '../models/pomodoro_models.dart';

abstract class PomodoroRepository {
  Future<PomodoroSettings> loadSettings();
  Future<void> saveSettings(PomodoroSettings settings);

  Future<PomodoroSession?> loadRunningSession();
  Future<int> countCompletedFocusToday();

  Future<PomodoroSession> startSession({
    required PomodoroPhase phase,
    required int durationSeconds,
    String? cardId,
    String? cardTitle,
  });

  Future<PomodoroSession> pauseSession(PomodoroSession session);
  Future<PomodoroSession> resumeSession(PomodoroSession session);
  Future<void> cancelSession(String sessionId);

  /// Conclui a sessão e retorna o XP ganho (`10` se foco, `0` se pausa).
  Future<int> completeSession(PomodoroSession session);
}

class SupabasePomodoroRepository implements PomodoroRepository {
  SupabasePomodoroRepository(this._client);

  final SupabaseClient _client;

  String get _uid {
    final id = _client.auth.currentUser?.id;
    if (id == null) throw StateError('Usuário não autenticado');
    return id;
  }

  @override
  Future<PomodoroSettings> loadSettings() async {
    final row = await _client
        .from('profiles')
        .select('pomodoro_settings')
        .eq('id', _uid)
        .single();
    return PomodoroSettings.fromJson(
      row['pomodoro_settings'] as Map<String, dynamic>?,
    );
  }

  @override
  Future<void> saveSettings(PomodoroSettings settings) async {
    await _client
        .from('profiles')
        .update({
          'pomodoro_settings': settings.toJson(),
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        })
        .eq('id', _uid);
  }

  @override
  Future<PomodoroSession?> loadRunningSession() async {
    final row = await _client
        .from('pomodoro_sessions')
        .select(
          'id, user_id, card_id, phase, status, duration_s, started_at, '
          'paused_at, pause_total_s, cards(title)',
        )
        .eq('user_id', _uid)
        .inFilter('status', ['active', 'paused'])
        .maybeSingle();

    if (row == null) return null;
    return PomodoroSession.fromJson(row);
  }

  @override
  Future<int> countCompletedFocusToday() async {
    final nowLocal = DateTime.now();
    final startOfDayUtc = DateTime(
      nowLocal.year,
      nowLocal.month,
      nowLocal.day,
    ).toUtc();

    final rows = await _client
        .from('pomodoro_sessions')
        .select('id')
        .eq('user_id', _uid)
        .eq('phase', 'focus')
        .eq('status', 'completed')
        .gte('started_at', startOfDayUtc.toIso8601String());

    return rows.length;
  }

  @override
  Future<PomodoroSession> startSession({
    required PomodoroPhase phase,
    required int durationSeconds,
    String? cardId,
    String? cardTitle,
  }) async {
    // Cancela qualquer sessão anterior ativa/pausada para respeitar o índice único
    await _client
        .from('pomodoro_sessions')
        .update({
          'status': 'cancelled',
          'paused_at': null,
          'ended_at': DateTime.now().toUtc().toIso8601String(),
        })
        .eq('user_id', _uid)
        .inFilter('status', ['active', 'paused']);

    final inserted = await _client
        .from('pomodoro_sessions')
        .insert({
          'user_id': _uid,
          'card_id': cardId,
          'phase': phase.dbValue,
          'status': 'active',
          'duration_s': durationSeconds,
          'started_at': DateTime.now().toUtc().toIso8601String(),
          'pause_total_s': 0,
        })
        .select(
          'id, user_id, card_id, phase, status, duration_s, started_at, '
          'paused_at, pause_total_s, cards(title)',
        )
        .single();

    if (phase == PomodoroPhase.focus && cardId != null) {
      await _moveCardToDoingIfPossible(cardId);
    }

    final parsed = PomodoroSession.fromJson(inserted);
    return cardTitle != null && parsed.cardTitle == null
        ? parsed.copyWith(cardTitle: cardTitle)
        : parsed;
  }

  Future<void> _moveCardToDoingIfPossible(String cardId) async {
    try {
      final cardRow = await _client
          .from('cards')
          .select('list_id, lists(board_id, kind)')
          .eq('id', cardId)
          .maybeSingle();
      if (cardRow == null) return;
      final listMap = cardRow['lists'] as Map<String, dynamic>?;
      if (listMap == null) return;
      final currentKind = listMap['kind'] as String?;
      if (currentKind == 'doing' || currentKind == 'done') return;

      final boardId = listMap['board_id'] as String?;
      if (boardId == null) return;

      final doingList = await _client
          .from('lists')
          .select('id')
          .eq('board_id', boardId)
          .eq('kind', 'doing')
          .limit(1)
          .maybeSingle();
      if (doingList == null) return;

      await _client
          .from('cards')
          .update({
            'list_id': doingList['id'] as String,
            'updated_at': DateTime.now().toUtc().toIso8601String(),
          })
          .eq('id', cardId);
    } catch (_) {
      // Leitor ou coluna Fazendo ausente: ignora sem interromper o Pomodoro
    }
  }

  @override
  Future<PomodoroSession> pauseSession(PomodoroSession session) async {
    if (!session.isActive) return session;
    final pausedAt = DateTime.now().toUtc();
    await _client
        .from('pomodoro_sessions')
        .update({
          'status': 'paused',
          'paused_at': pausedAt.toIso8601String(),
        })
        .eq('id', session.id)
        .eq('user_id', _uid);

    return session.copyWith(
      status: PomodoroStatus.paused,
      pausedAt: pausedAt,
    );
  }

  @override
  Future<PomodoroSession> resumeSession(PomodoroSession session) async {
    if (!session.isPaused) return session;
    final nowUtc = DateTime.now().toUtc();
    final addedPause = session.pausedAt == null
        ? 0
        : nowUtc.difference(session.pausedAt!.toUtc()).inSeconds;
    final totalPause = (session.pauseTotalSeconds + addedPause) < 0
        ? 0
        : (session.pauseTotalSeconds + addedPause);

    await _client
        .from('pomodoro_sessions')
        .update({
          'status': 'active',
          'paused_at': null,
          'pause_total_s': totalPause,
        })
        .eq('id', session.id)
        .eq('user_id', _uid);

    return session.copyWith(
      status: PomodoroStatus.active,
      clearPausedAt: true,
      pauseTotalSeconds: totalPause,
    );
  }

  @override
  Future<void> cancelSession(String sessionId) async {
    await _client
        .from('pomodoro_sessions')
        .update({
          'status': 'cancelled',
          'paused_at': null,
          'ended_at': DateTime.now().toUtc().toIso8601String(),
        })
        .eq('id', sessionId)
        .eq('user_id', _uid);
  }

  @override
  Future<int> completeSession(PomodoroSession session) async {
    try {
      final res = await _client.rpc(
        'complete_pomodoro_session',
        params: {'p_session_id': session.id},
      );
      return (res as num?)?.toInt() ?? 0;
    } catch (_) {
      await _client
          .from('pomodoro_sessions')
          .update({
            'status': 'completed',
            'paused_at': null,
            'ended_at': DateTime.now().toUtc().toIso8601String(),
          })
          .eq('id', session.id)
          .eq('user_id', _uid);
      return 0;
    }
  }
}

class InMemoryPomodoroRepository implements PomodoroRepository {
  InMemoryPomodoroRepository(this._boardsRepo, this._todayRepo);

  final InMemoryBoardsRepository _boardsRepo;
  final InMemoryTodayRepository _todayRepo;

  PomodoroSettings _settings = const PomodoroSettings();
  PomodoroSession? _running;
  int _completedFocusToday = 0;
  int _seq = 1;

  @override
  Future<PomodoroSettings> loadSettings() async => _settings;

  @override
  Future<void> saveSettings(PomodoroSettings settings) async {
    _settings = settings;
  }

  @override
  Future<PomodoroSession?> loadRunningSession() async => _running;

  @override
  Future<int> countCompletedFocusToday() async => _completedFocusToday;

  @override
  Future<PomodoroSession> startSession({
    required PomodoroPhase phase,
    required int durationSeconds,
    String? cardId,
    String? cardTitle,
  }) async {
    final session = PomodoroSession(
      id: 'pomo-${_seq++}',
      userId: 'preview-user',
      cardId: cardId,
      cardTitle: cardTitle,
      phase: phase,
      status: PomodoroStatus.active,
      durationSeconds: durationSeconds,
      startedAt: DateTime.now().toUtc(),
    );
    _running = session;

    if (phase == PomodoroPhase.focus && cardId != null) {
      await _movePreviewCardToDoing(cardId);
    }

    return session;
  }

  Future<void> _movePreviewCardToDoing(String cardId) async {
    final boards = await _boardsRepo.listBoards();
    for (final b in boards) {
      final detail = await _boardsRepo.loadBoardDetail(b.id);
      BoardList? doingList;
      for (final l in detail.lists) {
        if (l.kind == ListKind.doing) {
          doingList = l;
          break;
        }
      }
      if (doingList == null) continue;
      for (final l in detail.lists) {
        for (final c in l.cards) {
          if (c.id == cardId &&
              l.kind != ListKind.doing &&
              l.kind != ListKind.done) {
            await _boardsRepo.updateCard(cardId: cardId, listId: doingList.id);
            return;
          }
        }
      }
    }
  }

  @override
  Future<PomodoroSession> pauseSession(PomodoroSession session) async {
    final paused = session.copyWith(
      status: PomodoroStatus.paused,
      pausedAt: DateTime.now().toUtc(),
    );
    _running = paused;
    return paused;
  }

  @override
  Future<PomodoroSession> resumeSession(PomodoroSession session) async {
    final now = DateTime.now().toUtc();
    final added = session.pausedAt == null
        ? 0
        : now.difference(session.pausedAt!.toUtc()).inSeconds;
    final resumed = session.copyWith(
      status: PomodoroStatus.active,
      clearPausedAt: true,
      pauseTotalSeconds: session.pauseTotalSeconds + (added < 0 ? 0 : added),
    );
    _running = resumed;
    return resumed;
  }

  @override
  Future<void> cancelSession(String sessionId) async {
    if (_running?.id == sessionId) {
      _running = null;
    }
  }

  @override
  Future<int> completeSession(PomodoroSession session) async {
    if (_running?.id == session.id) {
      _running = null;
    }
    if (session.phase == PomodoroPhase.focus) {
      _completedFocusToday++;
      _todayRepo.awardLocalXp(10);
      return 10;
    }
    return 0;
  }
}
