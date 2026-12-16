import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/config/supabase_provider.dart';
import '../../offline/data/offline_boards_repository.dart';
import '../../offline/providers/offline_providers.dart';
import '../data/boards_repository.dart';
import '../models/board_models.dart';

final inMemoryBoardsRepoProvider = Provider<InMemoryBoardsRepository>(
  (ref) => InMemoryBoardsRepository(),
);

final boardsRepositoryProvider = Provider<BoardsRepository>((ref) {
  final client = ref.watch(supabaseClientProvider);
  final session = ref.watch(currentSessionProvider);
  final isPreview = ref.watch(previewModeProvider);

  if (client != null && session != null && !isPreview) {
    final statusNotifier = ref.read(offlineSyncStatusProvider.notifier);
    return OfflineResilientBoardsRepository(
      remote: SupabaseBoardsRepository(client),
      cache: ref.watch(offlineCacheStoreProvider),
      onStatusChanged: ({
        bool? isOffline,
        int? pendingCount,
        bool? isSyncing,
        DateTime? lastSyncedAt,
      }) => statusNotifier.update(
        isOffline: isOffline,
        pendingCount: pendingCount,
        isSyncing: isSyncing,
        lastSyncedAt: lastSyncedAt,
      ),
    );
  }
  return ref.watch(inMemoryBoardsRepoProvider);
});

final boardsListProvider = FutureProvider<List<Board>>((ref) async {
  return ref.watch(boardsRepositoryProvider).listBoards();
});

final boardDetailProvider = FutureProvider.family<BoardDetailData, String>((
  ref,
  boardId,
) async {
  final client = ref.watch(supabaseClientProvider);
  final session = ref.watch(currentSessionProvider);
  final isPreview = ref.watch(previewModeProvider);

  if (client != null && session != null && !isPreview) {
    final channel = client.channel('board-detail-$boardId')
      ..onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'cards',
        callback: (_) => ref.invalidateSelf(),
      )
      ..onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'checklist_items',
        callback: (_) => ref.invalidateSelf(),
      )
      ..subscribe();

    ref.onDispose(() {
      client.removeChannel(channel);
    });
  }

  return ref.watch(boardsRepositoryProvider).loadBoardDetail(boardId);
});
