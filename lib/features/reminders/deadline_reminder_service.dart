import '../today/models/today_models.dart';
import 'deadline_reminder_models.dart';
import 'deadline_reminder_stub.dart'
    if (dart.library.io) 'deadline_reminder_io.dart' as impl;

abstract final class DeadlineReminderService {
  static Future<void> syncReminders({
    required List<TodayTaskItem> items,
    required int minutesBefore,
  }) async {
    final planned = computeDeadlineReminders(
      items,
      minutesBefore: minutesBefore,
      now: DateTime.now(),
    );
    await impl.applyScheduledReminders(planned);
  }
}
