import 'dart:io';

import 'package:flutter_layered_keyboard_example/caps_behavior_example.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// A tall enough view for the readouts and keyboard.
void _tallView(WidgetTester tester) {
  tester.view.physicalSize = const Size(800, 1200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Future<void> _pumpPage(WidgetTester tester) async {
  _tallView(tester);
  await tester.pumpWidget(
    const MaterialApp(home: Scaffold(body: CapsBehaviorExample())),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
}

String _typed(WidgetTester tester) => tester
    .widget<TextField>(find.byKey(const Key('caps-field')))
    .controller!
    .text;

String _capsLock(WidgetTester tester) =>
    tester.widget<Text>(find.byKey(const Key('caps-lock'))).data!;

Finder _letterA() => find.text('a').first;

Future<void> _tapA(WidgetTester tester) async {
  await tester.tap(_letterA());
  await tester.pump();
}

void main() {
  test('the caps behaviour file imports only the public library', () {
    final source = File('lib/extensions/caps_behavior.dart').readAsStringSync();
    final layeredImports = RegExp(
      r"import\s+'package:flutter_layered_keyboard/([^']+)'",
    ).allMatches(source).map((match) => match.group(1)).toSet();
    expect(layeredImports, {'flutter_layered_keyboard.dart'});
    expect(source, isNot(contains('/src/')));
  });

  testWidgets('a tap types the letter after the tapping term', (tester) async {
    await _pumpPage(tester);
    expect(_typed(tester), '');

    await _tapA(tester);
    expect(_typed(tester), '', reason: 'waiting for a possible second tap');
    await tester.pump(const Duration(milliseconds: 250));
    expect(_typed(tester), 'a');
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('a double tap turns on Caps Lock and types nothing', (
    tester,
  ) async {
    await _pumpPage(tester);

    await _tapA(tester);
    await _tapA(tester);
    await tester.pump();
    expect(_typed(tester), '');
    expect(_capsLock(tester), 'on');

    // A letter under Caps Lock types capitals.
    await tester.tap(find.text('B').first);
    await tester.pump();
    expect(_typed(tester), 'B');

    // Double-tapping again turns it off.
    await _tapA(tester);
    await _tapA(tester);
    await tester.pump();
    expect(_capsLock(tester), 'off');
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('holding the key types its alternate', (tester) async {
    await _pumpPage(tester);

    final gesture = await tester.startGesture(tester.getCenter(_letterA()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(_typed(tester), 'á');

    await gesture.up();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(_typed(tester), 'á', reason: 'the release typed nothing more');
  });
}
