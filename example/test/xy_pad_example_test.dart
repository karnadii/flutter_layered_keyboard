import 'dart:io';

import 'package:flutter_layered_keyboard_example/xy_pad_example.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// A tall enough view for the readouts, log and keyboard.
void _tallView(WidgetTester tester) {
  tester.view.physicalSize = const Size(800, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Future<void> _pump(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
}

Finder _pad() => find.byKey(const ValueKey('sensor:xyPad'));

String _xText(WidgetTester tester) =>
    tester.widget<Text>(find.byKey(const Key('xy-x'))).data!;

String _yText(WidgetTester tester) =>
    tester.widget<Text>(find.byKey(const Key('xy-y'))).data!;

void main() {
  test('the XY pad file imports only the public libraries', () {
    final source = File('lib/extensions/xy_pad.dart').readAsStringSync();
    final layeredImports = RegExp(
      r"import\s+'package:flutter_layered_keyboard/([^']+)'",
    ).allMatches(source).map((match) => match.group(1)).toSet();
    expect(layeredImports, {
      'flutter_layered_keyboard.dart',
      'sensor_kit.dart',
    });
    expect(source, isNot(contains('/src/')));
  });

  testWidgets('the XY pad page builds and announces its label', (tester) async {
    _tallView(tester);
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: XyPadExample())),
    );
    await _pump(tester);

    expect(find.bySemanticsLabel('XY pad'), findsOneWidget);
    expect(
      tester.getSemantics(find.bySemanticsLabel('XY pad')).label,
      'XY pad',
    );
    expect(_pad(), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('dragging the pad reports both axes', (tester) async {
    _tallView(tester);
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: XyPadExample())),
    );
    await _pump(tester);
    expect(_xText(tester), '50%');
    expect(_yText(tester), '50%');

    final rect = tester.getRect(_pad());
    final gesture = await tester.startGesture(rect.center);
    await tester.pump();
    await gesture.moveTo(
      rect.center + Offset(rect.width * 0.25, -rect.height * 0.25),
    );
    await tester.pump();
    expect(_xText(tester), '75%');
    expect(_yText(tester), '25%');

    await gesture.up();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('xy 75%, 25% done'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('the FN layer turns the pad into arrow keys', (tester) async {
    _tallView(tester);
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: XyPadExample())),
    );
    await _pump(tester);

    await tester.tap(find.text('FN'));
    await _pump(tester);

    final rect = tester.getRect(_pad());
    final gesture = await tester.startGesture(rect.center);
    await tester.pump();
    await gesture.moveTo(rect.topCenter + const Offset(0, 4));
    await tester.pump();
    await gesture.up();
    await _pump(tester);
    expect(
      tester.widget<Text>(find.byKey(const Key('xy-last-key'))).data,
      contains('ArrowUp'),
    );
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('the pad takes D-pad focus', (tester) async {
    _tallView(tester);
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: XyPadExample())),
    );
    await _pump(tester);

    final focusFinder = find.descendant(
      of: _pad(),
      matching: find.byType(Focus),
    );
    expect(focusFinder, findsOneWidget);
    expect(tester.widget<Focus>(focusFinder).canRequestFocus, isTrue);

    final face = find.descendant(
      of: _pad(),
      matching: find.byType(CustomPaint),
    );
    Focus.of(tester.element(face.first)).requestFocus();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(Focus.of(tester.element(face.first)).hasFocus, isTrue);
    await tester.pump(const Duration(seconds: 1));
  });
}
