import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/offline_cache_store.dart';
import '../models/offline_sync_models.dart';

final offlineCacheStoreProvider = Provider<OfflineCacheStore>(
  (ref) => OfflineCacheStore(),
);

final offlineSyncStatusProvider =
    NotifierProvider<OfflineSyncStatusNotifier, OfflineSyncStatus>(
      OfflineSyncStatusNotifier.new,
    );

class OfflineSyncStatusNotifier extends Notifier<OfflineSyncStatus> {
  @override
  OfflineSyncStatus build() => const OfflineSyncStatus();

  void update({
    bool? isOffline,
    int? pendingCount,
    bool? isSyncing,
    DateTime? lastSyncedAt,
  }) {
    if (!ref.mounted) return;
    state = state.copyWith(
      isOffline: isOffline,
      pendingCount: pendingCount,
      isSyncing: isSyncing,
      lastSyncedAt: lastSyncedAt,
    );
  }
}
