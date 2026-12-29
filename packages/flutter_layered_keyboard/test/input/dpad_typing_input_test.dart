import 'package:flutter/services.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/src/layout/key_geometry.dart';
import 'package:flutter_layered_keyboard/src/controller/keyboard_runtime.dart';
import 'package:flutter_layered_keyboard/src/input/dpad_key_navigator.dart';
import 'package:flutter_layered_keyboard/src/layout/layout_resolver.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'input_harness.dart';

KeyGeometry _key(String slot, Rect rect, int order) =>
    KeyGeometry(hitBounds: rect, keycap: rect, focusOrder: order, slotId: slot);

/// A three by three grid, one key per cell.
List<KeyGeometry> _grid() {
  const slots = [
    ['a', 'b', 'c'],
    ['d', 'e', 'f'],
    ['g', 'h', 'i'],
  ];
  var order = 0;
  return [
    for (var row = 0; row < 3; row++)
      for (var column = 0; column < 3; column++)
        _key(
          slots[row][column],
          Rect.fromLTWH(column * 100.0, row * 100.0, 100, 100),
          order++,
        ),
  ];
}

/// The keys of [controller]'s current layer that the D-pad may land on.
List<KeyGeometry> _navigableKeys(LayeredKeyboardController controller) {
  final layer = KeyboardRuntime.of(controller).currentLayer;
  final layout = controller.keymap.layoutFor(layer.layoutId);
  if (layout == null) return const [];
  final geometry = resolveLayout(
    layout,
    const LayoutMetrics(width: 1000, unitHeight: 100),
  );
  final keys = <KeyGeometry>[];
  for (final entry in geometry.entries) {
    final binding = layer.bindings[entry.key];
    if (binding == null || binding.action is NoopAction) continue;
    keys.add(entry.value);
  }
  keys.sort((a, b) => a.focusOrder.compareTo(b.focusOrder));
  return keys;
}

KeyGeometry _at(List<KeyGeometry> keys, String slot) =>
    keys.firstWhere((key) => key.slotId == slot);

/// The arrow keys from the highlighted key to [target], by breadth first
/// search over the navigator, so the path is the D-pad's own.
List<LogicalKeyboardKey> _pathTo(
  List<KeyGeometry> keys,
  String from,
  String target,
) {
  const arrows = {
    TraversalDirection.left: LogicalKeyboardKey.arrowLeft,
    TraversalDirection.right: LogicalKeyboardKey.arrowRight,
    TraversalDirection.up: LogicalKeyboardKey.arrowUp,
    TraversalDirection.down: LogicalKeyboardKey.arrowDown,
  };
  final previous = <String, (String, LogicalKeyboardKey)>{
    from: ('', LogicalKeyboardKey.arrowRight),
  };
  final queue = <String>[from];
  while (queue.isNotEmpty) {
    final slot = queue.removeAt(0);
    for (final entry in arrows.entries) {
      final next = DpadKeyNavigator.move(keys, slot, entry.key);
      if (next == null || next == slot || previous.containsKey(next)) {
        continue;
      }
      previous[next] = (slot, entry.value);
      if (next == target) {
        final path = <LogicalKeyboardKey>[];
        var step = next;
        while (step != from) {
          final (before, arrow) = previous[step]!;
          path.insert(0, arrow);
          step = before;
        }
        return path;
      }
      queue.add(next);
    }
  }
  return const [];
}

/// Sends [key] down and up, as a gamepad or remote would.
Future<void> _send(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyDownEvent(key);
  await tester.sendKeyUpEvent(key);
  await tester.pump();
}

/// Pumps a field with D-pad typing, returning its controller and text.
Future<({LayeredKeyboardController controller, TextEditingController text})>
_pumpDpadApp(WidgetTester tester, {bool enableDpadTyping = true}) async {
  final controller = LayeredKeyboardController(keymap: UsEnKeymap.standard);
  addTearDown(controller.dispose);
  final text = TextEditingController();
  addTearDown(text.dispose);
  await tester.pumpWidget(
    inputApp(
      enableDpadTyping: enableDpadTyping,
      controller: controller,
      body: TextField(controller: text),
    ),
  );
  return (controller: controller, text: text);
}

void main() {
  group('DpadKeyNavigator', () {
    test('initialSlot takes the first key in reading order', () {
      expect(DpadKeyNavigator.initialSlot(_grid()), 'a');
      expect(DpadKeyNavigator.initialSlot(const []), isNull);
    });

    test('a null or missing current slot starts at the first key', () {
      final keys = _grid();
      expect(DpadKeyNavigator.move(keys, null, TraversalDirection.right), 'a');
      expect(
        DpadKeyNavigator.move(keys, 'missing', TraversalDirection.down),
        'a',
      );
    });

    test('moves along the rows and columns of a grid', () {
      final keys = _grid();
      String? move(String slot, TraversalDirection direction) =>
          DpadKeyNavigator.move(keys, slot, direction);

      expect(move('e', TraversalDirection.left), 'd');
      expect(move('e', TraversalDirection.right), 'f');
      expect(move('e', TraversalDirection.up), 'b');
      expect(move('e', TraversalDirection.down), 'h');
      expect(move('a', TraversalDirection.left), 'a', reason: 'clamped');
      expect(move('a', TraversalDirection.up), 'a', reason: 'clamped');
      expect(move('i', TraversalDirection.right), 'i', reason: 'clamped');
      expect(move('i', TraversalDirection.down), 'i', reason: 'clamped');
    });

    test('prefers a key in the same column over a closer one elsewhere', () {
      final keys = [
        _key('a', const Rect.fromLTWH(0, 0, 100, 100), 0),
        _key('below', const Rect.fromLTWH(90, 100, 100, 100), 1),
        _key('farRight', const Rect.fromLTWH(300, 100, 100, 100), 2),
      ];
      expect(
        DpadKeyNavigator.move(keys, 'a', TraversalDirection.down),
        'below',
      );
    });

    test('prefers a key in the same row when moving sideways', () {
      final keys = [
        _key('a', const Rect.fromLTWH(0, 0, 100, 100), 0),
        _key('sameRow', const Rect.fromLTWH(100, 10, 100, 100), 1),
        _key('below', const Rect.fromLTWH(100, 200, 100, 100), 2),
      ];
      expect(
        DpadKeyNavigator.move(keys, 'a', TraversalDirection.right),
        'sameRow',
      );
    });

    test('QWERTY: right walks the top row and down stays in its column', () {
      final layer = UsEnKeymap.standard.defaultLayer;
      final layout = UsEnKeymap.standard.layoutFor(layer.layoutId)!;
      final geometry = resolveLayout(
        layout,
        const LayoutMetrics(width: 1000, unitHeight: 100),
      );
      final keys = [
        for (final entry in geometry.entries)
          if (layer.bindings[entry.key] case final binding?
              when binding.action is! NoopAction)
            entry.value,
      ]..sort((a, b) => a.focusOrder.compareTo(b.focusOrder));

      var slot = DpadKeyNavigator.initialSlot(keys);
      expect(slot, 'auto:0:0');
      final rowY = _at(keys, slot!).bounds.center.dy;
      for (var column = 1; column < 10; column++) {
        slot = DpadKeyNavigator.move(keys, slot, TraversalDirection.right);
        expect(
          _at(keys, slot!).bounds.center.dy,
          moreOrLessEquals(rowY),
          reason: 'right must stay on the row',
        );
      }
      expect(slot, 'auto:0:9');

      // Down from the top row, then up again, returns to the same key.
      final down = DpadKeyNavigator.move(
        keys,
        'auto:0:0',
        TraversalDirection.down,
      );
      expect(down, isNot('auto:0:0'));
      expect(
        DpadKeyNavigator.move(keys, down, TraversalDirection.up),
        'auto:0:0',
      );
    });
  });

  group('LayeredKeyboardInput D-pad typing', () {
    testWidgets('focusing the field highlights its first key and keeps focus', (
      tester,
    ) async {
      final app = await _pumpDpadApp(tester);
      await focusField(tester);
      final fieldFocus = FocusManager.instance.primaryFocus;
      expect(keyboard, findsOneWidget);
      expect(
        fieldFocus?.context?.findAncestorStateOfType<EditableTextState>(),
        isNotNull,
      );

      final runtime = KeyboardRuntime.of(app.controller);
      expect(runtime.virtualFocusSlotId, 'auto:0:0');
      expect(app.controller.focusedBinding?.label, 'q');
      expect(FocusManager.instance.primaryFocus, fieldFocus);
    });

    testWidgets('arrow keys move the highlight, never the field focus', (
      tester,
    ) async {
      final app = await _pumpDpadApp(tester);
      await focusField(tester);
      final fieldFocus = FocusManager.instance.primaryFocus;
      final runtime = KeyboardRuntime.of(app.controller);

      await _send(tester, LogicalKeyboardKey.arrowRight);
      expect(runtime.virtualFocusSlotId, 'auto:0:1');
      expect(app.controller.focusedBinding?.label, 'w');

      await _send(tester, LogicalKeyboardKey.arrowDown);
      expect(app.controller.focusedBinding?.label, 'a');

      await _send(tester, LogicalKeyboardKey.arrowRight);
      expect(app.controller.focusedBinding?.label, 's');

      await _send(tester, LogicalKeyboardKey.arrowUp);
      expect(app.controller.focusedBinding?.label, 'w');

      expect(FocusManager.instance.primaryFocus, fieldFocus);
      expect(app.text.text, isEmpty);
    });

    testWidgets('select types the highlighted key through the text client', (
      tester,
    ) async {
      final app = await _pumpDpadApp(tester);
      await focusField(tester);
      final fieldFocus = FocusManager.instance.primaryFocus;

      await tester.sendKeyDownEvent(LogicalKeyboardKey.select);
      await tester.pump();
      expect(app.controller.pressedBindings.value, isNotEmpty);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.select);
      await tester.pumpAndSettle();

      expect(app.text.text, 'q');
      expect(app.controller.pressedBindings.value, isEmpty);
      expect(FocusManager.instance.primaryFocus, fieldFocus);
    });

    testWidgets('enter and the gamepad A key activate too', (tester) async {
      final app = await _pumpDpadApp(tester);
      await focusField(tester);

      await _send(tester, LogicalKeyboardKey.enter);
      expect(app.text.text, 'q');

      await _send(tester, LogicalKeyboardKey.arrowRight);
      await _send(tester, LogicalKeyboardKey.gameButtonA);
      expect(app.text.text, 'qw');

      await _send(tester, LogicalKeyboardKey.numpadEnter);
      expect(app.text.text, 'qww');
    });

    testWidgets('a layer key switches layers and keeps a key highlighted', (
      tester,
    ) async {
      final app = await _pumpDpadApp(tester);
      await focusField(tester);
      final runtime = KeyboardRuntime.of(app.controller);
      final symbols = runtime.currentLayer.bindings.entries
          .firstWhere(
            (entry) => switch (entry.value.action) {
              LayerToAction(:final layerName) => layerName == 'symbols',
              _ => false,
            },
          )
          .key;
      final path = _pathTo(_navigableKeys(app.controller), 'auto:0:0', symbols);
      expect(path, isNotEmpty);
      for (final arrow in path) {
        await _send(tester, arrow);
      }
      expect(runtime.virtualFocusSlotId, symbols);

      await _send(tester, LogicalKeyboardKey.select);
      await tester.pumpAndSettle();

      expect(app.controller.currentLayerName, 'symbols');
      expect(runtime.virtualFocusSlotId, isNotNull);
      expect(
        app.controller.currentLayer.bindings[runtime.virtualFocusSlotId],
        isNotNull,
      );
    });

    testWidgets('hiding while select is held releases the key', (tester) async {
      final app = await _pumpDpadApp(tester);
      await focusField(tester);
      final runtime = KeyboardRuntime.of(app.controller);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.select);
      await tester.pump();
      expect(app.controller.pressedBindings.value, isNotEmpty);

      LayeredKeyboardInput.of(
        tester.element(find.byType(TextField)),
      ).hideKeyboard();
      await tester.pumpAndSettle();

      expect(app.controller.pressedBindings.value, isEmpty);
      expect(runtime.virtualFocusSlotId, isNull);
    });

    testWidgets('detaching while select is held releases the key', (
      tester,
    ) async {
      final app = await _pumpDpadApp(tester);
      await focusField(tester);
      final runtime = KeyboardRuntime.of(app.controller);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.select);
      await tester.pump();
      expect(app.controller.pressedBindings.value, isNotEmpty);

      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();

      expect(app.controller.pressedBindings.value, isEmpty);
      expect(runtime.virtualFocusSlotId, isNull);
    });

    testWidgets('without D-pad typing arrow keys move the cursor', (
      tester,
    ) async {
      final controller = LayeredKeyboardController(keymap: UsEnKeymap.standard);
      addTearDown(controller.dispose);
      final text = TextEditingController(text: 'abc');
      addTearDown(text.dispose);
      await tester.pumpWidget(
        inputApp(
          controller: controller,
          body: TextField(controller: text),
        ),
      );
      await focusField(tester);
      text.selection = const TextSelection.collapsed(offset: 1);
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();

      expect(text.selection.baseOffset, 2);
      expect(KeyboardRuntime.of(controller).virtualFocusSlotId, isNull);
    });
  });
}
