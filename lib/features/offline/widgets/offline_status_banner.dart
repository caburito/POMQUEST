import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../boards/providers/boards_providers.dart';
import '../../today/providers/today_providers.dart';
import '../data/offline_boards_repository.dart';
import '../providers/offline_providers.dart';

class OfflineStatusBanner extends ConsumerWidget {
  const OfflineStatusBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(offlineSyncStatusProvider);
    if (!status.shouldShowBanner) return const SizedBox.shrink();

    final repo = ref.watch(boardsRepositoryProvider);
    final label = status.isSyncing
        ? 'Sincronizando ${status.pendingCount} alteração(ões)...'
        : status.pendingCount > 0
        ? 'Offline · ${status.pendingCount} alteração(ões) na fila'
        : 'Modo offline · exibindo dados salvos';

    return Material(
      color: AppColors.surfaceHigh,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: const BoxDecoration(
          border: Border(
            bottom: BorderSide(color: AppColors.outline, width: 0.8),
          ),
        ),
        child: Row(
          children: [
            Icon(
              status.isSyncing
                  ? Icons.sync_rounded
                  : Icons.cloud_off_rounded,
              size: 16,
              color: AppColors.xp,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textPrimary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            if (!status.isSyncing && repo is OfflineResilientBoardsRepository)
              TextButton(
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                ),
                onPressed: () async {
                  await repo.flushPendingQueue();
                  ref.invalidate(boardsListProvider);
                  ref.invalidate(dailyFocusPlanProvider);
                  ref.invalidate(userProfileProvider);
                  ref.invalidate(xpHistoryProvider);
                },
                child: const Text('Sincronizar'),
              ),
          ],
        ),
      ),
    );
  }
}
