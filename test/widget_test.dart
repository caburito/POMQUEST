import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:pomquest/main.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets('navega do login (preview) para Quadros, abre quadro e card', (
    tester,
  ) async {
    await tester.pumpWidget(const ProviderScope(child: PomQuestApp()));
    await tester.pumpAndSettle();

    expect(find.text('PomQuest'), findsOneWidget);
    await tester.tap(find.text('Explorar em modo preview'));
    await tester.pumpAndSettle();

    expect(find.text('Um passo de cada vez'), findsOneWidget);

    await tester.tap(find.text('Quadros'));
    await tester.pumpAndSettle();

    expect(find.text('Meu Quadro'), findsOneWidget);
    await tester.tap(find.text('Meu Quadro'));
    await tester.pumpAndSettle();

    expect(find.text('Entregar apresentação do projeto'), findsOneWidget);
    await tester.tap(find.text('Entregar apresentação do projeto'));
    await tester.pumpAndSettle();

    expect(find.text('Passos (Checklist)'), findsOneWidget);
    expect(find.text('Próximo passo'), findsOneWidget);
  });
}
