import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../boards/models/board_models.dart';
import '../boards/providers/boards_providers.dart';
import '../boards/widgets/interactive_quest_card.dart';
import '../today/models/today_models.dart';
import '../today/providers/today_providers.dart';
import '../today/widgets/today_focus_card_tile.dart';

class CalendarScreen extends ConsumerStatefulWidget {
  const CalendarScreen({super.key});

  @override
  ConsumerState<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends ConsumerState<CalendarScreen> {
  late DateTime _focusedMonth;
  late DateTime _selectedDay;

  static const _monthNames = [
    'Janeiro',
    'Fevereiro',
    'Março',
    'Abril',
    'Maio',
    'Junho',
    'Julho',
    'Agosto',
    'Setembro',
    'Outubro',
    'Novembro',
    'Dezembro',
  ];

  static const _weekLabels = ['D', 'S', 'T', 'Q', 'Q', 'S', 'S'];

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _selectedDay = DateTime(now.year, now.month, now.day);
    _focusedMonth = DateTime(now.year, now.month, 1);
  }

  bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  Future<void> _scheduleTaskForSelectedDay() async {
    final boards = await ref.read(boardsRepositoryProvider).listBoards();
    if (boards.isEmpty || !mounted) return;
    final defaultBoard = boards.first;
    final detail = await ref
        .read(boardsRepositoryProvider)
        .loadBoardDetail(defaultBoard.id);
    if (detail.lists.isEmpty || !mounted) return;
    final targetList = detail.lists.firstWhere(
      (l) => l.kind == ListKind.todo,
      orElse: () => detail.lists.first,
    );

    final titleCtrl = TextEditingController();
    var urgency = CardUrgency.medium;
    TimeOfDay? pickedTime;

    final created = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadii.sheet)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            20,
            20,
            MediaQuery.viewInsetsOf(ctx).bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Agendar para ${_selectedDay.day.toString().padLeft(2, '0')}/${_selectedDay.month.toString().padLeft(2, '0')}',
                style: Theme.of(ctx).textTheme.titleLarge,
              ),
              const SizedBox(height: 14),
              TextField(
                controller: titleCtrl,
                autofocus: true,
                decoration: const InputDecoration(
                  labelText: 'O que precisa ser feito?',
                ),
              ),
              const SizedBox(height: 14),
              SegmentedButton<CardUrgency>(
                segments: [
                  for (final u in CardUrgency.values)
                    ButtonSegment(value: u, label: Text(u.label)),
                ],
                selected: {urgency},
                onSelectionChanged: (s) =>
                    setModalState(() => urgency = s.first),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () async {
                  final t = await showTimePicker(
                    context: ctx,
                    initialTime: pickedTime ?? const TimeOfDay(hour: 10, minute: 0),
                  );
                  if (t != null) setModalState(() => pickedTime = t);
                },
                icon: const Icon(Icons.schedule_rounded, size: 18),
                label: Text(
                  pickedTime == null
                      ? 'Definir horário (opcional)'
                      : '${pickedTime!.hour.toString().padLeft(2, '0')}:${pickedTime!.minute.toString().padLeft(2, '0')}',
                ),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () async {
                  if (titleCtrl.text.trim().isEmpty) return;
                  await ref.read(boardsRepositoryProvider).createCard(
                    listId: targetList.id,
                    title: titleCtrl.text.trim(),
                    urgency: urgency,
                    dueDate: _selectedDay,
                    dueTime: pickedTime,
                  );
                  if (ctx.mounted) Navigator.of(ctx).pop(true);
                },
                child: const Text('Agendar tarefa'),
              ),
            ],
          ),
        ),
      ),
    );

    titleCtrl.dispose();
    if (created == true) {
      ref.invalidate(boardDetailProvider(defaultBoard.id));
      ref.invalidate(dailyFocusPlanProvider);
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final planAsync = ref.watch(dailyFocusPlanProvider);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    final allItems = planAsync.asData?.value.allEligible ?? const <TodayTaskItem>[];
    final tasksByDay = <String, List<TodayTaskItem>>{};
    for (final item in allItems) {
      final due = item.card.dueDate;
      if (due == null) continue;
      final key = '${due.year}-${due.month}-${due.day}';
      tasksByDay.putIfAbsent(key, () => []).add(item);
    }

    final selectedKey =
        '${_selectedDay.year}-${_selectedDay.month}-${_selectedDay.day}';
    final selectedTasks = tasksByDay[selectedKey] ?? const <TodayTaskItem>[];

    final daysInMonth = DateTime(
      _focusedMonth.year,
      _focusedMonth.month + 1,
      0,
    ).day;
    final firstWeekdayOffset = _focusedMonth.weekday % 7; // Dom = 0

    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(dailyFocusPlanProvider),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 112),
        children: [
          Row(
            children: [
              Expanded(
                child: Text('Calendário', style: text.headlineMedium),
              ),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 44),
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                ),
                onPressed: _scheduleTaskForSelectedDay,
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Agendar'),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(AppRadii.card),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    IconButton(
                      onPressed: () => setState(() {
                        _focusedMonth = DateTime(
                          _focusedMonth.year,
                          _focusedMonth.month - 1,
                          1,
                        );
                      }),
                      icon: const Icon(Icons.chevron_left_rounded),
                    ),
                    Expanded(
                      child: Text(
                        '${_monthNames[_focusedMonth.month - 1]} ${_focusedMonth.year}',
                        textAlign: TextAlign.center,
                        style: text.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => setState(() {
                        _focusedMonth = DateTime(
                          _focusedMonth.year,
                          _focusedMonth.month + 1,
                          1,
                        );
                      }),
                      icon: const Icon(Icons.chevron_right_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    for (final w in _weekLabels)
                      Expanded(
                        child: Text(
                          w,
                          textAlign: TextAlign.center,
                          style: text.labelSmall?.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: firstWeekdayOffset + daysInMonth,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 7,
                    mainAxisSpacing: 6,
                    crossAxisSpacing: 4,
                  ),
                  itemBuilder: (context, index) {
                    if (index < firstWeekdayOffset) {
                      return const SizedBox.shrink();
                    }
                    final dayNum = index - firstWeekdayOffset + 1;
                    final day = DateTime(
                      _focusedMonth.year,
                      _focusedMonth.month,
                      dayNum,
                    );
                    final isSelected = _sameDay(day, _selectedDay);
                    final isToday = _sameDay(day, today);
                    final key = '${day.year}-${day.month}-${day.day}';
                    final hasTasks = (tasksByDay[key]?.isNotEmpty ?? false);

                    return InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () => setState(() => _selectedDay = day),
                      child: Container(
                        decoration: BoxDecoration(
                          color: isSelected
                              ? AppColors.xp
                              : isToday
                              ? AppColors.surfaceHigh
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(14),
                          border: isToday && !isSelected
                              ? Border.all(color: AppColors.xp, width: 1.2)
                              : null,
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              '$dayNum',
                              style: text.bodyMedium?.copyWith(
                                color: isSelected
                                    ? AppColors.textOnCard
                                    : AppColors.textPrimary,
                                fontWeight: (isSelected || isToday)
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                              ),
                            ),
                            if (hasTasks)
                              Container(
                                margin: const EdgeInsets.only(top: 2),
                                width: 5,
                                height: 5,
                                decoration: BoxDecoration(
                                  color: isSelected
                                      ? AppColors.textOnCard
                                      : AppColors.urgencyHigh,
                                  shape: BoxShape.circle,
                                ),
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Text(
            _sameDay(_selectedDay, today)
                ? 'Tarefas de hoje (${selectedTasks.length})'
                : 'Tarefas de ${_selectedDay.day.toString().padLeft(2, '0')}/${_selectedDay.month.toString().padLeft(2, '0')} (${selectedTasks.length})',
            style: text.titleLarge,
          ),
          const SizedBox(height: 12),
          if (selectedTasks.isEmpty)
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                'Nenhuma tarefa agendada para este dia. Toque em "Agendar" para incluir uma.',
                style: text.bodyMedium?.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
            )
          else
            for (final item in selectedTasks) ...[
              SizedBox(
                width: double.infinity,
                child: InteractiveQuestCard(
                  card: item.card,
                  boardId: item.boardId,
                  onOpen: () => context.push(
                    '/boards/${item.boardId}/cards/${item.card.id}',
                  ),
                  child: SizedBox(
                    width: double.infinity,
                    child: TodayFocusCardTile(
                      item: item,
                      today: today,
                      onTap: () => context.push(
                        '/boards/${item.boardId}/cards/${item.card.id}',
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],
        ],
      ),
    );
  }
}
