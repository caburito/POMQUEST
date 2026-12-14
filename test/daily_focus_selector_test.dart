import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pomquest/features/boards/models/board_models.dart';
import 'package:pomquest/features/today/domain/daily_focus_selector.dart';
import 'package:pomquest/features/today/models/today_models.dart';

void main() {
  final today = DateTime(2026, 12, 14);
  final yesterday = DateTime(2026, 12, 13);
  final tomorrow = DateTime(2026, 12, 15);

  TodayTaskItem makeItem({
    required String id,
    CardUrgency urgency = CardUrgency.medium,
    DateTime? dueDate,
    TimeOfDay? dueTime,
    bool isPersonal = true,
    List<String> assignees = const [],
    ListKind listKind = ListKind.todo,
    DateTime? completedAt,
  }) {
    return TodayTaskItem(
      boardId: isPersonal ? 'b-personal' : 'b-shared',
      boardTitle: isPersonal ? 'Pessoal' : 'Equipe',
      isPersonalBoard: isPersonal,
      listKind: listKind,
      card: QuestCard(
        id: id,
        listId: 'l-1',
        title: 'Task $id',
        urgency: urgency,
        dueDate: dueDate,
        dueTime: dueTime,
        assigneeIds: assignees,
        completedAt: completedAt,
      ),
    );
  }

  test('prioriza atrasadas de ontem antes de urgência alta de hoje', () {
    final items = [
      makeItem(
        id: 'high-today-late',
        urgency: CardUrgency.high,
        dueDate: today,
        dueTime: const TimeOfDay(hour: 18, minute: 0),
      ),
      makeItem(
        id: 'high-today-early',
        urgency: CardUrgency.high,
        dueDate: today,
        dueTime: const TimeOfDay(hour: 10, minute: 0),
      ),
      makeItem(
        id: 'overdue-low',
        urgency: CardUrgency.low,
        dueDate: yesterday,
      ),
      makeItem(
        id: 'medium-tomorrow',
        urgency: CardUrgency.medium,
        dueDate: tomorrow,
      ),
    ];

    final plan = buildDailyFocusPlan(
      candidates: items,
      today: today,
      currentUserId: 'u-1',
    );

    expect(
      plan.topThree.map((e) => e.card.id).toList(),
      ['overdue-low', 'high-today-early', 'high-today-late'],
    );
    expect(plan.remaining.map((e) => e.card.id).toList(), ['medium-tomorrow']);
  });

  test('em quadros compartilhados inclui apenas cards atribuídos a mim', () {
    final items = [
      makeItem(
        id: 'shared-other',
        isPersonal: false,
        assignees: const ['u-2'],
        urgency: CardUrgency.high,
      ),
      makeItem(
        id: 'shared-mine',
        isPersonal: false,
        assignees: const ['u-1', 'u-2'],
        urgency: CardUrgency.medium,
      ),
      makeItem(id: 'done-card', listKind: ListKind.done),
    ];

    final plan = buildDailyFocusPlan(
      candidates: items,
      today: today,
      currentUserId: 'u-1',
    );

    expect(plan.topThree.map((e) => e.card.id).toList(), ['shared-mine']);
    expect(plan.remaining, isEmpty);
  });

  test('respeita ordem customizada e preenche vagas restantes', () {
    final items = [
      makeItem(id: 'a', urgency: CardUrgency.high),
      makeItem(id: 'b', urgency: CardUrgency.medium),
      makeItem(id: 'c', urgency: CardUrgency.low),
    ];

    final plan = buildDailyFocusPlan(
      candidates: items,
      today: today,
      currentUserId: 'u-1',
      savedFocus: const SavedDailyFocus(
        cardIds: ['c', 'b'],
        customized: true,
      ),
    );

    expect(plan.customized, isTrue);
    expect(plan.topThree.map((e) => e.card.id).toList(), ['c', 'b', 'a']);
  });
}
