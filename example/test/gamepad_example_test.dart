import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard_devices/flutter_layered_keyboard_devices.dart';
import 'package:flutter_layered_keyboard_example/gamepad_example.dart';
import 'package:flutter_layered_keyboard_example/gamepad_layouts.dart';
import 'package:flutter_layered_keyboard_example/gamepad_scene.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _pumpGamepad(WidgetTester tester, {Size? surface}) async {
  if (surface != null) {
    tester.view.physicalSize = surface;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }
  await tester.pumpWidget(MaterialApp(home: Scaffold(body: GamepadExample())));
  await tester.pumpAndSettle();
}

Future<void> _selectStyle(WidgetTester tester, GamepadStyle style) async {
  final label = find.text(style.label);
  expect(label, findsOneWidget);
  await tester.ensureVisible(label);
  await tester.pumpAndSettle();
  await tester.tap(label);
  await tester.pumpAndSettle();
}

String _readout(WidgetTester tester, String key) =>
    tester.widget<Text>(find.byKey(Key(key))).data!;

/// The lines in the events log, newest first.
String _eventsText(WidgetTester tester) => tester
    .widgetList<Text>(
      find.descendant(
        of: find.byKey(const Key('gamepad-events')),
        matching: find.byType(Text),
      ),
    )
    .map((text) => text.data ?? '')
    .join('\n');

/// Finds the sensor whose semantics label is [label].
Finder _sensorFinder(String label) => find.byWidgetPredicate(
  (widget) => widget is Semantics && widget.properties.label == label,
);

void main() {
  for (final style in GamepadStyle.values) {
    testWidgets('${style.name} builds without exceptions', (tester) async {
      await _pumpGamepad(tester);
      await _selectStyle(tester, style);
      expect(tester.takeException(), isNull);
      expect(find.byType(LayeredKeyboard), findsOneWidget);
    });
  }

  testWidgets('a face button tap shows its gamepad event', (tester) async {
    await _pumpGamepad(tester);
    await tester.tap(
      find.descendant(
        of: find.byType(LayeredKeyboard),
        matching: find.text('A'),
      ),
    );
    await tester.pumpAndSettle();
    expect(_eventsText(tester), contains('pad south up'));
  });

  testWidgets('key group face buttons press gamepad buttons', (tester) async {
    await _pumpGamepad(tester);
    await _selectStyle(tester, GamepadStyle.keyGroups);
    await tester.tap(
      find.descendant(
        of: find.byType(LayeredKeyboard),
        matching: find.text('A'),
      ),
    );
    await tester.pumpAndSettle();
    expect(_eventsText(tester), contains('pad south up'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('dragging a stick moves it in the gamepad snapshot', (
    tester,
  ) async {
    await _pumpGamepad(tester);
    final stick = _sensorFinder('Left stick');
    expect(stick, findsOneWidget);
    expect(_readout(tester, 'gamepad-snapshot'), contains('left: 0.00, 0.00'));
    final gesture = await tester.startGesture(tester.getCenter(stick));
    await tester.pump();
    await gesture.moveBy(const Offset(40, 20));
    await tester.pump();
    expect(
      _readout(tester, 'gamepad-snapshot'),
      isNot(contains('left: 0.00, 0.00')),
    );
    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('both sticks move at once', (tester) async {
    await _pumpGamepad(tester);
    final left = _sensorFinder('Left stick');
    final right = _sensorFinder('Right stick');
    final leftGesture = await tester.startGesture(tester.getCenter(left));
    final rightGesture = await tester.startGesture(tester.getCenter(right));
    await tester.pump();
    await leftGesture.moveBy(const Offset(30, 10));
    await rightGesture.moveBy(const Offset(-25, 15));
    await tester.pump();

    final snapshot = _readout(tester, 'gamepad-snapshot');
    expect(snapshot, isNot(contains('left: 0.00, 0.00')));
    expect(snapshot, isNot(contains('right: 0.00, 0.00')));

    await leftGesture.up();
    await rightGesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('tapping a stick clicks it', (tester) async {
    await _pumpGamepad(tester);
    final gesture = await tester.startGesture(
      tester.getCenter(_sensorFinder('Left stick')),
    );
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();
    // A tap clicks and releases at once, so the log — not the snapshot,
    // which shows the button already up — carries the evidence.
    expect(_eventsText(tester), contains('pad leftStickPress down'));
  });

  testWidgets('dragging the trigger raises it in the snapshot', (tester) async {
    await _pumpGamepad(tester);
    final trigger = _sensorFinder('Right trigger');
    expect(trigger, findsOneWidget);
    final rect = tester.getRect(trigger);
    expect(
      _readout(tester, 'gamepad-snapshot'),
      contains('triggers: 0.00 / 0.00'),
    );
    final gesture = await tester.startGesture(
      rect.centerLeft + const Offset(4, 0),
    );
    await tester.pump();
    await gesture.moveTo(rect.centerRight - const Offset(4, 0));
    await tester.pump();
    expect(
      _readout(tester, 'gamepad-snapshot'),
      isNot(contains('triggers: 0.00 / 0.00')),
    );
    // Pulled most of the way, the trigger also clicks its spare button.
    expect(_readout(tester, 'gamepad-snapshot'), contains('misc3'));
    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('the eight-way hat reports a diagonal', (tester) async {
    await _pumpGamepad(tester);
    await _selectStyle(tester, GamepadStyle.symmetricSticks);
    final dpad = _sensorFinder('Direction pad');
    final rect = tester.getRect(dpad);
    final gesture = await tester.startGesture(rect.center);
    await tester.pump();
    await gesture.moveTo(Offset(rect.right - 6, rect.top + 6));
    await tester.pump();
    expect(_readout(tester, 'gamepad-snapshot'), contains('hat: upRight'));
    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('starting a touch in the D-pad centre clicks it', (tester) async {
    await _pumpGamepad(tester);
    final dpad = _sensorFinder('Direction pad');
    final gesture = await tester.startGesture(tester.getCenter(dpad));
    await tester.pump(const Duration(milliseconds: 50));
    expect(_readout(tester, 'gamepad-snapshot'), contains('misc1'));
    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('Home rumbles the phone', (tester) async {
    await _pumpGamepad(tester);
    final home = find.descendant(
      of: find.byType(LayeredKeyboard),
      matching: find.text('HOME'),
    );
    await tester.tap(home);
    await tester.pump();
    expect(_readout(tester, 'gamepad-rumble'), contains('rumble low 0.90'));
    // Let the timed rumble finish inside the test.
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(_readout(tester, 'gamepad-rumble'), 'rumble off');
  });

  testWidgets('driving the dot to the ring scores', (tester) async {
    await _pumpGamepad(tester);
    final scene = tester.getRect(find.byType(GamepadScene));
    final stickRect = tester.getRect(_sensorFinder('Left stick'));
    final target = gamepadSceneTargets.first;
    final leanX =
        (target.dx * scene.width - scene.width / 2) / (scene.width / 2 - 20);
    final leanY =
        (target.dy * scene.height - scene.height / 2) / (scene.height / 2 - 20);
    final gesture = await tester.startGesture(stickRect.center);
    await tester.pump();
    await gesture.moveBy(
      Offset(leanX * stickRect.width / 2, leanY * stickRect.height / 2),
    );
    await tester.pumpAndSettle();
    expect(find.text('Score 1'), findsOneWidget);
    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('the throttle stays where the finger leaves it', (tester) async {
    await _pumpGamepad(tester);
    await _selectStyle(tester, GamepadStyle.handheld);
    final throttle = _sensorFinder('Throttle');
    expect(throttle, findsOneWidget);
    final rect = tester.getRect(throttle);
    final gesture = await tester.startGesture(
      Offset(rect.center.dx, rect.bottom - 4),
    );
    await tester.pump();
    await gesture.moveTo(Offset(rect.center.dx, rect.top + 4));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();
    final snapshot = _readout(tester, 'gamepad-snapshot');
    expect(snapshot, contains('throttle:'));
    expect(snapshot, isNot(contains('throttle: 0.00')));
  });

  testWidgets('the volume wheel sends consumer keys', (tester) async {
    await _pumpGamepad(tester);
    await _selectStyle(tester, GamepadStyle.handheld);
    final wheel = _sensorFinder('Volume');
    expect(wheel, findsOneWidget);
    final rect = tester.getRect(wheel);
    final gesture = await tester.startGesture(rect.center);
    await tester.pump();
    await gesture.moveBy(Offset(0, -rect.height * 0.4));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();
    expect(_eventsText(tester), contains('Vol +'));
  });

  testWidgets('fits a 360 by 740 surface in every style', (tester) async {
    await _pumpGamepad(tester, surface: const Size(360, 740));
    for (final style in GamepadStyle.values) {
      await _selectStyle(tester, style);
      expect(tester.takeException(), isNull, reason: style.name);
    }
  });

  test('every style is a valid keymap', () {
    for (final style in GamepadStyle.values) {
      expect(
        () => style.keymap.validate(),
        returnsNormally,
        reason: style.name,
      );
    }
  });

  test('every style drives the emulated gamepad', () {
    final devices = EmulatedDevices(
      mouse: const EmulatedMouseConfig(),
      gamepad: const EmulatedGamepadConfig(
        auxiliaryAxes: {
          AuxiliaryAxis.throttle: AuxiliaryAxisConfig(isBipolar: false),
        },
      ),
    );
    addTearDown(devices.dispose);
    for (final style in GamepadStyle.values) {
      final controller = LayeredKeyboardController(
        keymap: style.keymap,
        deviceOutput: devices.attach(),
      );
      addTearDown(controller.dispose);
    }
  });

  test('placed children fit the canvas and do not overlap', () {
    for (final style in GamepadStyle.values) {
      final canvas = style.layout.root as CanvasNode;
      final children = canvas.children;
      for (final child in children) {
        final rect = Rect.fromLTWH(child.x, child.y, child.width, child.height);
        expect(rect.left, greaterThanOrEqualTo(0), reason: style.name);
        expect(rect.top, greaterThanOrEqualTo(0), reason: style.name);
        expect(rect.right, lessThanOrEqualTo(canvas.width), reason: style.name);
        expect(
          rect.bottom,
          lessThanOrEqualTo(canvas.height),
          reason: style.name,
        );
      }
      for (var i = 0; i < children.length; i++) {
        for (var j = i + 1; j < children.length; j++) {
          final a = Rect.fromLTWH(
            children[i].x,
            children[i].y,
            children[i].width,
            children[i].height,
          );
          final b = Rect.fromLTWH(
            children[j].x,
            children[j].y,
            children[j].width,
            children[j].height,
          );
          final overlap = a.intersect(b);
          expect(
            overlap.width <= 0 || overlap.height <= 0,
            isTrue,
            reason:
                '${style.name}: ${children[i].node} overlaps '
                '${children[j].node}',
          );
        }
      }
    }
  });

  test('every style mixes key shapes and sensor kinds', () {
    for (final style in GamepadStyle.values) {
      final canvas = style.layout.root as CanvasNode;
      final shapes = <Type>{};
      for (final child in canvas.children) {
        switch (child.node) {
          case KeySlot(:final shape) || SensorSlot(:final shape):
            if (shape != null) shapes.add(shape.runtimeType);
          case KeyGroupNode(:final members, :final shape):
            if (shape != null) shapes.add(shape.runtimeType);
            for (final member in members) {
              final node = member.node;
              if (node is KeySlot && node.shape != null) {
                shapes.add(node.shape.runtimeType);
              }
            }
          case _:
        }
      }
      // The key groups style shapes its D-pad slices as custom outlines
      // only when the layout resolves, so at this level it shows the
      // ellipse of its plate and buttons as one shape kind.
      expect(
        shapes.length,
        greaterThanOrEqualTo(style == GamepadStyle.keyGroups ? 1 : 2),
        reason: style.name,
      );
      // Key groups hold keys only, so that style demos no sensors.
      if (style == GamepadStyle.keyGroups) continue;
      final kinds = style.keymap.sensors.values
          .map((sensor) => sensor.runtimeType)
          .toSet();
      expect(kinds.length, greaterThanOrEqualTo(2), reason: style.name);
    }
  });
}
