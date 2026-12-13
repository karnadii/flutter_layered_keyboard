import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/src/controller/keyboard_runtime.dart';
import 'package:flutter_layered_keyboard/src/widgets/key_gesture_handler.dart';
import 'package:flutter_test/flutter_test.dart';

import 'keyboard_harness.dart';

const _a = KeyBinding(action: KeyboardAction.character('a'), label: 'a');
const _b = KeyBinding(action: KeyboardAction.character('b'), label: 'b');
const _at = KeyBinding(action: KeyboardAction.character('@'), label: '@');

void main() {
  group('controller pressed keys', () {
    test('is empty at first and cannot be changed by the caller', () {
      final controller = LayeredKeyboardController(
        keymap: keymapOf(const [
          [_a, _b],
        ]),
      );
      addTearDown(controller.dispose);

      expect(controller.pressedKeys.value, isEmpty);
      expect(
        () => controller.pressedKeys.value.add(_a),
        throwsUnsupportedError,
      );
      expect(controller.pressedKeys.value, isEmpty);
    });

    test('a key stays until every press of it is released', () {
      final controller = LayeredKeyboardController(
        keymap: keymapOf(const [
          [_a],
        ]),
      );
      addTearDown(controller.dispose);
      final seen = <Set<KeyBinding>>[];
      controller.pressedKeys.addListener(
        () => seen.add(controller.pressedKeys.value),
      );

      KeyboardRuntime.of(controller).pressBinding(_a);
      KeyboardRuntime.of(controller).pressBinding(_a);
      expect(controller.pressedKeys.value, {_a});

      KeyboardRuntime.of(controller).releaseBinding(_a);
      expect(controller.pressedKeys.value, {
        _a,
      }, reason: 'one press of the same key is still down');

      KeyboardRuntime.of(controller).releaseBinding(_a);
      expect(controller.pressedKeys.value, isEmpty);

      // A release without a press changes nothing.
      KeyboardRuntime.of(controller).releaseBinding(_a);
      expect(controller.pressedKeys.value, isEmpty);

      expect(seen, [
        {_a},
        isEmpty,
      ], reason: 'one notification per change of the set');
    });

    test('disposal clears outstanding presses', () {
      final controller = LayeredKeyboardController(
        keymap: keymapOf(const [
          [_a],
        ]),
      );
      KeyboardRuntime.of(controller).pressBinding(_a);
      expect(controller.pressedKeys.value, {_a});

      controller.dispose();

      expect(controller.pressedKeys.value, isEmpty);
    });
  });

  group('pressed keys while touching', () {
    testWidgets('a pointer cancel removes the key', (tester) async {
      final harness = await pumpRows(tester, const [
        [_a],
      ]);
      final gesture = await tester.startGesture(
        tester.getCenter(find.text('a')),
      );
      await tester.pump();
      expect(harness.controller.pressedKeys.value, {_a});

      await gesture.cancel();
      await tester.pumpAndSettle();

      expect(harness.controller.pressedKeys.value, isEmpty);
    });

    testWidgets('sliding off the key removes it', (tester) async {
      final harness = await pumpRows(tester, const [
        [_a, _b],
      ]);
      final gesture = await tester.startGesture(
        tester.getCenter(find.text('a')),
      );
      await tester.pump();
      expect(harness.controller.pressedKeys.value, {_a});

      await gesture.moveBy(const Offset(0, -200));
      await tester.pumpAndSettle();

      expect(harness.controller.pressedKeys.value, isEmpty);
      await gesture.up();
      await tester.pumpAndSettle();
    });

    testWidgets('a layer change keeps the press until the lift', (
      tester,
    ) async {
      final harness = await pumpKeymap(
        tester,
        KeyboardKeymap(
          name: 'two',
          defaultLayerName: 'first',
          layers: {
            'first': KeyboardLayer.rows('first', [
              [_a],
            ]),
            'second': KeyboardLayer.rows('second', [
              [_at],
            ]),
          },
        ),
      );
      final gesture = await tester.startGesture(
        tester.getCenter(find.text('a')),
      );
      await tester.pump();

      harness.controller.switchLayer('second');
      await tester.pumpAndSettle();
      expect(harness.controller.pressedKeys.value, {
        _a,
      }, reason: 'the press keeps the key it started on');

      await gesture.up();
      await tester.pumpAndSettle();
      expect(harness.controller.pressedKeys.value, isEmpty);
    });

    testWidgets('removing the key widget keeps the press until the lift', (
      tester,
    ) async {
      final harness = await pumpKeymap(
        tester,
        KeyboardKeymap(
          name: 'shrinking',
          defaultLayerName: 'tall',
          layers: {
            'tall': KeyboardLayer.rows('tall', [
              [_a],
            ]),
            'short': KeyboardLayer.rows('short', [
              [_b],
            ]),
          },
        ),
      );
      final gesture = await tester.startGesture(
        tester.getCenter(find.text('a')),
      );
      await tester.pump();

      harness.controller.switchLayer('short');
      await tester.pumpAndSettle();
      expect(harness.controller.pressedKeys.value, {_a});

      await gesture.up();
      await tester.pumpAndSettle();
      expect(harness.controller.pressedKeys.value, isEmpty);
    });

    testWidgets('focus activation presses and releases', (tester) async {
      final harness = await pumpRows(tester, const [
        [_a],
      ]);
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xFF000000),
          builder: (context, _) => Overlay.wrap(
            child: Align(
              alignment: Alignment.bottomCenter,
              child: SizedBox(
                width: 400,
                child: LayeredKeyboard(
                  controller: harness.controller,
                  enableFocusNavigation: true,
                  feedback: KeyboardFeedback.none,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      Focus.of(tester.element(find.text('a'))).requestFocus();
      await tester.pump();

      await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(harness.controller.pressedKeys.value, {_a});

      await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(harness.controller.pressedKeys.value, isEmpty);
    });
  });

  group('standalone keys', () {
    testWidgets('share the pressed state of the keyboard controller', (
      tester,
    ) async {
      final controller = LayeredKeyboardController(
        keymap: keymapOf(const [
          [_a],
        ]),
      );
      addTearDown(controller.dispose);
      await pumpHosted(
        tester,
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            LayeredKeyboard(
              controller: controller,
              feedback: KeyboardFeedback.none,
            ),
            LayeredKeyboardHost(
              controller: controller,
              theme: KeyboardThemes.materialLight,
              feedback: KeyboardFeedback.none,
              child: const SizedBox(
                height: 56,
                child: Row(
                  children: [
                    Expanded(child: LayeredKeyboardKey(definition: _a)),
                  ],
                ),
              ),
            ),
          ],
        ),
      );

      final hostScope = tester.widget<LayeredKeyboardScope>(
        find.descendant(
          of: find.byType(LayeredKeyboardHost),
          matching: find.byType(LayeredKeyboardScope),
        ),
      );
      expect(hostScope.pressedKeys, same(controller.pressedKeys));

      // Pressing the key in the grid also marks the standalone key.
      final gesture = await tester.startGesture(
        tester.getCenter(find.text('a').first),
      );
      await tester.pump();

      final standalone = tester.widget<KeyGestureHandler>(
        find.descendant(
          of: find.byType(LayeredKeyboardHost),
          matching: find.byType(KeyGestureHandler),
        ),
      );
      expect(standalone.isPressedOverride, isTrue);

      await gesture.up();
      await tester.pumpAndSettle();
      expect(controller.pressedKeys.value, isEmpty);
    });
  });
}
