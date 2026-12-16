import '../today/models/today_models.dart';

class ScheduledDeadlineReminder {
  const ScheduledDeadlineReminder({
    required this.notificationId,
    required this.cardId,
    required this.title,
    required this.boardTitle,
    required this.dueDateTime,
    required this.fireAt,
  });

  final int notificationId;
  final String cardId;
  final String title;
  final String boardTitle;
  final DateTime dueDateTime;
  final DateTime fireAt;
}

/// Calcula quais cards devem ter lembrete agendado nos próximos 7 dias.
/// Se [minutesBefore] <= 0, os lembretes estão desativados (retorna vazio).
List<ScheduledDeadlineReminder> computeDeadlineReminders(
  List<TodayTaskItem> items, {
  required int minutesBefore,
  required DateTime now,
}) {
  if (minutesBefore <= 0) return const [];

  final horizon = now.add(const Duration(days: 7));
  final result = <ScheduledDeadlineReminder>[];

  for (final item in items) {
    final card = item.card;
    if (card.isCompleted) continue;
    final due = card.dueDate;
    if (due == null) continue;

    final hour = card.dueTime?.hour ?? 9;
    final minute = card.dueTime?.minute ?? 0;
    final dueDt = DateTime(due.year, due.month, due.day, hour, minute);
    final fireAt = dueDt.subtract(Duration(minutes: minutesBefore));

    if (!fireAt.isAfter(now)) continue;
    if (fireAt.isAfter(horizon)) continue;

    // ID determinístico na faixa 20000..999999 para não colidir com notificações do Pomodoro (9001/9002)
    final id = 20000 + (card.id.hashCode.abs() % 900000);
    result.add(
      ScheduledDeadlineReminder(
        notificationId: id,
        cardId: card.id,
        title: card.title,
        boardTitle: item.boardTitle,
        dueDateTime: dueDt,
        fireAt: fireAt,
      ),
    );
  }

  result.sort((a, b) => a.fireAt.compareTo(b.fireAt));
  return result;
}
