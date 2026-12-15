import '../models/pomodoro_models.dart';

Future<void> ensureInitialized() async {}

Future<void> requestPermissions() async {}

void updateTabOrOngoingIndicator({
  required PomodoroSession? session,
  required int remainingSeconds,
}) {}

Future<void> notifyPhaseFinished({
  required PomodoroPhase phase,
  required int earnedXp,
  String? cardTitle,
}) async {}
