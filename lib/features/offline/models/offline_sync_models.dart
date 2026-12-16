enum PendingSyncType {
  toggleChecklist('toggle_checklist'),
  setCardCompleted('set_card_completed');

  const PendingSyncType(this.key);
  final String key;

  static PendingSyncType fromKey(String? raw) => PendingSyncType.values
      .firstWhere((e) => e.key == raw, orElse: () => toggleChecklist);
}

class PendingSyncAction {
  const PendingSyncAction({
    required this.id,
    required this.type,
    required this.targetId,
    required this.value,
    required this.createdAt,
  });

  final String id;
  final PendingSyncType type;
  final String targetId;
  final bool value;
  final DateTime createdAt;

  Map<String, dynamic> toJson() => {
    'id': id,
    'type': type.key,
    'target_id': targetId,
    'value': value,
    'created_at': createdAt.toUtc().toIso8601String(),
  };

  factory PendingSyncAction.fromJson(Map<String, dynamic> json) {
    return PendingSyncAction(
      id: json['id'] as String,
      type: PendingSyncType.fromKey(json['type'] as String?),
      targetId: json['target_id'] as String,
      value: (json['value'] as bool?) ?? false,
      createdAt:
          DateTime.tryParse((json['created_at'] as String?) ?? '')?.toUtc() ??
          DateTime.now().toUtc(),
    );
  }
}

class OfflineSyncStatus {
  const OfflineSyncStatus({
    this.isOffline = false,
    this.pendingCount = 0,
    this.isSyncing = false,
    this.lastSyncedAt,
  });

  final bool isOffline;
  final int pendingCount;
  final bool isSyncing;
  final DateTime? lastSyncedAt;

  bool get shouldShowBanner => isOffline || pendingCount > 0 || isSyncing;

  OfflineSyncStatus copyWith({
    bool? isOffline,
    int? pendingCount,
    bool? isSyncing,
    DateTime? lastSyncedAt,
  }) {
    return OfflineSyncStatus(
      isOffline: isOffline ?? this.isOffline,
      pendingCount: pendingCount ?? this.pendingCount,
      isSyncing: isSyncing ?? this.isSyncing,
      lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
    );
  }
}
