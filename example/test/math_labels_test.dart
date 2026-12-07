import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard_example/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:katex/katex.dart';

void main() {
  testWidgets('math keys are typeset and Greek letters are named', (
    tester,
  ) async {
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Math'));
    await tester.pumpAndSettle();
    final keyboard = find.byType(LayeredKeyboard);

    for (final tab in ['123', 'f(x)', 'abc', 'αβγ']) {
      await tester.tap(
        find.descendant(of: keyboard, matching: find.text(tab)).first,
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: tab);
      if (tab == '123') expect(find.byType(Math), findsWidgets);
    }

    expect(find.text('theta'), findsOneWidget);
  });
}
