import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import 'models/board_models.dart';
import 'providers/boards_providers.dart';

class BoardsScreen extends ConsumerWidget {
  const BoardsScreen({super.key});

  Future<void> _showCreateBoardDialog(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final ctrl = TextEditingController();
    final title = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Novo quadro'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Nome do quadro',
            hintText: 'Ex.: Estudos, Casa, Projeto X',
          ),
          onSubmitted: (v) => Navigator.of(ctx).pop(v),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(ctrl.text),
            child: const Text('Criar'),
          ),
        ],
      ),
    );
    ctrl.dispose();

    if (title == null || title.trim().isEmpty) return;
    try {
      final board = await ref
          .read(boardsRepositoryProvider)
          .createBoard(title: title.trim());
      ref.invalidate(boardsListProvider);
      if (context.mounted) {
        context.push('/boards/${board.id}');
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao criar quadro: $e')),
        );
      }
    }
  }

  Future<void> _showJoinInviteDialog(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final ctrl = TextEditingController();
    final token = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Entrar por convite'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Código do convite',
            hintText: 'Cole o código recebido',
          ),
          onSubmitted: (v) => Navigator.of(ctx).pop(v),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(ctrl.text),
            child: const Text('Entrar'),
          ),
        ],
      ),
    );
    ctrl.dispose();

    if (token == null || token.trim().isEmpty) return;
    try {
      final boardId = await ref
          .read(boardsRepositoryProvider)
          .acceptInvite(token.trim());
      ref.invalidate(boardsListProvider);
      if (context.mounted) {
        context.push('/boards/$boardId');
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Não foi possível aceitar o convite: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final boardsAsync = ref.watch(boardsListProvider);

    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(boardsListProvider),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 112),
        children: [
          Row(
            children: [
              Expanded(
                child: Text('Seus Quadros', style: text.headlineMedium),
              ),
              IconButton.filledTonal(
                tooltip: 'Entrar por convite',
                onPressed: () => _showJoinInviteDialog(context, ref),
                icon: const Icon(Icons.group_add_outlined),
              ),
              const SizedBox(width: 8),
              IconButton.filled(
                tooltip: 'Novo quadro',
                onPressed: () => _showCreateBoardDialog(context, ref),
                icon: const Icon(Icons.add_rounded),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Quadros pessoais e compartilhados com suas colunas e missões.',
            style: text.bodyMedium?.copyWith(color: AppColors.textSecondary),
          ),
          const SizedBox(height: 20),
          boardsAsync.when(
            loading: () => const Center(
              child: Padding(
                padding: EdgeInsets.all(40),
                child: CircularProgressIndicator(),
              ),
            ),
            error: (err, _) => Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(AppRadii.card),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Erro ao carregar quadros', style: text.titleMedium),
                  const SizedBox(height: 6),
                  Text(
                    '$err',
                    style: text.bodySmall?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton(
                    onPressed: () => ref.invalidate(boardsListProvider),
                    child: const Text('Tentar novamente'),
                  ),
                ],
              ),
            ),
            data: (boards) {
              if (boards.isEmpty) {
                return Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(AppRadii.card),
                  ),
                  child: Column(
                    children: [
                      const Icon(
                        Icons.view_kanban_outlined,
                        size: 44,
                        color: AppColors.urgencyLow,
                      ),
                      const SizedBox(height: 12),
                      Text('Nenhum quadro ainda', style: text.titleLarge),
                      const SizedBox(height: 8),
                      FilledButton.icon(
                        onPressed: () => _showCreateBoardDialog(context, ref),
                        icon: const Icon(Icons.add_rounded),
                        label: const Text('Criar meu primeiro quadro'),
                      ),
                    ],
                  ),
                );
              }

              return Column(
                children: [
                  for (final board in boards) ...[
                    _BoardTile(
                      board: board,
                      onTap: () => context.push('/boards/${board.id}'),
                    ),
                    const SizedBox(height: 12),
                  ],
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _BoardTile extends StatelessWidget {
  const _BoardTile({required this.board, required this.onTap});

  final Board board;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final accent = board.isPersonal ? AppColors.urgencyLow : AppColors.raid;

    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(AppRadii.card),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadii.card),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(
                  board.isPersonal
                      ? Icons.shield_outlined
                      : Icons.flag_outlined,
                  color: accent,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(board.title, style: text.titleMedium),
                    const SizedBox(height: 4),
                    Text(
                      board.isPersonal
                          ? 'Quadro pessoal'
                          : 'Compartilhado · ${_roleLabel(board.myRole)}',
                      style: text.bodySmall?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                color: AppColors.textSecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _roleLabel(String role) => switch (role) {
    'owner' => 'Dono',
    'editor' => 'Editor',
    _ => 'Leitor',
  };
}
