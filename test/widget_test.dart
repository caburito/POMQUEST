import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:pomquest/main.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets('renderiza tela de login e entra em modo preview', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: PomQuestApp()));
    await tester.pumpAndSettle();

    expect(find.text('PomQuest'), findsOneWidget);
    expect(find.text('Explorar em modo preview'), findsOneWidget);

    await tester.tap(find.text('Explorar em modo preview'));
    await tester.pumpAndSettle();

    expect(find.text('Um passo de cada vez'), findsOneWidget);
  });
}
