import 'dart:js_interop';

import 'package:web/web.dart' as web;

import '../models/pomodoro_models.dart';

Future<void> ensureInitialized() async {}

Future<void> requestPermissions() async {
  try {
    if (web.Notification.permission == 'default') {
      await web.Notification.requestPermission().toDart;
    }
  } catch (_) {
    // Navegador sem suporte ou bloqueado
  }
}

void updateTabOrOngoingIndicator({
  required PomodoroSession? session,
  required int remainingSeconds,
}) {
  try {
    if (session == null || !session.isRunning) {
      web.document.title = 'POMQUEST';
      return;
    }
    final clock = PomodoroSession.formatClock(remainingSeconds);
    final icon = session.isPaused ? '⏸' : '▶';
    web.document.title = '$icon $clock · ${session.phase.label} — POMQUEST';
  } catch (_) {}
}

Future<void> notifyPhaseFinished({
  required PomodoroPhase phase,
  required int earnedXp,
  String? cardTitle,
}) async {
  _playSoftChime();
  try {
    if (web.Notification.permission == 'granted') {
      final title = phase == PomodoroPhase.focus
          ? 'Pomodoro concluído! +$earnedXp XP'
          : '${phase.label} finalizada!';
      final body = cardTitle != null && cardTitle.isNotEmpty
          ? 'Tarefa: $cardTitle'
          : 'Hora do próximo passo — sem pressa.';
      web.Notification(title, web.NotificationOptions(body: body));
    }
  } catch (_) {}
}

void _playSoftChime() {
  try {
    final ctx = web.AudioContext();
    final now = ctx.currentTime;
    final notes = [523.25, 659.25, 783.99]; // C5 - E5 - G5
    for (var i = 0; i < notes.length; i++) {
      final osc = ctx.createOscillator();
      final gain = ctx.createGain();
      osc.type = 'sine';
      osc.frequency.value = notes[i];
      final start = now + (i * 0.14);
      gain.gain.setValueAtTime(0.001, start);
      gain.gain.exponentialRampToValueAtTime(0.14, start + 0.03);
      gain.gain.exponentialRampToValueAtTime(0.001, start + 0.36);
      osc.connect(gain);
      gain.connect(ctx.destination);
      osc.start(start);
      osc.stop(start + 0.38);
    }
  } catch (_) {}
}
