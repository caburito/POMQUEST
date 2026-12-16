import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:pomquest/core/config/supabase_provider.dart';
import 'package:pomquest/main.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  test('mapeia login Admin para e-mail da conta Admin', () {
    expect(
      AuthRepository.normalizeLoginIdentifier('Admin'),
      'admin@pomquest.app',
    );
    expect(
      AuthRepository.normalizeLoginIdentifier('user@test.com'),
      'user@test.com',
    );
  });

  testWidgets(
    'executa entrada calma "Olá", exibe Home editorial, Calendário e Tarefas',
    (tester) async {
      await tester.pumpWidget(const ProviderScope(child: PomQuestApp()));
      await tester.pumpAndSettle();

      expect(find.text('PomQuest'), findsOneWidget);
      await tester.tap(find.text('Continuar sem conta'));
      await tester.pump();

      // Fase 1 da entrada calma: tela cheia off-white com "Olá, Aventureiro" e botão Pular
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Olá, Aventureiro'), findsOneWidget);
      expect(find.text('Pular'), findsOneWidget);

      // Após 1.5s revela a Home editorial com Card Amarelo de XP e Card Azul Semana/Mês
      await tester.pump(const Duration(milliseconds: 1500));
      await tester.pumpAndSettle();

      expect(find.text('Semana'), findsOneWidget);
      expect(find.text('Mês'), findsOneWidget);
      expect(find.text('Nível 1 · 35 XP'), findsOneWidget);

      // Rola até as 3 urgências e seção recolhida
      await tester.scrollUntilVisible(
        find.text('Outras tarefas guardadas (1)'),
        250,
      );
      expect(find.text('Outras tarefas guardadas (1)'), findsOneWidget);

      // Navega para Calendário
      await tester.tap(find.text('Calendário'));
      await tester.pumpAndSettle();
      expect(find.text('Agendar'), findsOneWidget);

      // Navega para Tarefas e abre detalhe do card
      await tester.tap(find.text('Tarefas'));
      await tester.pumpAndSettle();

      expect(find.text('Meu Quadro'), findsOneWidget);
      await tester.tap(find.text('Meu Quadro'));
      await tester.pumpAndSettle();

      expect(find.text('Entregar apresentação do projeto'), findsOneWidget);
      await tester.tap(find.text('Entregar apresentação do projeto'));
      await tester.pumpAndSettle();

      expect(find.textContaining('HP da tarefa'), findsOneWidget);
      expect(find.text('Passos (Checklist)'), findsOneWidget);
      expect(find.text('Anexos'), findsOneWidget);
    },
  );
}
