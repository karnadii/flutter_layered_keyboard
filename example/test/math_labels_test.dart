import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard_example/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:katex/katex.dart';

void main() {
  testWidgets('math keys are typeset and layers switch from their keys', (
    tester,
  ) async {
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Math'));
    await tester.pumpAndSettle();
    final keyboard = find.byType(LayeredKeyboard);

    // The home layout: theta is a key of its own, templates typeset.
    expect(find.text('θ'), findsOneWidget);
    expect(find.byType(Math), findsWidgets);

    // The fx key in the bottom row switches to the functions layer.
    await tester.tap(find.descendant(of: keyboard, matching: find.text('fx')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('sin'), findsOneWidget);

    // 123 returns home.
    await tester.tap(find.descendant(of: keyboard, matching: find.text('123')));
    await tester.pumpAndSettle();
    expect(find.text('θ'), findsOneWidget);

    // ABC switches to letters; the a key carries its Greek hint.
    await tester.tap(find.descendant(of: keyboard, matching: find.text('ABC')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('q'), findsOneWidget);
    // The number row sits above the letters now.
    expect(find.text('1'), findsWidgets);
    expect(find.text('α'), findsWidgets);
  });
}
