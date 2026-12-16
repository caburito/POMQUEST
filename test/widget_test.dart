import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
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
    'Home editorial limpa (sem tarefas), bloco azul abre Estatísticas e Tarefas abre direto na lista',
    (tester) async {
      await tester.pumpWidget(const ProviderScope(child: PomQuestApp()));
      await tester.pumpAndSettle();

      expect(find.text('PomQuest'), findsOneWidget);
      await tester.tap(find.text('Continuar sem conta'));
      await tester.pump();

      // Fase 1 da entrada calma: tela cheia off-white com "Olá, Aventureiro"
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Olá, Aventureiro'), findsOneWidget);
      expect(find.text('Pular'), findsOneWidget);

      // Após 1.7s revela a Home editorial limpa (sem lista de tarefas abaixo)
      await tester.pump(const Duration(milliseconds: 1700));
      await tester.pumpAndSettle();

      expect(find.text('Semana'), findsOneWidget);
      expect(find.text('Mês'), findsOneWidget);
      expect(find.text('Nível 1 · 35 XP'), findsOneWidget);
      expect(find.text('Responder e-mail do orientador'), findsNothing);

      // Tocar no bloco azul abre a página dedicada de Estatísticas
      await tester.ensureVisible(find.text('Seu progresso'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Seu progresso'));
      await tester.pumpAndSettle();
      expect(find.text('Estatísticas'), findsOneWidget);
      expect(find.text('Jobs no período'), findsOneWidget);

      // Volta para a Home
      await tester.pageBack();
      await tester.pumpAndSettle();

      // Navega para Calendário
      await tester.tap(find.bySemanticsLabel('Calendário'));
      await tester.pumpAndSettle();
      expect(find.text('Agendar'), findsOneWidget);

      // Navega para Tarefas -> abre DIRETO na lista de tarefas (com Só 1 tarefa e captura rápida)
      await tester.tap(find.bySemanticsLabel('Tarefas'));
      await tester.pumpAndSettle();

      expect(find.text('Só 1 tarefa'), findsOneWidget);
      expect(find.text('Entregar apresentação do projeto'), findsOneWidget);

      // Abre detalhe do card e verifica destaque ao editar título
      await tester.tap(find.text('Entregar apresentação do projeto'));
      await tester.pumpAndSettle();

      expect(find.textContaining('HP da tarefa'), findsOneWidget);
      expect(find.text('Passos (Checklist)'), findsOneWidget);
      expect(find.text('Anexos'), findsOneWidget);

      // Toca no título para ativar o destaque visual de edição
      await tester.tap(find.widgetWithText(TextField, 'Entregar apresentação do projeto'));
      await tester.pumpAndSettle();
      expect(find.text('Editando título'), findsOneWidget);
    },
  );
}
