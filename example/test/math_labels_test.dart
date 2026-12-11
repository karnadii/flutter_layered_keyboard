import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard_example/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:katex/katex.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('math keys are typeset and layers switch from their keys', (
    tester,
  ) async {
    // The functions panel grows the keyboard, which the default test
    // surface is too short for.
    tester.view.physicalSize = const Size(800, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Math'));
    await tester.pumpAndSettle();
    final keyboard = find.byType(LayeredKeyboard);

    // The home layout: theta is a key of its own, templates typeset.
    expect(find.text('θ'), findsOneWidget);
    expect(find.byType(Math), findsWidgets);

    // The toolbar's far-left ƒx button opens the functions panel over
    // the letters.
    await tester.tap(find.descendant(of: keyboard, matching: find.text('ƒx')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byKey(const ValueKey('math-functions-list')), findsOneWidget);

    // Back to the keyboard; letters type into the field again.
    await tester.tap(find.bySemanticsLabel('Back to keyboard'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('math-functions-list')), findsNothing);
    expect(find.text('θ'), findsOneWidget);

    // The fx layer key switches to functions.
    await tester.tap(find.descendant(of: keyboard, matching: find.text('fx')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('sin'), findsOneWidget);

    // 123 returns home.
    await tester.tap(find.descendant(of: keyboard, matching: find.text('123')));
    await tester.pumpAndSettle();
    expect(find.text('θ'), findsOneWidget);

    // The ABC layer key switches to letters; the a key carries its
    // Greek hint.
    await tester.tap(find.descendant(of: keyboard, matching: find.text('ABC')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('q'), findsOneWidget);
    expect(find.text('α'), findsWidgets);

    // The 123 layer key returns home.
    await tester.tap(find.descendant(of: keyboard, matching: find.text('123')));
    await tester.pumpAndSettle();
    expect(find.text('θ'), findsOneWidget);
  });
}
