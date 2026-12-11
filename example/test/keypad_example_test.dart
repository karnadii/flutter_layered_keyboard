import 'package:flutter_layered_keyboard_example/keypad_example.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _pump(WidgetTester tester) async {
  tester.view.physicalSize = const Size(800, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    const MaterialApp(home: Scaffold(body: PhoneKeypadExample())),
  );
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.pump(const Duration(milliseconds: 50));
}

String _textOf(WidgetTester tester, Key key) =>
    tester.widget<TextField>(find.byKey(key)).controller!.text;

String _chip(WidgetTester tester, Key key) =>
    tester.widget<Text>(find.byKey(key)).data!;

void main() {
  testWidgets('the phone keypad page builds in abc mode', (tester) async {
    await _pump(tester);
    expect(find.text('Phone keypad'), findsOneWidget);
    expect(_chip(tester, const Key('keypad-mode-chip')), 'abc');
    expect(_textOf(tester, const Key('app-text')), isEmpty);
  });

  testWidgets('multi-tap types hello, Select settles each letter', (
    tester,
  ) async {
    await _pump(tester);

    // 44 33 555, Select, 555, Select, 666, Select — the old way to say it.
    for (final press in ['4', '4', '3', '3', '5', '5', '5']) {
      await _tap(tester, find.text(press));
    }
    await _tap(tester, find.text('Select'));
    for (final press in ['5', '5', '5']) {
      await _tap(tester, find.text(press));
    }
    await _tap(tester, find.text('Select'));
    for (final press in ['6', '6', '6']) {
      await _tap(tester, find.text(press));
    }
    await _tap(tester, find.text('Select'));

    // Sentence capitalization may raise the first letter.
    expect(_textOf(tester, const Key('app-text')).toLowerCase(), 'hello');
  });

  testWidgets('Options cycles to digits, Clear deletes', (tester) async {
    await _pump(tester);
    await _tap(tester, find.text('2'));
    await _tap(tester, find.text('Clear'));
    await tester.pumpAndSettle();
    expect(_textOf(tester, const Key('app-text')), isEmpty);

    await _tap(tester, find.text('Options'));
    await tester.pumpAndSettle();
    expect(_chip(tester, const Key('keypad-mode-chip')), '123');

    await _tap(tester, find.text('4'));
    await _tap(tester, find.text('Select'));
    expect(_textOf(tester, const Key('app-text')), '4');
  });
}
