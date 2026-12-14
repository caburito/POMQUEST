import '../../boards/models/board_models.dart';
import '../models/today_models.dart';

/// Seleciona e ordena as 3 urgências do dia segundo as regras do POMQUEST:
///
/// 1. Filtragem:
///    - Ignora cards concluídos ou em colunas `done`.
///    - Quadros pessoais: entram todos os cards.
///    - Quadros compartilhados: entram apenas os cards atribuídos a [currentUserId].
/// 2. Ordenação automática:
///    - 1º: atrasadas (data de entrega < [today], ex.: não concluídas ontem).
///    - 2º: urgência (`high` → `medium` → `low`).
///    - 3º: prazo (data mais próxima primeiro; sem data por último).
///    - 4º: horário de entrega mais próximo (sem horário por último).
///    - 5º: posição original no quadro.
/// 3. Customização manual:
///    - Se [savedFocus] estiver marcado como `customized`, respeita os IDs escolhidos
///      na ordem definida pelo usuário (até 3) e preenche eventuais vagas restantes
///      com a fila automática.
DailyFocusPlan buildDailyFocusPlan({
  required List<TodayTaskItem> candidates,
  required DateTime today,
  required String? currentUserId,
  SavedDailyFocus? savedFocus,
  int maxFocusCount = 3,
}) {
  final normalizedToday = DateTime(today.year, today.month, today.day);

  final eligible = candidates.where((item) {
    if (item.card.isCompleted) return false;
    if (item.listKind == ListKind.done) return false;
    if (item.isPersonalBoard) return true;
    if (currentUserId == null || currentUserId.isEmpty) return false;
    return item.card.assigneeIds.contains(currentUserId);
  }).toList();

  eligible.sort((a, b) => _compareTasks(a, b, normalizedToday));

  final isCustomized =
      savedFocus != null &&
      savedFocus.customized &&
      savedFocus.cardIds.isNotEmpty;

  final topThree = <TodayTaskItem>[];
  final chosenIds = <String>{};

  if (isCustomized) {
    final byId = {for (final item in eligible) item.card.id: item};
    for (final id in savedFocus.cardIds) {
      if (topThree.length >= maxFocusCount) break;
      final match = byId[id];
      if (match != null && chosenIds.add(id)) {
        topThree.add(match);
      }
    }
  }

  for (final item in eligible) {
    if (topThree.length >= maxFocusCount) break;
    if (chosenIds.add(item.card.id)) {
      topThree.add(item);
    }
  }

  final remaining = eligible
      .where((item) => !chosenIds.contains(item.card.id))
      .toList();

  return DailyFocusPlan(
    today: normalizedToday,
    topThree: topThree,
    remaining: remaining,
    allEligible: eligible,
    customized: isCustomized,
  );
}

int _compareTasks(TodayTaskItem a, TodayTaskItem b, DateTime today) {
  // 1. Atrasadas primeiro
  final aOverdue = a.isOverdueOn(today);
  final bOverdue = b.isOverdueOn(today);
  if (aOverdue != bOverdue) {
    return aOverdue ? -1 : 1;
  }

  // 2. Urgência (high=0, medium=1, low=2)
  final urgCmp = _urgencyRank(
    a.card.urgency,
  ).compareTo(_urgencyRank(b.card.urgency));
  if (urgCmp != 0) return urgCmp;

  // 3. Data de prazo mais próxima (com data antes de sem data)
  final aDate = a.card.dueDate;
  final bDate = b.card.dueDate;
  if (aDate != null && bDate != null) {
    final aDay = DateTime(aDate.year, aDate.month, aDate.day);
    final bDay = DateTime(bDate.year, bDate.month, bDate.day);
    final dCmp = aDay.compareTo(bDay);
    if (dCmp != 0) return dCmp;
  } else if (aDate != null || bDate != null) {
    return aDate != null ? -1 : 1;
  }

  // 4. Horário de entrega mais próximo (com horário antes de sem horário)
  final aTime = a.card.dueTime;
  final bTime = b.card.dueTime;
  if (aTime != null && bTime != null) {
    final aMin = aTime.hour * 60 + aTime.minute;
    final bMin = bTime.hour * 60 + bTime.minute;
    final tCmp = aMin.compareTo(bMin);
    if (tCmp != 0) return tCmp;
  } else if (aTime != null || bTime != null) {
    return aTime != null ? -1 : 1;
  }

  // 5. Posição e ID estáveis
  final posCmp = a.card.position.compareTo(b.card.position);
  if (posCmp != 0) return posCmp;
  return a.card.id.compareTo(b.card.id);
}

int _urgencyRank(CardUrgency urgency) => switch (urgency) {
  CardUrgency.high => 0,
  CardUrgency.medium => 1,
  CardUrgency.low => 2,
};
