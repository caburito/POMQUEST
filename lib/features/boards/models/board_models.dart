import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';

enum CardUrgency {
  high('high', 'Alta', AppColors.urgencyHigh, Icons.bolt_rounded),
  medium('medium', 'Média', AppColors.urgencyMedium, Icons.shield_outlined),
  low('low', 'Baixa', AppColors.urgencyLow, Icons.eco_outlined);

  const CardUrgency(this.dbValue, this.label, this.color, this.icon);

  final String dbValue;
  final String label;
  final Color color;
  final IconData icon;

  static CardUrgency fromDb(String? value) {
    return CardUrgency.values.firstWhere(
      (e) => e.dbValue == value,
      orElse: () => CardUrgency.medium,
    );
  }
}

enum ListKind {
  todo('todo'),
  doing('doing'),
  done('done'),
  custom('custom');

  const ListKind(this.dbValue);

  final String dbValue;

  static ListKind fromDb(String? value) {
    return ListKind.values.firstWhere(
      (e) => e.dbValue == value,
      orElse: () => ListKind.custom,
    );
  }
}

class Board {
  const Board({
    required this.id,
    required this.title,
    required this.ownerId,
    required this.isPersonal,
    this.myRole = 'owner',
  });

  final String id;
  final String title;
  final String ownerId;
  final bool isPersonal;
  final String myRole;

  bool get canEdit => myRole == 'owner' || myRole == 'editor';
  bool get isOwner => myRole == 'owner';

  factory Board.fromJson(Map<String, dynamic> json, {String myRole = 'owner'}) {
    return Board(
      id: json['id'] as String,
      title: (json['title'] as String?) ?? 'Sem título',
      ownerId: (json['owner_id'] as String?) ?? '',
      isPersonal: (json['is_personal'] as bool?) ?? true,
      myRole: myRole,
    );
  }
}

class BoardList {
  const BoardList({
    required this.id,
    required this.boardId,
    required this.title,
    required this.kind,
    required this.position,
    this.cards = const [],
  });

  final String id;
  final String boardId;
  final String title;
  final ListKind kind;
  final double position;
  final List<QuestCard> cards;

  BoardList copyWith({
    String? title,
    double? position,
    List<QuestCard>? cards,
  }) {
    return BoardList(
      id: id,
      boardId: boardId,
      title: title ?? this.title,
      kind: kind,
      position: position ?? this.position,
      cards: cards ?? this.cards,
    );
  }

  factory BoardList.fromJson(
    Map<String, dynamic> json, {
    List<QuestCard> cards = const [],
  }) {
    return BoardList(
      id: json['id'] as String,
      boardId: json['board_id'] as String,
      title: (json['title'] as String?) ?? 'Lista',
      kind: ListKind.fromDb(json['kind'] as String?),
      position: ((json['position'] as num?) ?? 0).toDouble(),
      cards: cards,
    );
  }
}

class ChecklistItem {
  const ChecklistItem({
    required this.id,
    required this.cardId,
    required this.text,
    required this.done,
    required this.position,
  });

  final String id;
  final String cardId;
  final String text;
  final bool done;
  final double position;

  ChecklistItem copyWith({String? text, bool? done, double? position}) {
    return ChecklistItem(
      id: id,
      cardId: cardId,
      text: text ?? this.text,
      done: done ?? this.done,
      position: position ?? this.position,
    );
  }

  factory ChecklistItem.fromJson(Map<String, dynamic> json) {
    return ChecklistItem(
      id: json['id'] as String,
      cardId: json['card_id'] as String,
      text: (json['text'] as String?) ?? '',
      done: (json['done'] as bool?) ?? false,
      position: ((json['position'] as num?) ?? 0).toDouble(),
    );
  }
}

class CardAttachment {
  const CardAttachment({
    required this.id,
    required this.cardId,
    required this.boardId,
    required this.fileName,
    required this.mimeType,
    required this.sizeBytes,
    required this.storagePath,
    required this.isImage,
    this.signedUrl,
    this.localBytes,
  });

  final String id;
  final String cardId;
  final String boardId;
  final String fileName;
  final String mimeType;
  final int sizeBytes;
  final String storagePath;
  final bool isImage;
  final String? signedUrl;
  final Uint8List? localBytes;

  String get formattedSize {
    if (sizeBytes < 1024) return '$sizeBytes B';
    if (sizeBytes < 1024 * 1024) {
      return '${(sizeBytes / 1024).toStringAsFixed(1)} KB';
    }
    return '${(sizeBytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  CardAttachment copyWith({String? signedUrl, Uint8List? localBytes}) {
    return CardAttachment(
      id: id,
      cardId: cardId,
      boardId: boardId,
      fileName: fileName,
      mimeType: mimeType,
      sizeBytes: sizeBytes,
      storagePath: storagePath,
      isImage: isImage,
      signedUrl: signedUrl ?? this.signedUrl,
      localBytes: localBytes ?? this.localBytes,
    );
  }

  factory CardAttachment.fromJson(
    Map<String, dynamic> json, {
    String? signedUrl,
  }) {
    return CardAttachment(
      id: json['id'] as String,
      cardId: json['card_id'] as String,
      boardId: json['board_id'] as String,
      fileName: (json['file_name'] as String?) ?? 'arquivo',
      mimeType: (json['mime_type'] as String?) ?? 'application/octet-stream',
      sizeBytes: ((json['size_bytes'] as num?) ?? 0).toInt(),
      storagePath: (json['storage_path'] as String?) ?? '',
      isImage: (json['is_image'] as bool?) ?? false,
      signedUrl: signedUrl,
    );
  }
}

class QuestCard {
  const QuestCard({
    required this.id,
    required this.listId,
    required this.title,
    this.description = '',
    this.urgency = CardUrgency.medium,
    this.dueDate,
    this.dueTime,
    this.completedAt,
    this.position = 0,
    this.assigneeIds = const [],
    this.checklist = const [],
    this.pomodorosCompleted = 0,
    this.coverAttachmentId,
    this.attachments = const [],
  });

  final String id;
  final String listId;
  final String title;
  final String description;
  final CardUrgency urgency;
  final DateTime? dueDate;
  final TimeOfDay? dueTime;
  final DateTime? completedAt;
  final double position;
  final List<String> assigneeIds;
  final List<ChecklistItem> checklist;
  final int pomodorosCompleted;
  final String? coverAttachmentId;
  final List<CardAttachment> attachments;

  bool get isRaid => assigneeIds.length >= 2;
  bool get isCompleted => completedAt != null;

  Color get cardColor => isRaid ? AppColors.raid : urgency.color;
  IconData get badgeIcon => isRaid ? Icons.flag_outlined : urgency.icon;
  String get badgeLabel => isRaid ? 'Raid' : urgency.label;

  /// Capa ativa do card (somente se existir um anexo de imagem correspondente).
  CardAttachment? get coverAttachment {
    if (coverAttachmentId == null) return null;
    for (final att in attachments) {
      if (att.id == coverAttachmentId && att.isImage) return att;
    }
    return null;
  }

  /// Primeiro item não concluído do checklist (próximo passo em destaque).
  ChecklistItem? get nextStep {
    for (final item in checklist) {
      if (!item.done) return item;
    }
    return null;
  }

  int get completedChecklistCount => checklist.where((i) => i.done).length;

  /// HP híbrido (Opção 1): Checklist + Pomodoros concluídos.
  /// - Concluída = 0% HP.
  /// - Com checklist: cada passo concluído reduz proporcionalmente, e cada Pomodoro
  ///   causa dano adicional (+8%, até +25%) sem zerar enquanto houver passos pendentes.
  /// - Sem checklist: cada Pomodoro reduz o HP conforme a urgência (Baixa 50%,
  ///   Média 34%, Alta 25%), limitado a 95% de dano até concluir a tarefa.
  double get hpRatio {
    if (isCompleted) return 0.0;
    if (checklist.isNotEmpty) {
      final done = completedChecklistCount;
      if (done >= checklist.length) return 0.0;
      final checklistDamage = done / checklist.length;
      final pomoBonus = (pomodorosCompleted * 0.08).clamp(0.0, 0.25);
      final totalDamage = (checklistDamage + pomoBonus).clamp(0.0, 0.95);
      return (1.0 - totalDamage).clamp(0.05, 1.0);
    }
    final perPomo = switch (urgency) {
      CardUrgency.low => 0.50,
      CardUrgency.medium => 0.34,
      CardUrgency.high => 0.25,
    };
    final totalDamage = (pomodorosCompleted * perPomo).clamp(0.0, 0.95);
    return (1.0 - totalDamage).clamp(0.05, 1.0);
  }

  int get hpPercent => (hpRatio * 100).round();

  String get hpSummaryLabel {
    if (isCompleted) return 'Concluída';
    final parts = <String>[];
    if (checklist.isNotEmpty) {
      parts.add('$completedChecklistCount/${checklist.length} passos');
    }
    if (pomodorosCompleted > 0) {
      parts.add(
        '$pomodorosCompleted ${pomodorosCompleted == 1 ? 'foco' : 'focos'}',
      );
    }
    if (parts.isEmpty) return 'Pronta para começar';
    return parts.join(' · ');
  }

  QuestCard copyWith({
    String? listId,
    String? title,
    String? description,
    CardUrgency? urgency,
    DateTime? dueDate,
    bool clearDueDate = false,
    TimeOfDay? dueTime,
    bool clearDueTime = false,
    DateTime? completedAt,
    bool clearCompletedAt = false,
    double? position,
    List<String>? assigneeIds,
    List<ChecklistItem>? checklist,
    int? pomodorosCompleted,
    String? coverAttachmentId,
    bool clearCoverAttachmentId = false,
    List<CardAttachment>? attachments,
  }) {
    return QuestCard(
      id: id,
      listId: listId ?? this.listId,
      title: title ?? this.title,
      description: description ?? this.description,
      urgency: urgency ?? this.urgency,
      dueDate: clearDueDate ? null : (dueDate ?? this.dueDate),
      dueTime: clearDueTime ? null : (dueTime ?? this.dueTime),
      completedAt: clearCompletedAt ? null : (completedAt ?? this.completedAt),
      position: position ?? this.position,
      assigneeIds: assigneeIds ?? this.assigneeIds,
      checklist: checklist ?? this.checklist,
      pomodorosCompleted: pomodorosCompleted ?? this.pomodorosCompleted,
      coverAttachmentId: clearCoverAttachmentId
          ? null
          : (coverAttachmentId ?? this.coverAttachmentId),
      attachments: attachments ?? this.attachments,
    );
  }

  factory QuestCard.fromJson(Map<String, dynamic> json) {
    final rawChecklist = (json['checklist_items'] as List?) ?? const [];
    final items = rawChecklist
        .whereType<Map<String, dynamic>>()
        .map(ChecklistItem.fromJson)
        .toList()
      ..sort((a, b) => a.position.compareTo(b.position));

    final rawAssignees = (json['card_assignees'] as List?) ?? const [];
    final assignees = rawAssignees
        .whereType<Map<String, dynamic>>()
        .map((e) => e['user_id'] as String)
        .toList();

    final rawAttachments = (json['card_attachments'] as List?) ?? const [];
    final attachments = rawAttachments
        .whereType<Map<String, dynamic>>()
        .map(CardAttachment.fromJson)
        .toList();

    DateTime? dueDate;
    final rawDueDate = json['due_date'] as String?;
    if (rawDueDate != null && rawDueDate.isNotEmpty) {
      dueDate = DateTime.tryParse(rawDueDate);
    }

    TimeOfDay? dueTime;
    final rawDueTime = json['due_time'] as String?;
    if (rawDueTime != null && rawDueTime.contains(':')) {
      final parts = rawDueTime.split(':');
      final hour = int.tryParse(parts[0]);
      final minute = int.tryParse(parts[1]);
      if (hour != null && minute != null) {
        dueTime = TimeOfDay(hour: hour, minute: minute);
      }
    }

    DateTime? completedAt;
    final rawCompleted = json['completed_at'] as String?;
    if (rawCompleted != null && rawCompleted.isNotEmpty) {
      completedAt = DateTime.tryParse(rawCompleted);
    }

    return QuestCard(
      id: json['id'] as String,
      listId: json['list_id'] as String,
      title: (json['title'] as String?) ?? 'Sem título',
      description: (json['description'] as String?) ?? '',
      urgency: CardUrgency.fromDb(json['urgency'] as String?),
      dueDate: dueDate,
      dueTime: dueTime,
      completedAt: completedAt,
      position: ((json['position'] as num?) ?? 0).toDouble(),
      assigneeIds: assignees,
      checklist: items,
      pomodorosCompleted: ((json['pomodoros_completed'] as num?) ?? 0).toInt(),
      coverAttachmentId: json['cover_attachment_id'] as String?,
      attachments: attachments,
    );
  }
}

class BoardInvite {
  const BoardInvite({
    required this.id,
    required this.boardId,
    required this.token,
    required this.role,
    this.email,
  });

  final String id;
  final String boardId;
  final String token;
  final String role;
  final String? email;

  factory BoardInvite.fromJson(Map<String, dynamic> json) {
    return BoardInvite(
      id: json['id'] as String,
      boardId: json['board_id'] as String,
      token: json['token'] as String,
      role: (json['role'] as String?) ?? 'editor',
      email: json['email'] as String?,
    );
  }
}

class BoardMemberInfo {
  const BoardMemberInfo({
    required this.userId,
    required this.name,
    required this.role,
  });

  final String userId;
  final String name;
  final String role;
}

class CardCompletionResult {
  const CardCompletionResult({
    required this.earnedXp,
    required this.isRaid,
  });

  final int earnedXp;
  final bool isRaid;
}

class BoardDetailData {
  const BoardDetailData({
    required this.board,
    required this.lists,
    this.members = const [],
  });

  final Board board;
  final List<BoardList> lists;
  final List<BoardMemberInfo> members;
}
