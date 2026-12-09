import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard_example/gamepad_example.dart';
import 'package:flutter_layered_keyboard_example/gamepad_layouts.dart';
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

/// Finds the region whose semantics label is [label].
Finder _regionFinder(String label) => find.byWidgetPredicate(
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
    await tester.tap(find.text('A'));
    await tester.pumpAndSettle();
    expect(_readout(tester, 'gamepad-last-event'), 'south up');
  });

  testWidgets('dragging a stick moves it in the gamepad snapshot', (
    tester,
  ) async {
    await _pumpGamepad(tester);
    final stick = _regionFinder('Left stick');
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

  testWidgets('dragging the trigger raises it in the snapshot', (tester) async {
    await _pumpGamepad(tester);
    final trigger = _regionFinder('Right trigger');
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
    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('the volume wheel sends consumer keys', (tester) async {
    await _pumpGamepad(tester);
    await _selectStyle(tester, GamepadStyle.handheld);
    final wheel = _regionFinder('Volume');
    expect(wheel, findsOneWidget);
    final rect = tester.getRect(wheel);
    final gesture = await tester.startGesture(rect.center);
    await tester.pump();
    await gesture.moveBy(Offset(0, -rect.height * 0.4));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();
    expect(_readout(tester, 'gamepad-last-event'), contains('Vol +'));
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
      gamepad: const EmulatedGamepadConfig(),
    );
    addTearDown(devices.dispose);
    for (final style in GamepadStyle.values) {
      final controller = LayeredKeyboardController(
        keymap: style.keymap,
        devices: devices,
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

  test('every style mixes key shapes and region kinds', () {
    for (final style in GamepadStyle.values) {
      final canvas = style.layout.root as CanvasNode;
      final shapes = <Type>{};
      for (final child in canvas.children) {
        switch (child.node) {
          case KeySlot(:final shape) || RegionSlot(:final shape):
            if (shape != null) shapes.add(shape.runtimeType);
          case _:
        }
      }
      expect(shapes.length, greaterThanOrEqualTo(2), reason: style.name);
      final kinds = style.keymap.defaultLayer.regions.values
          .map((region) => region.runtimeType)
          .toSet();
      expect(kinds.length, greaterThanOrEqualTo(2), reason: style.name);
    }
  });
}
