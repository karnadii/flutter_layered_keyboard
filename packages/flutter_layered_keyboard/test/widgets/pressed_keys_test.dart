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

      expect(controller.pressedBindings.value, isEmpty);
      expect(
        () => controller.pressedBindings.value.add(_a),
        throwsUnsupportedError,
      );
      expect(controller.pressedBindings.value, isEmpty);
    });

    test('a key stays until every press of it is released', () {
      final controller = LayeredKeyboardController(
        keymap: keymapOf(const [
          [_a],
        ]),
      );
      addTearDown(controller.dispose);
      final seen = <Set<KeyBinding>>[];
      controller.pressedBindings.addListener(
        () => seen.add(controller.pressedBindings.value),
      );

      KeyboardRuntime.of(controller).pressBinding(_a);
      KeyboardRuntime.of(controller).pressBinding(_a);
      expect(controller.pressedBindings.value, {_a});

      KeyboardRuntime.of(controller).releaseBinding(_a);
      expect(controller.pressedBindings.value, {
        _a,
      }, reason: 'one press of the same key is still down');

      KeyboardRuntime.of(controller).releaseBinding(_a);
      expect(controller.pressedBindings.value, isEmpty);

      // A release without a press changes nothing.
      KeyboardRuntime.of(controller).releaseBinding(_a);
      expect(controller.pressedBindings.value, isEmpty);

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
      expect(controller.pressedBindings.value, {_a});

      controller.dispose();

      expect(controller.pressedBindings.value, isEmpty);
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
      expect(harness.controller.pressedBindings.value, {_a});

      await gesture.cancel();
      await tester.pumpAndSettle();

      expect(harness.controller.pressedBindings.value, isEmpty);
    });

    testWidgets('sliding off the key removes it', (tester) async {
      final harness = await pumpRows(tester, const [
        [_a, _b],
      ]);
      final gesture = await tester.startGesture(
        tester.getCenter(find.text('a')),
      );
      await tester.pump();
      expect(harness.controller.pressedBindings.value, {_a});

      await gesture.moveBy(const Offset(0, -200));
      await tester.pumpAndSettle();

      expect(harness.controller.pressedBindings.value, isEmpty);
      await gesture.up();
      await tester.pumpAndSettle();
    });

    testWidgets('a layer change keeps the press until the lift', (
      tester,
    ) async {
      final harness = await pumpKeymap(
        tester,
        Keymap(
          name: 'two',
          defaultLayerName: 'first',
          layers: [
            KeyboardLayer.rows('first', [
              [_a],
            ]),
            KeyboardLayer.rows('second', [
              [_at],
            ]),
          ],
        ),
      );
      final gesture = await tester.startGesture(
        tester.getCenter(find.text('a')),
      );
      await tester.pump();

      harness.controller.switchLayer('second');
      await tester.pumpAndSettle();
      expect(harness.controller.pressedBindings.value, {
        _a,
      }, reason: 'the press keeps the key it started on');

      await gesture.up();
      await tester.pumpAndSettle();
      expect(harness.controller.pressedBindings.value, isEmpty);
    });

    testWidgets('removing the key widget keeps the press until the lift', (
      tester,
    ) async {
      final harness = await pumpKeymap(
        tester,
        Keymap(
          name: 'shrinking',
          defaultLayerName: 'tall',
          layers: [
            KeyboardLayer.rows('tall', [
              [_a],
            ]),
            KeyboardLayer.rows('short', [
              [_b],
            ]),
          ],
        ),
      );
      final gesture = await tester.startGesture(
        tester.getCenter(find.text('a')),
      );
      await tester.pump();

      harness.controller.switchLayer('short');
      await tester.pumpAndSettle();
      expect(harness.controller.pressedBindings.value, {_a});

      await gesture.up();
      await tester.pumpAndSettle();
      expect(harness.controller.pressedBindings.value, isEmpty);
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
                  behavior: const KeyboardBehavior(enableFocusNavigation: true),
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
      expect(harness.controller.pressedBindings.value, {_a});

      await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(harness.controller.pressedBindings.value, isEmpty);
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
            LayeredKeyboardOverlay(
              controller: controller,
              theme: KeyboardTheme.materialLight,
              feedback: KeyboardFeedback.none,
              child: const SizedBox(
                height: 56,
                child: Row(
                  children: [Expanded(child: LayeredKeyboardKey(binding: _a))],
                ),
              ),
            ),
          ],
        ),
      );

      final hostScope = tester.widget<LayeredKeyboardScope>(
        find.descendant(
          of: find.byType(LayeredKeyboardOverlay),
          matching: find.byType(LayeredKeyboardScope),
        ),
      );
      expect(hostScope.pressedBindings, same(controller.pressedBindings));

      // Pressing the key in the grid also marks the standalone key.
      final gesture = await tester.startGesture(
        tester.getCenter(find.text('a').first),
      );
      await tester.pump();

      final standalone = tester.widget<KeyGestureHandler>(
        find.descendant(
          of: find.byType(LayeredKeyboardOverlay),
          matching: find.byType(KeyGestureHandler),
        ),
      );
      expect(standalone.isPressedOverride, isTrue);

      await gesture.up();
      await tester.pumpAndSettle();
      expect(controller.pressedBindings.value, isEmpty);
    });

    testWidgets('keep their space bar still when the trackpad is off', (
      tester,
    ) async {
      final controller = LayeredKeyboardController(
        keymap: keymapOf(const [
          [_a],
        ]),
      );
      addTearDown(controller.dispose);
      final types = <KeyboardAction>[];
      controller.addKeyEventListener((event) {
        if (event.type == LayeredKeyboardEventType.keyTap) {
          types.add(event.effectiveAction);
        }
      });
      for (final isOn in [true, false]) {
        await pumpHosted(
          tester,
          LayeredKeyboardOverlay(
            controller: controller,
            theme: KeyboardTheme.materialLight,
            feedback: KeyboardFeedback.none,
            behavior: KeyboardBehavior(enableSpacebarTrackpad: isOn),
            child: const SizedBox(
              height: 56,
              child: Row(
                children: [
                  Expanded(
                    child: LayeredKeyboardKey(
                      binding: KeyBinding(action: KeyboardAction.space()),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
        types.clear();
        await tester.timedDrag(
          find.byType(LayeredKeyboardKey),
          const Offset(120, 0),
          const Duration(milliseconds: 200),
        );
        await tester.pumpAndSettle();
        expect(
          types.whereType<ArrowRightAction>().isNotEmpty,
          isOn,
          reason: 'trackpad on: $isOn, typed $types',
        );
      }
    });
  });
}
