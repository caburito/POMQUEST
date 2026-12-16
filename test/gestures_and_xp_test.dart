import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pomquest/main.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets(
    'arrastar para direita conclui com dano de boss + XP e Desfazer estorna',
    (tester) async {
      await tester.pumpWidget(const ProviderScope(child: PomQuestApp()));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Continuar sem conta'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(find.text('Pular'));
      await tester.pumpAndSettle();

      // XP inicial no card amarelo = 35 XP
      expect(find.text('Nível 1 · 35 XP'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Responder e-mail do orientador'),
        250,
      );

      // Arrasta para a direita o card "Responder e-mail do orientador" (urgência média = +20 XP)
      await tester.drag(
        find.text('Responder e-mail do orientador'),
        const Offset(400, 0),
      );
      await tester.pumpAndSettle();

      expect(find.text('Concluir tarefa?'), findsOneWidget);
      await tester.tap(find.text('Concluir'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('+20 XP'), findsOneWidget);

      // Finaliza animação e conclui no repositório -> 35 + 20 = 55 XP
      await tester.pumpAndSettle();
      expect(find.text('Desfazer'), findsOneWidget);

      // Desfazer estorna o XP de volta para 35 XP
      await tester.tap(find.text('Desfazer'));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(find.text('Nível 1 · 35 XP'), -250);
      expect(find.text('Nível 1 · 35 XP'), findsOneWidget);
    },
  );

  testWidgets(
    'arrastar para esquerda ataca o boss iniciando Pomodoro e marca Em combate',
    (tester) async {
      await tester.pumpWidget(const ProviderScope(child: PomQuestApp()));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Continuar sem conta'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(find.text('Pular'));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('Responder e-mail do orientador'),
        250,
      );

      await tester.fling(
        find.text('Responder e-mail do orientador'),
        const Offset(-500, 0),
        1000,
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Em combate'), findsOneWidget);
      expect(find.byTooltip('Pausar'), findsOneWidget);
    },
  );

  testWidgets(
    'no mobile, segurar no card abre tela cheia com animação líquida radial, HP e anexos',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(const ProviderScope(child: PomQuestApp()));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Continuar sem conta'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(find.text('Pular'));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('Responder e-mail do orientador'),
        250,
      );

      await tester.longPress(find.text('Responder e-mail do orientador'));
      await tester.pumpAndSettle();

      expect(find.text('HP da tarefa'), findsOneWidget);
      expect(find.text('Passos (Checklist)'), findsOneWidget);
    },
  );
}
