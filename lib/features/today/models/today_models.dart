import '../../boards/models/board_models.dart';

class TodayTaskItem {
  const TodayTaskItem({
    required this.card,
    required this.boardId,
    required this.boardTitle,
    required this.listKind,
    required this.isPersonalBoard,
  });

  final QuestCard card;
  final String boardId;
  final String boardTitle;
  final ListKind listKind;
  final bool isPersonalBoard;

  /// Verdadeiro quando o prazo (data) é anterior ao dia de referência (ex.: tarefa de ontem não concluída).
  bool isOverdueOn(DateTime today) {
    final due = card.dueDate;
    if (due == null) return false;
    final dueDay = DateTime(due.year, due.month, due.day);
    final refDay = DateTime(today.year, today.month, today.day);
    return dueDay.isBefore(refDay);
  }
}

class SavedDailyFocus {
  const SavedDailyFocus({
    required this.cardIds,
    required this.customized,
  });

  final List<String> cardIds;
  final bool customized;
}

class DailyFocusPlan {
  const DailyFocusPlan({
    required this.today,
    required this.topThree,
    required this.remaining,
    required this.allEligible,
    required this.customized,
  });

  final DateTime today;
  final List<TodayTaskItem> topThree;
  final List<TodayTaskItem> remaining;
  final List<TodayTaskItem> allEligible;
  final bool customized;
}

class XpEventEntry {
  const XpEventEntry({
    required this.id,
    required this.source,
    required this.amount,
    required this.createdAt,
  });

  final String id;
  final String source;
  final int amount;
  final DateTime createdAt;

  String get label => switch (source) {
    'checklist_item' => 'Passo do checklist concluído',
    'card' => 'Card derrotado',
    'raid' => 'Raid concluída (×1,5)',
    'pomodoro' => 'Pomodoro de foco',
    'daily_bonus' => 'Bônus: 3 urgências do dia',
    'undo' => 'Conclusão desfeita',
    _ => 'XP',
  };

  factory XpEventEntry.fromJson(Map<String, dynamic> json) {
    return XpEventEntry(
      id: json['id'] as String,
      source: (json['source'] as String?) ?? 'card',
      amount: (json['amount'] as num?)?.toInt() ?? 0,
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }
}

class JobCounters {
  const JobCounters({
    required this.todoCount,
    required this.doingCount,
    required this.doneCount,
  });

  final int todoCount;
  final int doingCount;
  final int doneCount;

  int get total => todoCount + doingCount + doneCount;
}

class PeriodJobStats {
  const PeriodJobStats({
    required this.week,
    required this.month,
  });

  final JobCounters week;
  final JobCounters month;
}

class UserProfileSummary {
  const UserProfileSummary({
    required this.id,
    required this.name,
    required this.xpTotal,
    required this.level,
    required this.dailyRitualEnabled,
    required this.deadlineReminderMin,
  });

  final String id;
  final String name;
  final int xpTotal;
  final int level;
  final bool dailyRitualEnabled;
  final int deadlineReminderMin;

  /// XP acumulado dentro do nível atual e meta para subir ao próximo (`100 * level`).
  ({int currentInLevel, int neededForNext}) get levelProgress {
    var lvl = 1;
    var rem = xpTotal < 0 ? 0 : xpTotal;
    while (rem >= 100 * lvl) {
      rem -= 100 * lvl;
      lvl++;
    }
    return (currentInLevel: rem, neededForNext: 100 * lvl);
  }

  UserProfileSummary copyWith({
    String? name,
    int? xpTotal,
    int? level,
    bool? dailyRitualEnabled,
    int? deadlineReminderMin,
  }) {
    return UserProfileSummary(
      id: id,
      name: name ?? this.name,
      xpTotal: xpTotal ?? this.xpTotal,
      level: level ?? this.level,
      dailyRitualEnabled: dailyRitualEnabled ?? this.dailyRitualEnabled,
      deadlineReminderMin: deadlineReminderMin ?? this.deadlineReminderMin,
    );
  }

  factory UserProfileSummary.fromJson(Map<String, dynamic> json) {
    final prefs = (json['prefs'] as Map<String, dynamic>?) ?? const {};
    return UserProfileSummary(
      id: json['id'] as String,
      name: (json['name'] as String?)?.trim().isNotEmpty == true
          ? (json['name'] as String).trim()
          : 'Aventureiro',
      xpTotal: (json['xp_total'] as num?)?.toInt() ?? 0,
      level: (json['level'] as num?)?.toInt() ?? 1,
      dailyRitualEnabled: (prefs['daily_ritual_enabled'] as bool?) ?? true,
      deadlineReminderMin:
          (prefs['deadline_reminder_min'] as num?)?.toInt() ?? 60,
    );
  }
}
