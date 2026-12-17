import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pomquest/features/pomodoro/models/pomodoro_models.dart';
import 'package:pomquest/main.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  test('calcula tempo restante descontando pausas acumuladas', () {
    final start = DateTime.utc(2026, 12, 15, 12, 0, 0);
    final active = PomodoroSession(
      id: 's-1',
      userId: 'u-1',
      phase: PomodoroPhase.focus,
      status: PomodoroStatus.active,
      durationSeconds: 1500, // 25 min
      startedAt: start,
      pauseTotalSeconds: 120, // 2 min pausado antes
    );

    // Passaram 10 min de relógio, menos 2 min de pausa = 8 min de foco -> restam 17 min (1020s)
    final remaining = active.remainingSecondsAt(
      start.add(const Duration(minutes: 10)),
    );
    expect(remaining, 1020);
    expect(PomodoroSession.formatClock(remaining), '17:00');

    // Quando pausado, congela no instante pausedAt
    final paused = active.copyWith(
      status: PomodoroStatus.paused,
      pausedAt: start.add(const Duration(minutes: 10)),
    );
    expect(
      paused.remainingSecondsAt(start.add(const Duration(minutes: 25))),
      1020,
    );
  });

  testWidgets(
    'FAB do Pomodoro reconhece card aberto, vira mini timer e credita +10 XP ao concluir',
    (tester) async {
      await tester.pumpWidget(const ProviderScope(child: PomQuestApp()));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Continuar sem conta'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(find.text('Pular'));
      await tester.pumpAndSettle();

      // 1) Na tela Hoje (sem card aberto), FAB oferece "Só iniciar" e "Selecionar uma tarefa"
      await tester.tap(find.byIcon(Icons.timer_rounded));
      await tester.pumpAndSettle();

      expect(find.text('Só iniciar (25 min)'), findsOneWidget);
      expect(find.text('Selecionar uma tarefa'), findsOneWidget);

      // Fecha o sheet tocando fora
      await tester.tapAt(const Offset(20, 20));
      await tester.pumpAndSettle();

      // 2) Abre a aba Tarefas (direto na lista) e entra no card
      await tester.tap(find.bySemanticsLabel('Tarefas'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Responder e-mail do orientador'));
      await tester.pumpAndSettle();

      // Toca no FAB com o card aberto -> pergunta "Focar nesta tarefa?"
      await tester.tap(find.byIcon(Icons.timer_rounded).last);
      await tester.pumpAndSettle();

      expect(find.text('Focar nesta tarefa?'), findsOneWidget);
      expect(
        find.text('Sim, iniciar para esta tarefa (25 min)'),
        findsOneWidget,
      );

      await tester.tap(find.text('Sim, iniciar para esta tarefa (25 min)'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      // O FAB virou mini timer flutuante e o card foi movido para "Fazendo"
      expect(find.byTooltip('Pausar'), findsAtLeastNWidgets(1));
      final fazendoChip = tester.widget<ChoiceChip>(
        find.widgetWithText(ChoiceChip, 'Fazendo'),
      );
      expect(fazendoChip.selected, isTrue);

      // Pausa direto pelo botão do mini timer flutuante
      await tester.tap(find.byTooltip('Pausar').last);
      await tester.pumpAndSettle();
      expect(find.byTooltip('Retomar'), findsAtLeastNWidgets(1));

      // Abre o painel do mini timer e conclui o ciclo (+10 XP: de 35 XP para 45 XP)
      await tester.tap(find.byIcon(Icons.local_fire_department_rounded).last);
      await tester.pumpAndSettle();

      await tester.tap(find.text('Concluir ciclo'));
      await tester.pumpAndSettle();

      expect(find.textContaining('+10 XP'), findsOneWidget);
    },
  );
}
