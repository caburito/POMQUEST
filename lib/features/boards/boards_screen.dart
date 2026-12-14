import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';

class BoardsScreen extends StatelessWidget {
  const BoardsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.view_kanban_outlined,
              size: 48,
              color: AppColors.urgencyLow,
            ),
            const SizedBox(height: 12),
            Text('Seus Quadros', style: text.headlineSmall),
            const SizedBox(height: 8),
            Text(
              'Quadros pessoais e compartilhados (A fazer · Fazendo · Concluído) chegam na Fase 1.',
              textAlign: TextAlign.center,
              style: text.bodyMedium?.copyWith(color: AppColors.textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}
