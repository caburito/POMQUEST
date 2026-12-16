import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/config/supabase_provider.dart';
import '../../boards/providers/boards_providers.dart';
import '../../today/providers/today_providers.dart';
import '../data/pomodoro_repository.dart';
import '../models/pomodoro_models.dart';
import '../platform/pomodoro_platform.dart';

final inMemoryPomodoroRepoProvider = Provider<InMemoryPomodoroRepository>((
  ref,
) {
  return InMemoryPomodoroRepository(
    ref.watch(inMemoryBoardsRepoProvider),
    ref.watch(inMemoryTodayRepoProvider),
  );
});

final pomodoroRepositoryProvider = Provider<PomodoroRepository>((ref) {
  final client = ref.watch(supabaseClientProvider);
  final session = ref.watch(currentSessionProvider);
  final isPreview = ref.watch(previewModeProvider);

  if (client != null && session != null && !isPreview) {
    return SupabasePomodoroRepository(client);
  }
  return ref.watch(inMemoryPomodoroRepoProvider);
});

/// Card aberto no momento em `CardDetailScreen` (null quando na Home/Quadros/etc.).
final openCardContextProvider =
    NotifierProvider<OpenCardContextNotifier, OpenCardContext?>(
      OpenCardContextNotifier.new,
    );

class OpenCardContextNotifier extends Notifier<OpenCardContext?> {
  @override
  OpenCardContext? build() => null;

  void setCard(OpenCardContext? ctx) {
    if (!ref.mounted) return;
    state = ctx;
  }

  void clearIfMatches(String cardId) {
    if (!ref.mounted) return;
    if (state?.cardId == cardId) {
      state = null;
    }
  }
}

class PomodoroViewState {
  const PomodoroViewState({
    required this.settings,
    required this.completedFocusToday,
    required this.now,
    this.session,
    this.lastCompleted,
  });

  final PomodoroSettings settings;
  final PomodoroSession? session;
  final int completedFocusToday;
  final DateTime now;
  final CompletedPomodoroNotice? lastCompleted;

  bool get hasRunningSession => session != null && session!.isRunning;

  int get remainingSeconds =>
      session?.remainingSecondsAt(now) ??
      settings.durationSecondsFor(PomodoroPhase.focus);

  double get progress => session?.progressAt(now) ?? 0.0;

  /// Número do ciclo atual (1..cyclesBeforeLongBreak).
  int get currentCycleNumber =>
      (completedFocusToday % settings.cyclesBeforeLongBreak) + 1;

  PomodoroViewState copyWith({
    PomodoroSettings? settings,
    PomodoroSession? session,
    bool clearSession = false,
    int? completedFocusToday,
    DateTime? now,
    CompletedPomodoroNotice? lastCompleted,
    bool clearLastCompleted = false,
  }) {
    return PomodoroViewState(
      settings: settings ?? this.settings,
      session: clearSession ? null : (session ?? this.session),
      completedFocusToday: completedFocusToday ?? this.completedFocusToday,
      now: now ?? this.now,
      lastCompleted: clearLastCompleted
          ? null
          : (lastCompleted ?? this.lastCompleted),
    );
  }
}

final pomodoroControllerProvider =
    AsyncNotifierProvider<PomodoroController, PomodoroViewState>(
      PomodoroController.new,
    );

class PomodoroController extends AsyncNotifier<PomodoroViewState> {
  Timer? _ticker;
  bool _completingAutomatically = false;

  @override
  Future<PomodoroViewState> build() async {
    _cancelTicker();
    ref.onDispose(() {
      _cancelTicker();
      PomodoroPlatform.updateTabOrOngoingIndicator(
        session: null,
        remainingSeconds: 0,
      );
    });

    final repo = ref.watch(pomodoroRepositoryProvider);
    final client = ref.watch(supabaseClientProvider);
    final authSession = ref.watch(currentSessionProvider);
    final isPreview = ref.watch(previewModeProvider);

    if (client != null && authSession != null && !isPreview) {
      final uid = authSession.user.id;
      final channel = client.channel('pomodoro-sync-$uid')
        ..onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'pomodoro_sessions',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'user_id',
            value: uid,
          ),
          callback: (_) => _reloadRemoteSession(),
        )
        ..subscribe();

      ref.onDispose(() {
        client.removeChannel(channel);
      });
    }

    await PomodoroPlatform.ensureInitialized();

    final settings = await repo.loadSettings();
    final running = await repo.loadRunningSession();
    final focusCount = await repo.countCompletedFocusToday();
    final view = PomodoroViewState(
      settings: settings,
      session: running,
      completedFocusToday: focusCount,
      now: DateTime.now().toUtc(),
    );

    _syncTickerAndIndicators(view);
    return view;
  }

  Future<void> _reloadRemoteSession() async {
    final current = state.asData?.value;
    if (current == null) return;
    final repo = ref.read(pomodoroRepositoryProvider);
    final running = await repo.loadRunningSession();
    final focusCount = await repo.countCompletedFocusToday();
    final next = current.copyWith(
      session: running,
      clearSession: running == null,
      completedFocusToday: focusCount,
      now: DateTime.now().toUtc(),
    );
    state = AsyncData(next);
    _syncTickerAndIndicators(next);
  }

  void _syncTickerAndIndicators(PomodoroViewState view) {
    final session = view.session;
    PomodoroPlatform.updateTabOrOngoingIndicator(
      session: session,
      remainingSeconds: view.remainingSeconds,
    );

    if (session != null && session.isActive) {
      _ticker ??= Timer.periodic(const Duration(seconds: 1), (_) => _onTick());
    } else {
      _cancelTicker();
    }
  }

  void _cancelTicker() {
    _ticker?.cancel();
    _ticker = null;
  }

  Future<void> _onTick() async {
    final current = state.asData?.value;
    final session = current?.session;
    if (current == null || session == null || !session.isActive) {
      _cancelTicker();
      return;
    }

    final now = DateTime.now().toUtc();
    final remaining = session.remainingSecondsAt(now);
    final updated = current.copyWith(now: now);
    state = AsyncData(updated);
    PomodoroPlatform.updateTabOrOngoingIndicator(
      session: session,
      remainingSeconds: remaining,
    );

    if (remaining <= 0 && !_completingAutomatically) {
      _completingAutomatically = true;
      try {
        await completeCurrentSession();
      } finally {
        _completingAutomatically = false;
      }
    }
  }

  Future<void> start({
    PomodoroPhase phase = PomodoroPhase.focus,
    int? customDurationSeconds,
    String? cardId,
    String? cardTitle,
    String? boardIdToInvalidate,
  }) async {
    await PomodoroPlatform.requestPermissions();
    final repo = ref.read(pomodoroRepositoryProvider);
    final current = state.asData?.value;
    final settings = current?.settings ?? await repo.loadSettings();
    final duration =
        customDurationSeconds ?? settings.durationSecondsFor(phase);

    final session = await repo.startSession(
      phase: phase,
      durationSeconds: duration,
      cardId: cardId,
      cardTitle: cardTitle,
    );

    if (boardIdToInvalidate != null) {
      ref.invalidate(boardDetailProvider(boardIdToInvalidate));
    }
    ref.invalidate(dailyFocusPlanProvider);

    final next = PomodoroViewState(
      settings: settings,
      session: session,
      completedFocusToday: current?.completedFocusToday ?? 0,
      now: DateTime.now().toUtc(),
    );
    state = AsyncData(next);
    _syncTickerAndIndicators(next);
  }

  Future<void> togglePauseResume() async {
    final current = state.asData?.value;
    final session = current?.session;
    if (current == null || session == null) return;
    final repo = ref.read(pomodoroRepositoryProvider);

    final updatedSession = session.isActive
        ? await repo.pauseSession(session)
        : await repo.resumeSession(session);

    final next = current.copyWith(
      session: updatedSession,
      now: DateTime.now().toUtc(),
    );
    state = AsyncData(next);
    _syncTickerAndIndicators(next);
  }

  Future<void> cancel() async {
    final current = state.asData?.value;
    final session = current?.session;
    if (current == null || session == null) return;

    await ref.read(pomodoroRepositoryProvider).cancelSession(session.id);
    final next = current.copyWith(
      clearSession: true,
      now: DateTime.now().toUtc(),
    );
    state = AsyncData(next);
    _syncTickerAndIndicators(next);
  }

  Future<void> completeCurrentSession() async {
    final current = state.asData?.value;
    final session = current?.session;
    if (current == null || session == null) return;

    _cancelTicker();
    final earnedXp = await ref
        .read(pomodoroRepositoryProvider)
        .completeSession(session);

    final nextFocusCount = session.phase == PomodoroPhase.focus
        ? current.completedFocusToday + 1
        : current.completedFocusToday;

    final suggestedNext = session.phase == PomodoroPhase.focus
        ? (nextFocusCount % current.settings.cyclesBeforeLongBreak == 0
              ? PomodoroPhase.longBreak
              : PomodoroPhase.shortBreak)
        : PomodoroPhase.focus;

    final notice = CompletedPomodoroNotice(
      finishedPhase: session.phase,
      suggestedNextPhase: suggestedNext,
      earnedXp: earnedXp,
      cardId: session.cardId,
      cardTitle: session.cardTitle,
    );

    final next = current.copyWith(
      clearSession: true,
      completedFocusToday: nextFocusCount,
      now: DateTime.now().toUtc(),
      lastCompleted: notice,
    );
    state = AsyncData(next);
    _syncTickerAndIndicators(next);

    if (session.phase == PomodoroPhase.focus && session.cardId != null) {
      await ref
          .read(boardsRepositoryProvider)
          .recordPomodoroDamage(session.cardId!);
      final openCard = ref.read(openCardContextProvider);
      if (openCard != null && openCard.cardId == session.cardId) {
        ref.invalidate(boardDetailProvider(openCard.boardId));
      }
      ref.invalidate(dailyFocusPlanProvider);
    }

    if (earnedXp > 0) {
      ref.invalidate(userProfileProvider);
    }

    await PomodoroPlatform.notifyPhaseFinished(
      phase: session.phase,
      earnedXp: earnedXp,
      cardTitle: session.cardTitle,
    );
  }

  void dismissCompletedNotice() {
    final current = state.asData?.value;
    if (current == null) return;
    state = AsyncData(current.copyWith(clearLastCompleted: true));
  }

  Future<void> updateSettings(PomodoroSettings newSettings) async {
    await ref.read(pomodoroRepositoryProvider).saveSettings(newSettings);
    final current = state.asData?.value;
    if (current != null) {
      state = AsyncData(current.copyWith(settings: newSettings));
    }
  }
}
