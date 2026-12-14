import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../models/board_models.dart';

class QuestCardTile extends StatelessWidget {
  const QuestCardTile({
    required this.card,
    required this.onTap,
    super.key,
  });

  final QuestCard card;
  final VoidCallback onTap;

  String? _formatDue() {
    final d = card.dueDate;
    final t = card.dueTime;
    if (d == null && t == null) return null;
    final parts = <String>[];
    if (d != null) {
      final day = d.day.toString().padLeft(2, '0');
      final month = d.month.toString().padLeft(2, '0');
      parts.add('$day/$month');
    }
    if (t != null) {
      final h = t.hour.toString().padLeft(2, '0');
      final m = t.minute.toString().padLeft(2, '0');
      parts.add('$h:$m');
    }
    return parts.join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final dueLabel = _formatDue();
    final nextStep = card.nextStep;

    return Material(
      color: card.cardColor,
      borderRadius: BorderRadius.circular(AppRadii.card),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadii.card),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(card.badgeIcon, color: AppColors.textOnCard, size: 18),
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.textOnCard.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(AppRadii.pill),
                    ),
                    child: Text(
                      card.badgeLabel,
                      style: text.labelSmall?.copyWith(
                        color: AppColors.textOnCard,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const Spacer(),
                  if (dueLabel != null)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.schedule_rounded,
                          size: 14,
                          color: AppColors.textOnCard.withValues(alpha: 0.78),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          dueLabel,
                          style: text.labelSmall?.copyWith(
                            color: AppColors.textOnCard.withValues(alpha: 0.85),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                card.title,
                style: text.titleMedium?.copyWith(
                  color: AppColors.textOnCard,
                  fontWeight: FontWeight.w700,
                  decoration: card.isCompleted
                      ? TextDecoration.lineThrough
                      : null,
                ),
              ),
              if (nextStep != null) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.textOnCard.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.arrow_forward_rounded,
                        size: 16,
                        color: AppColors.textOnCard,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Próximo passo: ${nextStep.text}',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: text.bodySmall?.copyWith(
                            color: AppColors.textOnCard,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              if (card.checklist.isNotEmpty) ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    Icon(
                      Icons.checklist_rounded,
                      size: 15,
                      color: AppColors.textOnCard.withValues(alpha: 0.75),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '${card.completedChecklistCount}/${card.checklist.length} passos',
                      style: text.labelSmall?.copyWith(
                        color: AppColors.textOnCard.withValues(alpha: 0.78),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
