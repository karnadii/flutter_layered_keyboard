import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/src/controller/keyboard_runtime.dart';

void main() {
  group('momentary layer stacking (controller)', () {
    test(
      'two equal-but-distinct keys with same layer name both must release',
      () {
        final controller = LayeredKeyboardController(
          keymap: UsEnKeymap.standard,
        );
        addTearDown(controller.dispose);

        // Non-const so the two instances are distinct objects (!identical)
        // while still being == (same action + label).
        // ignore: prefer_const_constructors
        final keyA = KeyBinding(
          action: const KeyboardAction.layerMomentary('symbols'),
          label: '?123',
        );
        // ignore: prefer_const_constructors
        final keyB = KeyBinding(
          action: const KeyboardAction.layerMomentary('symbols'),
          label: '?123',
        );
        expect(identical(keyA, keyB), isFalse);
        expect(keyA, equals(keyB));

        KeyboardRuntime.of(controller).pressBinding(keyA);
        expect(controller.currentLayerName, 'symbols');
        expect(KeyboardRuntime.of(controller).heldMomentaryKeys.length, 1);

        KeyboardRuntime.of(controller).pressBinding(keyB);
        expect(controller.currentLayerName, 'symbols');
        expect(KeyboardRuntime.of(controller).heldMomentaryKeys.length, 2);

        // Releasing one must keep the layer active.
        KeyboardRuntime.of(controller).releaseBinding(keyA);
        expect(controller.currentLayerName, 'symbols');
        expect(KeyboardRuntime.of(controller).heldMomentaryKeys.length, 1);

        // Both releases return to default.
        KeyboardRuntime.of(controller).releaseBinding(keyB);
        expect(controller.currentLayerName, 'default');
        expect(KeyboardRuntime.of(controller).heldMomentaryKeys, isEmpty);
      },
    );

    test('out-of-order release reverts to remaining top', () {
      final controller = LayeredKeyboardController(keymap: UsEnKeymap.standard);
      addTearDown(controller.dispose);

      const symKey = KeyBinding(
        action: KeyboardAction.layerMomentary('symbols'),
        label: '?123',
      );
      const altKey = KeyBinding(
        action: KeyboardAction.layerMomentary('symbolsAlt'),
        label: '=\\<',
      );

      KeyboardRuntime.of(controller).pressBinding(symKey);
      expect(controller.currentLayerName, 'symbols');

      KeyboardRuntime.of(controller).pressBinding(altKey);
      expect(controller.currentLayerName, 'symbolsAlt');

      // Release the bottom (out of order) — top stays.
      KeyboardRuntime.of(controller).releaseBinding(symKey);
      expect(controller.currentLayerName, 'symbolsAlt');

      KeyboardRuntime.of(controller).releaseBinding(altKey);
      expect(controller.currentLayerName, 'default');
    });
  });

  group('shift behavior (controller)', () {
    test(
      'long-press shift enters caps lock, char keeps caps, next tap clears',
      () async {
        final controller = LayeredKeyboardController(
          keymap: UsEnKeymap.standard,
          // Short duration keeps the test fast but still exercises the
          // real timer path.
          shiftLongPressDuration: const Duration(milliseconds: 50),
        );
        addTearDown(controller.dispose);

        const shiftKey = KeyBinding(action: KeyboardAction.shift(), label: '⇧');
        const charKey = KeyBinding(
          action: KeyboardAction.character('a'),
          label: 'a',
        );

        KeyboardRuntime.of(controller).pressBinding(shiftKey);
        await Future<void>.delayed(const Duration(milliseconds: 120));
        expect(controller.isCapsLocked, isTrue);

        // A long-press release is keyUp only; it consumes the flag so the
        // next distinct tap toggles caps off rather than being swallowed.
        KeyboardRuntime.of(controller).releaseBinding(shiftKey);
        expect(controller.isCapsLocked, isTrue);

        // Typing a character must not clear caps lock.
        KeyboardRuntime.of(controller).tapBinding(charKey);
        expect(controller.isCapsLocked, isTrue);

        // Next distinct shift tap clears caps.
        KeyboardRuntime.of(controller).tapBinding(shiftKey);
        expect(controller.isCapsLocked, isFalse);
        expect(controller.isShifted, isFalse);
      },
    );

    test('rapid shift double-tap toggles caps lock', () {
      final controller = LayeredKeyboardController(keymap: UsEnKeymap.standard);
      addTearDown(controller.dispose);

      const shiftKey = KeyBinding(action: KeyboardAction.shift(), label: '⇧');

      KeyboardRuntime.of(controller).tapBinding(shiftKey);
      expect(controller.isShifted, isTrue);

      // Immediate second tap is within shiftDoubleTapTimeout (300ms).
      KeyboardRuntime.of(controller).tapBinding(shiftKey);
      expect(controller.isCapsLocked, isTrue);
      expect(controller.isShifted, isFalse);

      KeyboardRuntime.of(controller).tapBinding(shiftKey);
      expect(controller.isCapsLocked, isFalse);
      expect(controller.isShifted, isFalse);
    });

    test(
      'hold shift via pressKey then tap char keeps caps (caps path)',
      () async {
        final controller = LayeredKeyboardController(
          keymap: UsEnKeymap.standard,
          shiftLongPressDuration: const Duration(milliseconds: 50),
        );
        addTearDown(controller.dispose);

        const shiftKey = KeyBinding(action: KeyboardAction.shift(), label: '⇧');
        const charKey = KeyBinding(
          action: KeyboardAction.character('b'),
          label: 'b',
        );

        KeyboardRuntime.of(controller).pressBinding(shiftKey);
        await Future<void>.delayed(const Duration(milliseconds: 120));
        KeyboardRuntime.of(
          controller,
        ).releaseBinding(shiftKey); // release consumes the long-press flag
        expect(controller.isCapsLocked, isTrue);

        final events = <LayeredKeyboardEvent>[];
        controller.addKeyEventListener(events.add);
        KeyboardRuntime.of(controller).tapBinding(charKey);
        expect(events.last.character, 'B');
        expect(controller.isCapsLocked, isTrue);
      },
    );
  });

  group('rapid typing (widget)', () {
    Future<LayeredKeyboardController> pumpKeyboard(
      WidgetTester tester,
      List<LayeredKeyboardEvent> events,
    ) async {
      final controller = LayeredKeyboardController(
        keymap: UsEnKeymap.standard,
        onKeyEvent: events.add,
      );
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LayeredKeyboard(
              controller: controller,
              feedback: KeyboardFeedback.none,
              behavior: const KeyboardBehavior(showPressPopups: false),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return controller;
    }

    testWidgets('tap 10 character keys quickly emits 10 keyTap events', (
      tester,
    ) async {
      final events = <LayeredKeyboardEvent>[];
      await pumpKeyboard(tester, events);

      const keys = ['q', 'w', 'e', 'r', 't', 'y', 'u', 'i', 'o', 'p'];
      for (final k in keys) {
        await tester.tap(find.text(k));
        await tester.pump();
      }
      await tester.pumpAndSettle();

      final taps = events.where(
        (e) => e.type == LayeredKeyboardEventType.keyTap,
      );
      expect(taps.length, keys.length);
    });

    testWidgets('simultaneous presses released in reverse order', (
      tester,
    ) async {
      final events = <LayeredKeyboardEvent>[];
      final controller = await pumpKeyboard(tester, events);

      await tester.pumpAndSettle();
      final centerA = tester.getCenter(find.text('a'));
      final centerB = tester.getCenter(find.text('s'));

      final gestureA = await tester.startGesture(centerA);
      await tester.pump();
      final gestureB = await tester.startGesture(centerB);
      await tester.pump();

      // Release in reverse order.
      await gestureB.up();
      await tester.pump();
      await gestureA.up();
      await tester.pump();
      await tester.pumpAndSettle();

      final keyUps = events.where(
        (e) => e.type == LayeredKeyboardEventType.keyUp,
      );
      expect(keyUps.length, 2);

      // No pressed keys should remain stuck in the scope.
      final scope = tester.widget<LayeredKeyboardScope>(
        find.byType(LayeredKeyboardScope).first,
      );
      // Pressed state is a listenable.
      expect(scope.pressedKeys!.value, isEmpty);

      expect(controller.currentLayerName, 'default');
    });
  });

  group('same-key multi-touch ownership', () {
    testWidgets('a second finger on a normal key does not swallow the first '
        'finger tap', (tester) async {
      final events = <LayeredKeyboardEvent>[];
      final controller = LayeredKeyboardController(
        keymap: KeyboardKeymap(
          name: 'plain-key',
          defaultLayerName: 'default',
          layers: [
            KeyboardLayer.rows('default', [
              [
                const KeyBinding(
                  action: KeyboardAction.character('a'),
                  label: 'a',
                ),
              ],
            ]),
          ],
        ),
        onKeyEvent: events.add,
      );
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LayeredKeyboard(
              controller: controller,
              feedback: KeyboardFeedback.none,
              behavior: const KeyboardBehavior(showPressPopups: false),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final center = tester.getCenter(find.text('a'));
      final first = await tester.startGesture(center);
      await tester.pump(const Duration(milliseconds: 16));
      final second = await tester.startGesture(center);
      await tester.pump(const Duration(milliseconds: 16));

      await second.up();
      await tester.pump(const Duration(milliseconds: 16));
      await first.up();
      await tester.pumpAndSettle();

      final keyUps = events
          .where((e) => e.type == LayeredKeyboardEventType.keyUp)
          .toList();
      final keyTaps = events
          .where((e) => e.type == LayeredKeyboardEventType.keyTap)
          .toList();
      expect(
        events.where((e) => e.type == LayeredKeyboardEventType.keyDown),
        hasLength(1),
        reason: 'no duplicate keyDown',
      );
      expect(keyUps, hasLength(1), reason: 'no duplicate keyUp');
      expect(keyTaps, hasLength(1), reason: 'the first finger completed a tap');
      expect((keyTaps.single.key.action as CharacterAction).value, 'a');
    });
  });

  group('spacebar multi-touch', () {
    testWidgets('second finger on space with trackpad disabled keeps the '
        'first finger tap', (tester) async {
      final events = <LayeredKeyboardEvent>[];
      final controller = LayeredKeyboardController(
        keymap: KeyboardKeymap(
          name: 'space-no-trackpad',
          defaultLayerName: 'default',
          layers: [
            KeyboardLayer.rows('default', [
              [
                const KeyBinding(
                  action: KeyboardAction.space(),
                  label: 'Space',
                ),
              ],
            ]),
          ],
        ),
        onKeyEvent: events.add,
      );
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LayeredKeyboard(
              controller: controller,
              feedback: KeyboardFeedback.none,
              behavior: const KeyboardBehavior(
                showPressPopups: false,
                enableSpacebarTrackpad: false,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final center = tester.getCenter(find.text('Space'));
      final first = await tester.startGesture(center);
      await tester.pump(const Duration(milliseconds: 16));
      final second = await tester.startGesture(center);
      await tester.pump(const Duration(milliseconds: 16));
      await second.up();
      await tester.pump(const Duration(milliseconds: 16));
      await first.up();
      await tester.pumpAndSettle();

      expect(
        events
            .where(
              (e) =>
                  e.type == LayeredKeyboardEventType.keyTap &&
                  e.key.action is SpaceAction,
            )
            .toList(),
        hasLength(1),
        reason: 'a legitimate space tap must survive a second finger',
      );
      expect(
        events.where((e) => e.type == LayeredKeyboardEventType.keyDown),
        hasLength(1),
      );
      expect(
        events.where((e) => e.type == LayeredKeyboardEventType.keyUp),
        hasLength(1),
      );
    });

    testWidgets('a second finger must not corrupt the spacebar anchor', (
      tester,
    ) async {
      final events = <LayeredKeyboardEvent>[];
      final controller = LayeredKeyboardController(
        keymap: KeyboardKeymap(
          name: 'space-multi',
          defaultLayerName: 'default',
          layers: [
            KeyboardLayer.rows('default', [
              [
                const KeyBinding(
                  action: KeyboardAction.space(),
                  label: 'Space',
                ),
              ],
            ]),
          ],
        ),
        onKeyEvent: events.add,
      );
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LayeredKeyboard(
              controller: controller,
              feedback: KeyboardFeedback.none,
              behavior: const KeyboardBehavior(showPressPopups: false),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final center = tester.getCenter(find.text('Space'));
      final first = await tester.startGesture(center.translate(-30, 0));
      await tester.pump();
      // The second finger lands on the same key on the opposite side.
      final second = await tester.startGesture(center.translate(30, 0));
      await tester.pump();

      // A tiny move of the first finger must be measured from its own touch
      // point, not from the second finger's anchor.
      await first.moveBy(const Offset(4, 0));
      await tester.pump();
      await first.moveBy(const Offset(4, 0));
      await tester.pump();

      await first.up();
      await second.up();
      await tester.pumpAndSettle();

      final taps = events
          .where((e) => e.type == LayeredKeyboardEventType.keyTap)
          .toList();
      expect(
        taps.where(
          (e) =>
              e.key.action is ArrowLeftAction ||
              e.key.action is ArrowRightAction,
        ),
        isEmpty,
        reason: 'no arrow jump from an 8 px total move',
      );
      expect(
        taps.where((e) => e.key.action is SpaceAction),
        isEmpty,
        reason: 'no phantom space tap from a multi-touch key',
      );
      expect(
        events.where((e) => e.type == LayeredKeyboardEventType.keyDown),
        hasLength(1),
        reason: 'the second finger must not restart the press',
      );
      expect(
        events.where((e) => e.type == LayeredKeyboardEventType.keyUp),
        hasLength(1),
      );
    });
  });

  group('shared controller (two mounted keyboards)', () {
    testWidgets(
      'a keyboard must not emit keyUp for a press owned by another keyboard',
      (tester) async {
        final events = <LayeredKeyboardEvent>[];
        final controller = LayeredKeyboardController(
          keymap: KeyboardKeymap(
            name: 'shared',
            defaultLayerName: 'default',
            layers: [
              KeyboardLayer.rows('default', [
                [
                  const KeyBinding(
                    action: KeyboardAction.character('a'),
                    label: 'a',
                  ),
                ],
              ]),
            ],
          ),
          onKeyEvent: events.add,
        );
        addTearDown(controller.dispose);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Column(
                children: [
                  Expanded(
                    child: LayeredKeyboard(
                      controller: controller,
                      feedback: KeyboardFeedback.none,
                      behavior: const KeyboardBehavior(showPressPopups: false),
                    ),
                  ),
                  Expanded(
                    child: LayeredKeyboard(
                      controller: controller,
                      feedback: KeyboardFeedback.none,
                      behavior: const KeyboardBehavior(showPressPopups: false),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('a'), findsNWidgets(2));

        // Press and release on the first keyboard only.
        final gesture = await tester.startGesture(
          tester.getCenter(find.text('a').first),
        );
        await tester.pump();
        await gesture.up();
        await tester.pumpAndSettle();

        final keyUps = events
            .where((e) => e.type == LayeredKeyboardEventType.keyUp)
            .toList();
        expect(
          keyUps,
          hasLength(1),
          reason: 'the second keyboard must not duplicate the keyUp event',
        );
      },
    );
  });

  group('shared controller teardown while a layer is held', () {
    const momentary = KeyBinding(
      action: KeyboardAction.layerMomentary('symbols'),
      label: '?123',
    );
    const one = KeyBinding(action: KeyboardAction.character('1'), label: '1');

    KeyboardKeymap keymap() => KeyboardKeymap(
      name: 'shared-hold',
      defaultLayerName: 'default',
      layers: [
        KeyboardLayer.rows('default', [
          [momentary],
        ]),
        KeyboardLayer.rows('symbols', [
          [one],
        ]),
      ],
    );

    Widget twoKeyboards(
      LayeredKeyboardController first,
      LayeredKeyboardController second,
    ) {
      return MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              Expanded(
                child: LayeredKeyboard(
                  key: const ValueKey('vk-a'),
                  controller: first,
                  feedback: KeyboardFeedback.none,
                  behavior: const KeyboardBehavior(showPressPopups: false),
                ),
              ),
              Expanded(
                child: LayeredKeyboard(
                  key: const ValueKey('vk-b'),
                  controller: second,
                  feedback: KeyboardFeedback.none,
                  behavior: const KeyboardBehavior(showPressPopups: false),
                ),
              ),
            ],
          ),
        ),
      );
    }

    testWidgets('removing one of two keyboards releases the held layer '
        'without notifying its sibling during teardown', (tester) async {
      final controller = LayeredKeyboardController(keymap: keymap());
      addTearDown(controller.dispose);
      await tester.pumpWidget(twoKeyboards(controller, controller));
      await tester.pumpAndSettle();
      expect(find.text('?123'), findsNWidgets(2));
      final stateBefore = tester.state<State<LayeredKeyboard>>(
        find.byKey(const ValueKey('vk-b')),
      );

      final gesture = await tester.startGesture(
        tester.getCenter(find.text('?123').first),
      );
      await tester.pump(const Duration(milliseconds: 16));
      expect(controller.currentLayerName, 'symbols');

      // Remove only keyboard A; keep B at the same position in the same Column
      // so its State is genuinely preserved. It must follow the controller
      // back to `default` once the deferred release lands.
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                const Expanded(child: SizedBox.shrink()),
                Expanded(
                  child: LayeredKeyboard(
                    key: const ValueKey('vk-b'),
                    controller: controller,
                    feedback: KeyboardFeedback.none,
                    behavior: const KeyboardBehavior(showPressPopups: false),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(controller.currentLayerName, 'default');
      expect(KeyboardRuntime.of(controller).heldMomentaryKeys, isEmpty);
      expect(find.text('?123'), findsOneWidget);
      expect(find.text('1'), findsNothing);
      final stateAfter = tester.state<State<LayeredKeyboard>>(
        find.byKey(const ValueKey('vk-b')),
      );
      expect(
        identical(stateBefore, stateAfter),
        isTrue,
        reason: 'keyboard B must keep its State across A removal',
      );

      await gesture.up();
      await tester.pumpAndSettle();
    });

    testWidgets(
      'removing both keyboards while a layer is held does not throw',
      (tester) async {
        final controller = LayeredKeyboardController(keymap: keymap());
        addTearDown(controller.dispose);
        await tester.pumpWidget(twoKeyboards(controller, controller));
        await tester.pumpAndSettle();

        final gesture = await tester.startGesture(
          tester.getCenter(find.text('?123').first),
        );
        await tester.pump(const Duration(milliseconds: 16));
        expect(KeyboardRuntime.of(controller).heldMomentaryKeys, hasLength(1));

        await tester.pumpWidget(const MaterialApp(home: SizedBox.shrink()));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(controller.currentLayerName, 'default');
        expect(KeyboardRuntime.of(controller).heldMomentaryKeys, isEmpty);

        await gesture.up();
        await tester.pumpAndSettle();
      },
    );

    testWidgets('swapping only keyboard A controller leaves the sibling '
        'consistent', (tester) async {
      final oldEvents = <LayeredKeyboardEvent>[];
      final replacementEvents = <LayeredKeyboardEvent>[];
      final old = LayeredKeyboardController(
        keymap: keymap(),
        onKeyEvent: oldEvents.add,
      );
      final replacement = LayeredKeyboardController(
        keymap: keymap(),
        onKeyEvent: replacementEvents.add,
      );
      addTearDown(old.dispose);
      addTearDown(replacement.dispose);
      await tester.pumpWidget(twoKeyboards(old, old));
      await tester.pumpAndSettle();

      final gesture = await tester.startGesture(
        tester.getCenter(find.text('?123').first),
      );
      await tester.pump(const Duration(milliseconds: 16));
      expect(old.currentLayerName, 'symbols');

      // Only A changes controller; B still listens to `old`.
      await tester.pumpWidget(twoKeyboards(replacement, old));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(old.currentLayerName, 'default');
      expect(KeyboardRuntime.of(old).heldMomentaryKeys, isEmpty);
      expect(replacement.currentLayerName, 'default');
      expect(KeyboardRuntime.of(replacement).heldMomentaryKeys, isEmpty);
      expect(
        oldEvents.where((e) => e.type == LayeredKeyboardEventType.keyUp),
        hasLength(1),
        reason: 'the old controller owns exactly one release',
      );
      expect(
        replacementEvents.where(
          (e) => e.type == LayeredKeyboardEventType.keyUp,
        ),
        isEmpty,
        reason: 'the replacement controller did not own the press',
      );
      // Both keyboards render their base layer.
      expect(find.text('?123'), findsNWidgets(2));

      await gesture.up();
      await tester.pumpAndSettle();
    });
  });
}
