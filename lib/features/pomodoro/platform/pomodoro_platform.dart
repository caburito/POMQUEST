import '../models/pomodoro_models.dart';
import 'pomodoro_platform_stub.dart'
    if (dart.library.js_interop) 'pomodoro_platform_web.dart'
    if (dart.library.io) 'pomodoro_platform_io.dart' as impl;

abstract final class PomodoroPlatform {
  static Future<void> ensureInitialized() => impl.ensureInitialized();

  static Future<void> requestPermissions() => impl.requestPermissions();

  static void updateTabOrOngoingIndicator({
    required PomodoroSession? session,
    required int remainingSeconds,
  }) => impl.updateTabOrOngoingIndicator(
    session: session,
    remainingSeconds: remainingSeconds,
  );

  static Future<void> notifyPhaseFinished({
    required PomodoroPhase phase,
    required int earnedXp,
    String? cardTitle,
  }) => impl.notifyPhaseFinished(
    phase: phase,
    earnedXp: earnedXp,
    cardTitle: cardTitle,
  );
}
