import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pomquest/features/boards/data/boards_repository.dart';
import 'package:pomquest/features/boards/models/board_models.dart';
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

      // Vai para a aba Tarefas (abre direto na lista)
      await tester.tap(find.bySemanticsLabel('Tarefas'));
      await tester.pumpAndSettle();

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

      // Volta para a Home e confirma estorno para 35 XP
      await tester.tap(find.bySemanticsLabel('Home'));
      await tester.pumpAndSettle();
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

      await tester.tap(find.bySemanticsLabel('Tarefas'));
      await tester.pumpAndSettle();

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
    'toque simples abre líquido, segurar abre menu extra e deletar tem confirmação + barra de contagem com Desfazer ação',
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

      await tester.tap(find.bySemanticsLabel('Tarefas'));
      await tester.pumpAndSettle();

      // 1) Segurar no card abre menu extra (Abrir, Arquivar, Deletar)
      await tester.longPress(find.text('Responder e-mail do orientador'));
      await tester.pumpAndSettle();

      expect(find.text('Abrir cartão'), findsOneWidget);
      expect(find.text('Arquivar cartão'), findsOneWidget);
      expect(find.text('Deletar cartão'), findsOneWidget);

      // 2) Deletar exige confirmação e depois exibe barra superior com contagem e "Desfazer ação"
      await tester.tap(find.text('Deletar cartão'));
      await tester.pumpAndSettle();

      expect(find.text('Excluir cartão?'), findsOneWidget);
      await tester.tap(find.text('Excluir'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('Desfazer ação'), findsOneWidget);
      expect(find.text('Responder e-mail do orientador'), findsNothing);

      // Clicar em "Desfazer ação" restaura o cartão intacto
      await tester.tap(find.text('Desfazer ação'));
      await tester.pumpAndSettle();
      expect(find.text('Responder e-mail do orientador'), findsOneWidget);

      // 3) Toque simples no card abre tela cheia com animação líquida radial
      await tester.tap(find.text('Responder e-mail do orientador'));
      await tester.pumpAndSettle();

      expect(find.textContaining('HP da tarefa'), findsOneWidget);
      expect(find.text('Passos (Checklist)'), findsOneWidget);
    },
  );

  test('HP híbrido combina checklist e pomodoros concluídos sem zerar antes da hora', () {
    // Sem checklist, urgência média: cada Pomodoro causa 34% de dano (cap 95%)
    const noChecklist0 = QuestCard(
      id: 'c1',
      listId: 'l1',
      title: 'Estudar',
      urgency: CardUrgency.medium,
      pomodorosCompleted: 0,
    );
    expect(noChecklist0.hpPercent, 100);

    final noChecklist1 = noChecklist0.copyWith(pomodorosCompleted: 1);
    expect(noChecklist1.hpPercent, 66);
    expect(noChecklist1.hpSummaryLabel, '1 foco');

    final noChecklist4 = noChecklist0.copyWith(pomodorosCompleted: 4);
    expect(noChecklist4.hpPercent, 5); // mínimo 5% até concluir

    // Com checklist (1/2 feitos = 50%) + 1 pomodoro (+8%) = 42% HP restante
    const withChecklist = QuestCard(
      id: 'c2',
      listId: 'l1',
      title: 'Apresentação',
      pomodorosCompleted: 1,
      checklist: [
        ChecklistItem(id: 'i1', cardId: 'c2', text: 'A', done: true, position: 1),
        ChecklistItem(id: 'i2', cardId: 'c2', text: 'B', done: false, position: 2),
      ],
    );
    expect(withChecklist.hpPercent, 42);
    expect(withChecklist.hpSummaryLabel, '1/2 passos · 1 foco');

    // Concluída = 0% HP
    final done = withChecklist.copyWith(completedAt: DateTime.now());
    expect(done.hpPercent, 0);
  });

  test('anexos e capa persistem no repositório em memória e atualizam ao remover', () async {
    final repo = InMemoryBoardsRepository();
    final detailBefore = await repo.loadBoardDetail('preview-board-1');
    final card = detailBefore.lists.first.cards.first;

    final att = await repo.uploadAttachment(
      boardId: 'preview-board-1',
      cardId: card.id,
      fileName: 'capa.png',
      bytes: Uint8List.fromList([137, 80, 78, 71]),
      mimeType: 'image/png',
      isImage: true,
    );
    await repo.setCardCover(cardId: card.id, attachmentId: att.id);

    final detailAfter = await repo.loadBoardDetail('preview-board-1');
    final updated = detailAfter.lists.first.cards.firstWhere((c) => c.id == card.id);
    expect(updated.attachments.length, 1);
    expect(updated.coverAttachment?.id, att.id);

    await repo.deleteAttachment(att);
    final detailRemoved = await repo.loadBoardDetail('preview-board-1');
    final cleaned = detailRemoved.lists.first.cards.firstWhere((c) => c.id == card.id);
    expect(cleaned.attachments, isEmpty);
    expect(cleaned.coverAttachment, isNull);
  });
}
