import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';

class TodayScreen extends StatelessWidget {
  const TodayScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 112),
      children: [
        Text('Um passo de cada vez', style: text.headlineMedium),
        const SizedBox(height: 6),
        Text(
          'Suas 3 urgências do dia vão aparecer aqui (Fase 2).',
          style: text.bodyMedium?.copyWith(color: AppColors.textSecondary),
        ),
        const SizedBox(height: 24),
        const _PreviewQuestCard(
          title: 'Urgência alta',
          subtitle: 'Coral + espada · atrasadas e prioritárias no topo',
          color: AppColors.urgencyHigh,
          icon: Icons.bolt_rounded,
          badge: 'Alta',
        ),
        const SizedBox(height: 14),
        const _PreviewQuestCard(
          title: 'Urgência média',
          subtitle: 'Amarelo + escudo · próximas entregas do dia',
          color: AppColors.urgencyMedium,
          icon: Icons.shield_outlined,
          badge: 'Média',
        ),
        const SizedBox(height: 14),
        const _PreviewQuestCard(
          title: 'Raid em grupo',
          subtitle: 'Lilás + estandarte · 2+ responsáveis · XP ×1,5',
          color: AppColors.raid,
          icon: Icons.flag_outlined,
          badge: 'Raid',
        ),
      ],
    );
  }
}

class _PreviewQuestCard extends StatelessWidget {
  const _PreviewQuestCard({
    required this.title,
    required this.subtitle,
    required this.color,
    required this.icon,
    required this.badge,
  });

  final String title;
  final String subtitle;
  final Color color;
  final IconData icon;
  final String badge;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(AppRadii.card),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: AppColors.textOnCard, size: 20),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: AppColors.textOnCard.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(AppRadii.pill),
                ),
                child: Text(
                  badge,
                  style: text.labelMedium?.copyWith(
                    color: AppColors.textOnCard,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            title,
            style: text.titleLarge?.copyWith(
              color: AppColors.textOnCard,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: text.bodyMedium?.copyWith(
              color: AppColors.textOnCard.withValues(alpha: 0.78),
            ),
          ),
        ],
      ),
    );
  }
}
