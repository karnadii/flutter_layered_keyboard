import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard_example/lock_lights.dart';
import 'package:flutter_layered_keyboard_example/virtual_keyboard_example.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _pump(
  WidgetTester tester, {
  Size size = const Size(1200, 1600),
  Brightness brightness = Brightness.light,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      theme: ThemeData(brightness: brightness),
      home: const Scaffold(body: VirtualKeyboardExample()),
    ),
  );
  await tester.pumpAndSettle();
}

String _text(WidgetTester tester) => tester
    .widget<TextField>(find.byKey(const Key('virtual-keyboard-field')))
    .controller!
    .text;

String _event(WidgetTester tester) =>
    tester.widget<Text>(find.byKey(const Key('virtual-keyboard-event'))).data!;

String _layer(WidgetTester tester) =>
    tester.widget<Text>(find.byKey(const Key('virtual-keyboard-layer'))).data!;

Finder _key(String label) => find.byWidgetPredicate(
  (widget) =>
      widget is LayeredKeyboardKey &&
      (widget.binding.label ?? '').toLowerCase() == label.toLowerCase(),
);

Future<void> _tapKey(WidgetTester tester, String label, {int index = 0}) async {
  final finder = _key(label).at(index);
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

LockLight _light(WidgetTester tester, String label) => tester
    .widgetList<LockLight>(find.byType(LockLight))
    .firstWhere((light) => light.label == label);

void main() {
  testWidgets('the KLE board types, shifts, deletes and enters', (
    tester,
  ) async {
    await _pump(tester);
    expect(find.byType(LayeredKeyboard), findsOneWidget);

    await _tapKey(tester, 'q');
    await _tapKey(tester, 'w');
    expect(_text(tester), 'qw');

    await _tapKey(tester, 'Shift');
    await _tapKey(tester, 'q');
    expect(_text(tester), 'qwQ');

    await _tapKey(tester, 'Backspace');
    expect(_text(tester), 'qw');

    await _tapKey(tester, 'Enter');
    expect(_text(tester), 'qw\n');

    await tester.tap(
      find.byWidgetPredicate(
        (widget) =>
            widget is LayeredKeyboardKey &&
            widget.binding.action is SpaceAction,
      ),
    );
    await tester.pumpAndSettle();
    expect(_text(tester), 'qw\n ');
  });

  testWidgets('the modifiers are in the next key event', (tester) async {
    await _pump(tester);
    for (final (label, modifier) in const [
      ('Ctrl', 'ctrl'),
      ('Alt', 'alt'),
      ('Win', 'meta'),
    ]) {
      await _tapKey(tester, label);
      await _tapKey(tester, 'q');
      expect(_event(tester), contains(modifier), reason: label);
      // A plain modifier key stays on until it is tapped again.
      await _tapKey(tester, label);
    }
  });

  testWidgets('holding Fn switches the layer and types digits', (tester) async {
    await _pump(tester);
    expect(_layer(tester), 'Layer base');

    final qCenter = tester.getCenter(_key('q'));
    final fn = await tester.startGesture(tester.getCenter(_key('Fn')));
    await tester.pump();
    expect(_layer(tester), 'Layer fn');

    await tester.tapAt(qCenter);
    await tester.pumpAndSettle();
    expect(_text(tester), '1');

    await fn.up();
    await tester.pumpAndSettle();
    expect(_layer(tester), 'Layer base');
  });

  testWidgets('the Ergogen board types and has its own modifiers', (
    tester,
  ) async {
    await _pump(tester);
    await tester.tap(find.text('Ergogen 36'));
    await tester.pumpAndSettle();

    await _tapKey(tester, 's');
    expect(_text(tester), 's');

    await _tapKey(tester, 'Shift');
    await _tapKey(tester, 's');
    expect(_text(tester), 'sS');

    await _tapKey(tester, '⌫');
    expect(_text(tester), 's');

    await _tapKey(tester, '↵');
    expect(_text(tester), 's\n');

    final wCenter = tester.getCenter(_key('w'));
    final fn = await tester.startGesture(tester.getCenter(_key('Fn')));
    await tester.pump();
    await tester.tapAt(wCenter);
    await tester.pumpAndSettle();
    expect(_text(tester), 's\n2');
    await fn.up();
    await tester.pumpAndSettle();
  });

  testWidgets('the lock lights show the board state', (tester) async {
    await _pump(tester);
    expect(_light(tester, 'Caps').isOn, isFalse);
    expect(_light(tester, 'Num').isOn, isFalse);
    expect(_light(tester, 'Scroll').isOn, isFalse);

    await _tapKey(tester, 'Caps Lock');
    expect(_light(tester, 'Caps').isOn, isTrue);

    final fn = await tester.startGesture(tester.getCenter(_key('Fn')));
    await tester.pump();
    await tester.tap(_key('Num'));
    await tester.pumpAndSettle();
    await tester.tap(_key('Scr'));
    await tester.pumpAndSettle();
    await fn.up();
    await tester.pumpAndSettle();
    expect(_light(tester, 'Num').isOn, isTrue);
    expect(_light(tester, 'Scroll').isOn, isTrue);
  });

  testWidgets('the page fits a 360 px phone in light and dark', (tester) async {
    for (final brightness in Brightness.values) {
      await _pump(tester, size: const Size(360, 800), brightness: brightness);
      expect(tester.takeException(), isNull, reason: '$brightness');
    }
  });
}
