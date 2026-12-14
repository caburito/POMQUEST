import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../models/today_models.dart';
import 'today_focus_card_tile.dart';

/// Ritual diário na 1ª abertura do dia:
/// 1) Mostra todas as tarefas do dia em um loading suave com a mensagem "Um passo de cada vez".
/// 2) A mensagem sobe e fixa no topo, revelando as 3 urgências do dia (atrasadas de ontem em 1º).
class DailyRitualOverlay extends StatefulWidget {
  const DailyRitualOverlay({
    required this.plan,
    required this.onFinish,
    required this.onCustomize,
    required this.onOpenCard,
    super.key,
  });

  final DailyFocusPlan plan;
  final VoidCallback onFinish;
  final VoidCallback onCustomize;
  final void Function(TodayTaskItem item) onOpenCard;

  @override
  State<DailyRitualOverlay> createState() => _DailyRitualOverlayState();
}

class _DailyRitualOverlayState extends State<DailyRitualOverlay> {
  bool _revealed = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(const Duration(milliseconds: 1400), () {
      if (mounted) setState(() => _revealed = true);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final totalCount = widget.plan.allEligible.length;

    return ColoredBox(
      color: AppColors.bg,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.self_improvement_rounded,
                    color: AppColors.xp,
                    size: 22,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Ritual do dia',
                    style: text.labelLarge?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const Spacer(),
                  TextButton(
                    onPressed: widget.onFinish,
                    child: const Text('Pular'),
                  ),
                ],
              ),
              Expanded(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 420),
                  switchInCurve: Curves.easeOutCubic,
                  child: _revealed
                      ? _buildRevealedStep(context)
                      : _buildCalmingLoadingStep(context, totalCount),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCalmingLoadingStep(BuildContext context, int totalCount) {
    final text = Theme.of(context).textTheme;
    final previewItems = widget.plan.allEligible.take(5).toList();

    return Center(
      key: const ValueKey('ritual-loading'),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Um passo de cada vez',
              textAlign: TextAlign.center,
              style: text.displaySmall,
            ),
            const SizedBox(height: 10),
            Text(
              totalCount == 0
                  ? 'Preparando seu dia com calma...'
                  : 'Olhando suas $totalCount tarefas e separando só as 3 mais urgentes...',
              textAlign: TextAlign.center,
              style: text.bodyMedium?.copyWith(color: AppColors.textSecondary),
            ),
            const SizedBox(height: 24),
            ClipRRect(
              borderRadius: BorderRadius.circular(AppRadii.pill),
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0.08, end: 1.0),
                duration: const Duration(milliseconds: 1300),
                curve: Curves.easeInOut,
                builder: (context, value, _) => LinearProgressIndicator(
                  value: value,
                  minHeight: 8,
                  backgroundColor: AppColors.surface,
                  color: AppColors.xp,
                ),
              ),
            ),
            if (previewItems.isNotEmpty) ...[
              const SizedBox(height: 24),
              for (final item in previewItems)
                Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border(
                      left: BorderSide(color: item.card.cardColor, width: 4),
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          item.card.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: text.bodyMedium,
                        ),
                      ),
                      if (item.isOverdueOn(widget.plan.today))
                        Text(
                          'De ontem',
                          style: text.labelSmall?.copyWith(
                            color: AppColors.urgencyHigh,
                          ),
                        ),
                    ],
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildRevealedStep(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final top = widget.plan.topThree;

    return Column(
      key: const ValueKey('ritual-revealed'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 8),
        Text('Um passo de cada vez', style: text.headlineMedium),
        const SizedBox(height: 4),
        Text(
          top.isEmpty
              ? 'Você não tem nenhuma urgência pendente agora.'
              : 'Aqui estão suas ${top.length} prioridades de hoje. O resto pode esperar.',
          style: text.bodyMedium?.copyWith(color: AppColors.textSecondary),
        ),
        const SizedBox(height: 18),
        Expanded(
          child: ListView.separated(
            itemCount: top.length,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final item = top[index];
              return TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: Duration(milliseconds: 300 + (index * 140)),
                curve: Curves.easeOutCubic,
                builder: (context, value, child) => Opacity(
                  opacity: value,
                  child: Transform.translate(
                    offset: Offset(0, (1 - value) * 16),
                    child: child,
                  ),
                ),
                child: TodayFocusCardTile(
                  item: item,
                  today: widget.plan.today,
                  rank: index + 1,
                  onTap: () => widget.onOpenCard(item),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 12),
        FilledButton(
          onPressed: widget.onFinish,
          child: const Text('Começar meu dia'),
        ),
        if (widget.plan.allEligible.length > 1) ...[
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: widget.onCustomize,
            child: const Text('Ajustar as 3 do dia'),
          ),
        ],
      ],
    );
  }
}
