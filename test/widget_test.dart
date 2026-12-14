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
    'executa ritual "Um passo de cada vez", exibe 3 urgências e navega aos quadros',
    (tester) async {
      await tester.pumpWidget(const ProviderScope(child: PomQuestApp()));
      await tester.pumpAndSettle();

      expect(find.text('PomQuest'), findsOneWidget);
      await tester.tap(find.text('Explorar em modo preview'));
      await tester.pump();

      // Fase 1 do ritual: loading calmante com "Um passo de cada vez" e botão Pular
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Um passo de cada vez'), findsOneWidget);
      expect(find.text('Pular'), findsOneWidget);

      // Fase 2 do ritual: após ~1.4s revela as 3 urgências com atrasada de ontem em 1º
      await tester.pump(const Duration(milliseconds: 1500));
      await tester.pumpAndSettle();

      expect(find.text('Começar meu dia'), findsOneWidget);
      expect(find.text('Pendente de ontem'), findsOneWidget);
      expect(find.text('Responder e-mail do orientador'), findsOneWidget);

      await tester.tap(find.text('Começar meu dia'));
      await tester.pumpAndSettle();

      // Na tela Hoje principal: rola até a seção recolhida com a 4ª tarefa
      await tester.scrollUntilVisible(
        find.text('Outras tarefas guardadas (1)'),
        200,
      );
      expect(find.text('Outras tarefas guardadas (1)'), findsOneWidget);
      await tester.tap(find.text('Outras tarefas guardadas (1)'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Organizar pasta de referências'),
        200,
      );
      expect(find.text('Organizar pasta de referências'), findsOneWidget);

      // Navega para Quadros e abre detalhe do card
      await tester.tap(find.text('Quadros'));
      await tester.pumpAndSettle();

      expect(find.text('Meu Quadro'), findsOneWidget);
      await tester.tap(find.text('Meu Quadro'));
      await tester.pumpAndSettle();

      expect(find.text('Entregar apresentação do projeto'), findsOneWidget);
      await tester.tap(find.text('Entregar apresentação do projeto'));
      await tester.pumpAndSettle();

      expect(find.text('Passos (Checklist)'), findsOneWidget);
    },
  );
}
