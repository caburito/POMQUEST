import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';

enum PomodoroPhase {
  focus('focus', 'Foco', AppColors.urgencyHigh, Icons.local_fire_department_rounded),
  shortBreak('short_break', 'Pausa curta', AppColors.urgencyLow, Icons.coffee_outlined),
  longBreak('long_break', 'Pausa longa', AppColors.raid, Icons.self_improvement_rounded);

  const PomodoroPhase(this.dbValue, this.label, this.color, this.icon);

  final String dbValue;
  final String label;
  final Color color;
  final IconData icon;

  static PomodoroPhase fromDb(String? value) {
    return PomodoroPhase.values.firstWhere(
      (p) => p.dbValue == value,
      orElse: () => PomodoroPhase.focus,
    );
  }
}

enum PomodoroStatus {
  active('active'),
  paused('paused'),
  completed('completed'),
  cancelled('cancelled');

  const PomodoroStatus(this.dbValue);

  final String dbValue;

  static PomodoroStatus fromDb(String? value) {
    return PomodoroStatus.values.firstWhere(
      (s) => s.dbValue == value,
      orElse: () => PomodoroStatus.active,
    );
  }
}

class PomodoroSettings {
  const PomodoroSettings({
    this.focusMin = 25,
    this.shortBreakMin = 5,
    this.longBreakMin = 15,
    this.cyclesBeforeLongBreak = 4,
  });

  final int focusMin;
  final int shortBreakMin;
  final int longBreakMin;
  final int cyclesBeforeLongBreak;

  static const shortFocus = PomodoroSettings(
    focusMin: 10,
    shortBreakMin: 2,
    longBreakMin: 5,
    cyclesBeforeLongBreak: 4,
  );

  static const classic = PomodoroSettings();

  static const deepWork = PomodoroSettings(
    focusMin: 50,
    shortBreakMin: 10,
    longBreakMin: 20,
    cyclesBeforeLongBreak: 3,
  );

  int durationSecondsFor(PomodoroPhase phase) => switch (phase) {
    PomodoroPhase.focus => focusMin * 60,
    PomodoroPhase.shortBreak => shortBreakMin * 60,
    PomodoroPhase.longBreak => longBreakMin * 60,
  };

  String get summaryLabel =>
      '$focusMin min foco · $shortBreakMin min pausa · $longBreakMin min pausa longa';

  PomodoroSettings copyWith({
    int? focusMin,
    int? shortBreakMin,
    int? longBreakMin,
    int? cyclesBeforeLongBreak,
  }) {
    return PomodoroSettings(
      focusMin: focusMin ?? this.focusMin,
      shortBreakMin: shortBreakMin ?? this.shortBreakMin,
      longBreakMin: longBreakMin ?? this.longBreakMin,
      cyclesBeforeLongBreak:
          cyclesBeforeLongBreak ?? this.cyclesBeforeLongBreak,
    );
  }

  Map<String, dynamic> toJson() => {
    'focus_min': focusMin,
    'short_break_min': shortBreakMin,
    'long_break_min': longBreakMin,
    'cycles_before_long_break': cyclesBeforeLongBreak,
  };

  factory PomodoroSettings.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const PomodoroSettings();
    return PomodoroSettings(
      focusMin: ((json['focus_min'] as num?)?.toInt() ?? 25).clamp(1, 180),
      shortBreakMin: ((json['short_break_min'] as num?)?.toInt() ?? 5).clamp(
        1,
        60,
      ),
      longBreakMin: ((json['long_break_min'] as num?)?.toInt() ?? 15).clamp(
        1,
        90,
      ),
      cyclesBeforeLongBreak:
          ((json['cycles_before_long_break'] as num?)?.toInt() ?? 4).clamp(
            1,
            10,
          ),
    );
  }
}

class PomodoroSession {
  const PomodoroSession({
    required this.id,
    required this.userId,
    required this.phase,
    required this.status,
    required this.durationSeconds,
    required this.startedAt,
    this.cardId,
    this.cardTitle,
    this.pausedAt,
    this.pauseTotalSeconds = 0,
  });

  final String id;
  final String userId;
  final String? cardId;
  final String? cardTitle;
  final PomodoroPhase phase;
  final PomodoroStatus status;
  final int durationSeconds;
  final DateTime startedAt;
  final DateTime? pausedAt;
  final int pauseTotalSeconds;

  bool get isActive => status == PomodoroStatus.active;
  bool get isPaused => status == PomodoroStatus.paused;
  bool get isRunning => isActive || isPaused;

  int elapsedSecondsAt(DateTime now) {
    final anchor = (isPaused && pausedAt != null)
        ? pausedAt!.toUtc()
        : now.toUtc();
    final raw = anchor.difference(startedAt.toUtc()).inSeconds - pauseTotalSeconds;
    return raw.clamp(0, durationSeconds);
  }

  int remainingSecondsAt(DateTime now) {
    return (durationSeconds - elapsedSecondsAt(now)).clamp(0, durationSeconds);
  }

  double progressAt(DateTime now) {
    if (durationSeconds <= 0) return 1;
    return (elapsedSecondsAt(now) / durationSeconds).clamp(0.0, 1.0);
  }

  static String formatClock(int totalSeconds) {
    final safe = totalSeconds < 0 ? 0 : totalSeconds;
    final min = (safe ~/ 60).toString().padLeft(2, '0');
    final sec = (safe % 60).toString().padLeft(2, '0');
    return '$min:$sec';
  }

  PomodoroSession copyWith({
    PomodoroStatus? status,
    DateTime? pausedAt,
    bool clearPausedAt = false,
    int? pauseTotalSeconds,
    String? cardTitle,
  }) {
    return PomodoroSession(
      id: id,
      userId: userId,
      cardId: cardId,
      cardTitle: cardTitle ?? this.cardTitle,
      phase: phase,
      status: status ?? this.status,
      durationSeconds: durationSeconds,
      startedAt: startedAt,
      pausedAt: clearPausedAt ? null : (pausedAt ?? this.pausedAt),
      pauseTotalSeconds: pauseTotalSeconds ?? this.pauseTotalSeconds,
    );
  }

  factory PomodoroSession.fromJson(Map<String, dynamic> json) {
    final cardMap = json['cards'] as Map<String, dynamic>?;
    return PomodoroSession(
      id: json['id'] as String,
      userId: json['user_id'] as String,
      cardId: json['card_id'] as String?,
      cardTitle: cardMap?['title'] as String?,
      phase: PomodoroPhase.fromDb(json['phase'] as String?),
      status: PomodoroStatus.fromDb(json['status'] as String?),
      durationSeconds: ((json['duration_s'] as num?)?.toInt() ?? 1500),
      startedAt: DateTime.parse(json['started_at'] as String).toUtc(),
      pausedAt: (json['paused_at'] as String?) != null
          ? DateTime.parse(json['paused_at'] as String).toUtc()
          : null,
      pauseTotalSeconds: ((json['pause_total_s'] as num?)?.toInt() ?? 0),
    );
  }
}

/// Representa o card que está aberto atualmente na tela para o FAB do Pomodoro identificar.
class OpenCardContext {
  const OpenCardContext({
    required this.boardId,
    required this.cardId,
    required this.cardTitle,
  });

  final String boardId;
  final String cardId;
  final String cardTitle;
}

class CompletedPomodoroNotice {
  const CompletedPomodoroNotice({
    required this.finishedPhase,
    required this.suggestedNextPhase,
    required this.earnedXp,
    this.cardId,
    this.cardTitle,
  });

  final PomodoroPhase finishedPhase;
  final PomodoroPhase suggestedNextPhase;
  final int earnedXp;
  final String? cardId;
  final String? cardTitle;
}
