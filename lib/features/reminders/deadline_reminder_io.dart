import 'dart:io';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import 'deadline_reminder_models.dart';

final _plugin = FlutterLocalNotificationsPlugin();
bool _initialized = false;
final Set<int> _scheduledIds = {};

Future<void> _ensureInitialized() async {
  if (!Platform.isAndroid || _initialized) return;
  try {
    tz_data.initializeTimeZones();
    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    await _plugin.initialize(
      settings: const InitializationSettings(android: androidInit),
    );
    _initialized = true;
  } catch (_) {}
}

Future<void> applyScheduledReminders(
  List<ScheduledDeadlineReminder> reminders,
) async {
  if (!Platform.isAndroid) return;
  await _ensureInitialized();
  if (!_initialized) return;

  try {
    final nextIds = {for (final r in reminders) r.notificationId};
    for (final oldId in _scheduledIds.difference(nextIds)) {
      await _plugin.cancel(id: oldId);
    }

    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        'pomquest_deadlines',
        'Lembretes de entrega',
        channelDescription: 'Avisa antes do horário de entrega das suas tarefas',
        importance: Importance.high,
        priority: Priority.high,
      ),
    );

    for (final r in reminders) {
      final hh = r.dueDateTime.hour.toString().padLeft(2, '0');
      final mm = r.dueDateTime.minute.toString().padLeft(2, '0');
      final scheduled = tz.TZDateTime.from(r.fireAt.toUtc(), tz.UTC);

      await _plugin.zonedSchedule(
        id: r.notificationId,
        scheduledDate: scheduled,
        notificationDetails: details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        title: 'Entrega em breve: ${r.title}',
        body: 'Prazo às $hh:$mm · ${r.boardTitle}',
      );
    }

    _scheduledIds
      ..clear()
      ..addAll(nextIds);
  } catch (_) {}
}
