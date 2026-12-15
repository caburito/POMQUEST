import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../models/pomodoro_models.dart';

final _plugin = FlutterLocalNotificationsPlugin();
bool _initialized = false;

const _ongoingNotificationId = 9001;
const _finishedNotificationId = 9002;

bool get _isAndroid => Platform.isAndroid;

Future<void> ensureInitialized() async {
  if (!_isAndroid || _initialized) return;
  try {
    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    await _plugin.initialize(
      settings: const InitializationSettings(android: androidInit),
    );
    _initialized = true;
  } catch (_) {}
}

Future<void> requestPermissions() async {
  if (!_isAndroid) return;
  await ensureInitialized();
  try {
    await _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.requestNotificationsPermission();
  } catch (_) {}
}

void updateTabOrOngoingIndicator({
  required PomodoroSession? session,
  required int remainingSeconds,
}) {
  if (!_isAndroid || !_initialized) return;
  try {
    if (session == null || !session.isRunning) {
      _plugin.cancel(id: _ongoingNotificationId);
      return;
    }
    final clock = PomodoroSession.formatClock(remainingSeconds);
    final statusPrefix = session.isPaused ? 'Pausado' : session.phase.label;
    final subtitle = (session.cardTitle != null && session.cardTitle!.isNotEmpty)
        ? session.cardTitle!
        : 'Um passo de cada vez';

    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        'pomquest_ongoing',
        'Pomodoro em andamento',
        channelDescription: 'Mostra a contagem regressiva atual do Pomodoro',
        importance: Importance.low,
        priority: Priority.low,
        ongoing: true,
        onlyAlertOnce: true,
        playSound: false,
        enableVibration: false,
        showWhen: false,
      ),
    );

    _plugin.show(
      id: _ongoingNotificationId,
      title: '$statusPrefix · $clock',
      body: subtitle,
      notificationDetails: details,
    );
  } catch (_) {}
}

Future<void> notifyPhaseFinished({
  required PomodoroPhase phase,
  required int earnedXp,
  String? cardTitle,
}) async {
  try {
    await HapticFeedback.mediumImpact();
  } catch (_) {}
  if (!_isAndroid) return;
  await ensureInitialized();
  try {
    await _plugin.cancel(id: _ongoingNotificationId);
    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        'pomquest_alerts',
        'Fim de Pomodoro',
        channelDescription: 'Alerta sonoro e vibração ao concluir foco ou pausa',
        importance: Importance.high,
        priority: Priority.high,
      ),
    );
    final title = phase == PomodoroPhase.focus
        ? 'Pomodoro concluído! +$earnedXp XP'
        : '${phase.label} finalizada!';
    final body = cardTitle != null && cardTitle.isNotEmpty
        ? 'Tarefa: $cardTitle'
        : 'Pronto para o próximo ciclo.';

    await _plugin.show(
      id: _finishedNotificationId,
      title: title,
      body: body,
      notificationDetails: details,
    );
  } catch (_) {}
}
