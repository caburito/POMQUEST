import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../models/today_models.dart';

class TodayFocusCardTile extends StatelessWidget {
  const TodayFocusCardTile({
    required this.item,
    required this.today,
    required this.onTap,
    this.rank,
    super.key,
  });

  final TodayTaskItem item;
  final DateTime today;
  final VoidCallback onTap;
  final int? rank;

  String? _formatDue() {
    final d = item.card.dueDate;
    final t = item.card.dueTime;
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
    final card = item.card;
    final overdue = item.isOverdueOn(today);
    final dueLabel = _formatDue();
    final nextStep = card.nextStep;

    return Material(
      color: card.cardColor,
      borderRadius: BorderRadius.circular(AppRadii.card),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadii.card),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (rank != null)
                    Container(
                      width: 26,
                      height: 26,
                      alignment: Alignment.center,
                      decoration: const BoxDecoration(
                        color: AppColors.textOnCard,
                        shape: BoxShape.circle,
                      ),
                      child: Text(
                        '$rank',
                        style: text.labelMedium?.copyWith(
                          color: card.cardColor,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.textOnCard.withValues(alpha: 0.13),
                      borderRadius: BorderRadius.circular(AppRadii.pill),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          card.badgeIcon,
                          size: 15,
                          color: AppColors.textOnCard,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          card.badgeLabel,
                          style: text.labelSmall?.copyWith(
                            color: AppColors.textOnCard,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (overdue)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.textOnCard,
                        borderRadius: BorderRadius.circular(AppRadii.pill),
                      ),
                      child: Text(
                        'Pendente de ontem',
                        style: text.labelSmall?.copyWith(
                          color: card.cardColor,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  if (dueLabel != null)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.schedule_rounded,
                          size: 14,
                          color: AppColors.textOnCard.withValues(alpha: 0.8),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          dueLabel,
                          style: text.labelSmall?.copyWith(
                            color: AppColors.textOnCard.withValues(alpha: 0.88),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                card.title,
                style: text.titleLarge?.copyWith(
                  color: AppColors.textOnCard,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                item.boardTitle,
                style: text.labelMedium?.copyWith(
                  color: AppColors.textOnCard.withValues(alpha: 0.7),
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (nextStep != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.textOnCard.withValues(alpha: 0.11),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.arrow_forward_rounded,
                        size: 17,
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
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
