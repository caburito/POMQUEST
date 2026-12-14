import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../models/today_models.dart';
import '../providers/today_providers.dart';

Future<void> showCustomizeFocusSheet(
  BuildContext context,
  DailyFocusPlan plan,
) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadii.sheet)),
    ),
    builder: (_) => CustomizeFocusSheet(plan: plan),
  );
}

class CustomizeFocusSheet extends ConsumerStatefulWidget {
  const CustomizeFocusSheet({required this.plan, super.key});

  final DailyFocusPlan plan;

  @override
  ConsumerState<CustomizeFocusSheet> createState() =>
      _CustomizeFocusSheetState();
}

class _CustomizeFocusSheetState extends ConsumerState<CustomizeFocusSheet> {
  late List<String> _selectedIds;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _selectedIds = widget.plan.topThree.map((e) => e.card.id).toList();
  }

  void _moveUp(int index) {
    if (index <= 0) return;
    setState(() {
      final tmp = _selectedIds[index - 1];
      _selectedIds[index - 1] = _selectedIds[index];
      _selectedIds[index] = tmp;
    });
  }

  void _moveDown(int index) {
    if (index >= _selectedIds.length - 1) return;
    setState(() {
      final tmp = _selectedIds[index + 1];
      _selectedIds[index + 1] = _selectedIds[index];
      _selectedIds[index] = tmp;
    });
  }

  void _removeAt(int index) {
    setState(() => _selectedIds.removeAt(index));
  }

  void _pickCandidate(String cardId) {
    setState(() {
      if (_selectedIds.contains(cardId)) return;
      if (_selectedIds.length < 3) {
        _selectedIds.add(cardId);
      } else {
        _selectedIds[2] = cardId;
      }
    });
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await ref
          .read(todayRepositoryProvider)
          .saveCustomFocus(widget.plan.today, _selectedIds);
      ref.invalidate(dailyFocusPlanProvider);
      if (mounted) Navigator.of(context).pop();
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _resetAuto() async {
    setState(() => _saving = true);
    try {
      await ref
          .read(todayRepositoryProvider)
          .resetCustomFocus(widget.plan.today);
      ref.invalidate(dailyFocusPlanProvider);
      if (mounted) Navigator.of(context).pop();
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final byId = {for (final it in widget.plan.allEligible) it.card.id: it};
    final selectedItems = [
      for (final id in _selectedIds)
        if (byId[id] != null) byId[id]!,
    ];
    final others = widget.plan.allEligible
        .where((it) => !_selectedIds.contains(it.card.id))
        .toList();

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.78,
      maxChildSize: 0.94,
      minChildSize: 0.5,
      builder: (context, scrollCtrl) {
        return ListView(
          controller: scrollCtrl,
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Ajustar as 3 urgências',
                    style: text.titleLarge,
                  ),
                ),
                TextButton(
                  onPressed: _saving ? null : _resetAuto,
                  child: const Text('Ordem automática'),
                ),
              ],
            ),
            Text(
              'Escolha e reordene até 3 tarefas para focar hoje.',
              style: text.bodySmall?.copyWith(color: AppColors.textSecondary),
            ),
            const SizedBox(height: 16),
            for (var i = 0; i < selectedItems.length; i++)
              Container(
                margin: const EdgeInsets.only(bottom: 10),
                decoration: BoxDecoration(
                  color: AppColors.surfaceHigh,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: selectedItems[i].card.cardColor,
                    width: 1.4,
                  ),
                ),
                child: ListTile(
                  leading: CircleAvatar(
                    radius: 14,
                    backgroundColor: selectedItems[i].card.cardColor,
                    foregroundColor: AppColors.textOnCard,
                    child: Text(
                      '${i + 1}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                      ),
                    ),
                  ),
                  title: Text(selectedItems[i].card.title),
                  subtitle: Text(
                    selectedItems[i].isOverdueOn(widget.plan.today)
                        ? '${selectedItems[i].boardTitle} · Pendente de ontem'
                        : '${selectedItems[i].boardTitle} · ${selectedItems[i].card.badgeLabel}',
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12,
                    ),
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: 'Subir',
                        onPressed: i == 0 ? null : () => _moveUp(i),
                        icon: const Icon(Icons.keyboard_arrow_up_rounded),
                      ),
                      IconButton(
                        tooltip: 'Descer',
                        onPressed: i == selectedItems.length - 1
                            ? null
                            : () => _moveDown(i),
                        icon: const Icon(Icons.keyboard_arrow_down_rounded),
                      ),
                      IconButton(
                        tooltip: 'Remover',
                        onPressed: () => _removeAt(i),
                        icon: const Icon(Icons.close_rounded, size: 18),
                      ),
                    ],
                  ),
                ),
              ),
            if (others.isNotEmpty) ...[
              const SizedBox(height: 14),
              Text(
                'Outras tarefas disponíveis',
                style: text.labelLarge?.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 8),
              for (final item in others)
                Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  decoration: BoxDecoration(
                    color: AppColors.bg,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: ListTile(
                    title: Text(item.card.title),
                    subtitle: Text(
                      '${item.boardTitle} · ${item.card.badgeLabel}',
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                    trailing: TextButton.icon(
                      onPressed: () => _pickCandidate(item.card.id),
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: Text(
                        _selectedIds.length < 3 ? 'Incluir' : 'Trocar 3ª',
                      ),
                    ),
                  ),
                ),
            ],
            const SizedBox(height: 20),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: const Text('Fixar minhas 3 de hoje'),
            ),
          ],
        );
      },
    );
  }
}
