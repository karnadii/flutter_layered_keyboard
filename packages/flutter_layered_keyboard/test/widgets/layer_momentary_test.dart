import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/src/controller/keyboard_runtime.dart';

/// A `LayerMomentaryAction` key must keep its
/// target layer active only while the pointer is down. Releasing must return
/// to the base layer, must not emit a phantom `keyTap` for whichever
/// definition now occupies the reused widget position, and must clear the
/// held-key stack.
///
/// The short-tap cases deliberately use a short pump after pointer down so the
/// `TapGestureRecognizer` wins the arena; `pumpAndSettle()` would advance the
/// fake clock past the long-press threshold and hide the tap path entirely.
void main() {
  const momentary = KeyBinding(
    action: KeyboardAction.layerMomentary('symbols'),
    label: '?123',
  );
  const one = KeyBinding(action: KeyboardAction.character('1'), label: '1');

  Future<LayeredKeyboardController> pumpKeyboard(
    WidgetTester tester,
    LayeredKeyboardController controller,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: LayeredKeyboard(
            controller: controller,
            feedback: KeyboardFeedback.none,
            showPressPopups: false,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return controller;
  }

  bool isChar(KeyBinding key, String value) =>
      key.action is CharacterAction &&
      (key.action as CharacterAction).value == value;

  int count(List<LayeredKeyboardEvent> events, LayeredKeyboardEventType type) =>
      events.where((e) => e.type == type).length;

  KeyboardKeymap twoLayerKeymap() => KeyboardKeymap(
    name: 'two-layer',
    defaultLayerName: 'default',
    layers: {
      'default': KeyboardLayer.rows('default', [
        [momentary],
      ]),
      'symbols': KeyboardLayer.rows('symbols', [
        [one],
      ]),
    },
  );

  /// Performs a genuine short tap with an explicit hold duration.
  Future<void> shortTap(
    WidgetTester tester, {
    required Finder finder,
    required Duration hold,
  }) async {
    final gesture = await tester.startGesture(tester.getCenter(finder));
    await tester.pump(hold);
    await gesture.up();
    // The tap recognizer fires onTap after the Listener's onPointerUp.
    await tester.pump();
    await tester.pumpAndSettle();
  }

  for (final hold in <Duration>[
    const Duration(milliseconds: 16),
    const Duration(milliseconds: 150),
  ]) {
    testWidgets(
      'short tap (${hold.inMilliseconds}ms) returns to default with no '
      'phantom keyTap when the target layer reuses (0,0)',
      (tester) async {
        final events = <LayeredKeyboardEvent>[];
        final controller = LayeredKeyboardController(
          keymap: twoLayerKeymap(),
          onKeyEvent: events.add,
        );
        addTearDown(controller.dispose);
        await pumpKeyboard(tester, controller);

        await shortTap(tester, finder: find.text('?123'), hold: hold);

        expect(controller.currentLayerName, 'default');
        expect(KeyboardRuntime.of(controller).heldMomentaryKeys, isEmpty);

        expect(count(events, LayeredKeyboardEventType.keyDown), 1);
        expect(count(events, LayeredKeyboardEventType.keyUp), 1);
        expect(
          count(events, LayeredKeyboardEventType.keyTap),
          0,
          reason:
              'a layer change must not deliver a tap for the definition that '
              'now occupies the reused widget position',
        );
        expect(
          events
              .where((e) => e.type == LayeredKeyboardEventType.keyUp)
              .single
              .key
              .action,
          isA<LayerMomentaryAction>(),
        );
      },
    );
  }

  testWidgets('tap() on a momentary key emits no new-layer tap', (
    tester,
  ) async {
    final events = <LayeredKeyboardEvent>[];
    final controller = LayeredKeyboardController(
      keymap: twoLayerKeymap(),
      onKeyEvent: events.add,
    );
    addTearDown(controller.dispose);
    await pumpKeyboard(tester, controller);

    // tap() presses and releases within one frame, so the layer-change
    // rebuild may land after the pointer is already up.
    await tester.tap(find.text('?123'));
    await tester.pumpAndSettle();

    expect(controller.currentLayerName, 'default');
    expect(KeyboardRuntime.of(controller).heldMomentaryKeys, isEmpty);
    expect(count(events, LayeredKeyboardEventType.keyDown), 1);
    expect(count(events, LayeredKeyboardEventType.keyUp), 1);
    expect(
      events.where(
        (e) =>
            e.type == LayeredKeyboardEventType.keyTap &&
            e.key.action is CharacterAction,
      ),
      isEmpty,
      reason: 'no tap may name the definition from the target layer',
    );
  });

  testWidgets(
    'holding and releasing a momentary key emits exactly one keyUp and no '
    'tap for the new layer key',
    (tester) async {
      final events = <LayeredKeyboardEvent>[];
      final controller = LayeredKeyboardController(
        keymap: twoLayerKeymap(),
        onKeyEvent: events.add,
      );
      addTearDown(controller.dispose);
      await pumpKeyboard(tester, controller);

      final gesture = await tester.startGesture(
        tester.getCenter(find.text('?123')),
      );
      await tester.pump(const Duration(milliseconds: 150));
      expect(controller.currentLayerName, 'symbols');
      expect(KeyboardRuntime.of(controller).heldMomentaryKeys, hasLength(1));

      await gesture.up();
      await tester.pumpAndSettle();

      expect(controller.currentLayerName, 'default');
      expect(KeyboardRuntime.of(controller).heldMomentaryKeys, isEmpty);
      expect(count(events, LayeredKeyboardEventType.keyDown), 1);
      expect(count(events, LayeredKeyboardEventType.keyUp), 1);
      expect(count(events, LayeredKeyboardEventType.keyTap), 0);
      expect(
        events
            .where((e) => e.type == LayeredKeyboardEventType.keyUp)
            .single
            .key
            .action,
        isA<LayerMomentaryAction>(),
      );
    },
  );

  testWidgets(
    'releasing a momentary key returns to default when the target layer '
    'has fewer rows and unmounts the pressed key',
    (tester) async {
      final events = <LayeredKeyboardEvent>[];
      final controller = LayeredKeyboardController(
        keymap: KeyboardKeymap(
          name: 'fewer-rows',
          defaultLayerName: 'default',
          layers: {
            'default': KeyboardLayer.rows('default', [
              [
                const KeyBinding(
                  action: KeyboardAction.character('q'),
                  label: 'q',
                ),
              ],
              [momentary],
            ]),
            // Only one row: the widget in row 1 is unmounted on switch.
            'symbols': KeyboardLayer.rows('symbols', [
              [one],
            ]),
          },
        ),
        onKeyEvent: events.add,
      );
      addTearDown(controller.dispose);
      await pumpKeyboard(tester, controller);

      final gesture = await tester.startGesture(
        tester.getCenter(find.text('?123')),
      );
      await tester.pumpAndSettle();
      expect(controller.currentLayerName, 'symbols');
      expect(KeyboardRuntime.of(controller).heldMomentaryKeys, hasLength(1));
      expect(find.text('?123'), findsNothing);

      await gesture.up();
      await tester.pumpAndSettle();

      expect(controller.currentLayerName, 'default');
      expect(KeyboardRuntime.of(controller).heldMomentaryKeys, isEmpty);
      expect(count(events, LayeredKeyboardEventType.keyDown), 1);
      expect(count(events, LayeredKeyboardEventType.keyUp), 1);
      expect(count(events, LayeredKeyboardEventType.keyTap), 0);
      expect(
        events
            .where((e) => e.type == LayeredKeyboardEventType.keyUp)
            .single
            .key
            .action,
        isA<LayerMomentaryAction>(),
      );
      expect(
        events.where(
          (e) => e.type == LayeredKeyboardEventType.keyUp && isChar(e.key, '1'),
        ),
        isEmpty,
        reason: 'no release may name the target-layer key',
      );
      expect(find.text('1'), findsNothing);
      expect(find.text('?123'), findsOneWidget);
    },
  );

  testWidgets('cancelling a momentary hold returns to default', (tester) async {
    final events = <LayeredKeyboardEvent>[];
    final controller = LayeredKeyboardController(
      keymap: twoLayerKeymap(),
      onKeyEvent: events.add,
    );
    addTearDown(controller.dispose);
    await pumpKeyboard(tester, controller);

    final gesture = await tester.startGesture(
      tester.getCenter(find.text('?123')),
    );
    await tester.pumpAndSettle();
    expect(controller.currentLayerName, 'symbols');

    await gesture.cancel();
    await tester.pumpAndSettle();

    expect(controller.currentLayerName, 'default');
    expect(KeyboardRuntime.of(controller).heldMomentaryKeys, isEmpty);
    expect(count(events, LayeredKeyboardEventType.keyUp), 1);
  });

  // Both pointers must go down before the layer-change rebuild so this is a
  // genuine "two fingers on the same momentary key" case, not the
  // target-layer case covered in layer_switch_hold_test.dart.
  for (final firstLiftsFirst in [true, false]) {
    final order = firstLiftsFirst ? 'first' : 'second';
    testWidgets('two fingers on the same momentary key hold the layer until '
        'the last lifts ($order lifted first)', (tester) async {
      final events = <LayeredKeyboardEvent>[];
      final controller = LayeredKeyboardController(
        keymap: twoLayerKeymap(),
        onKeyEvent: events.add,
      );
      addTearDown(controller.dispose);
      await pumpKeyboard(tester, controller);

      final center = tester.getCenter(find.text('?123'));
      final first = await tester.startGesture(center);
      final second = await tester.startGesture(center);
      // No pump between the downs: the widget definition is still the
      // momentary key when the second pointer arrives.
      await tester.pump(const Duration(milliseconds: 16));
      expect(controller.currentLayerName, 'symbols');
      expect(count(events, LayeredKeyboardEventType.keyDown), 1);

      final early = firstLiftsFirst ? first : second;
      final late = firstLiftsFirst ? second : first;
      await early.up();
      await tester.pump(const Duration(milliseconds: 16));
      expect(
        controller.currentLayerName,
        'symbols',
        reason: 'one finger still holds the momentary layer',
      );
      expect(count(events, LayeredKeyboardEventType.keyUp), 0);

      await late.up();
      await tester.pumpAndSettle();

      expect(controller.currentLayerName, 'default');
      expect(KeyboardRuntime.of(controller).heldMomentaryKeys, isEmpty);
      expect(count(events, LayeredKeyboardEventType.keyDown), 1);
      expect(count(events, LayeredKeyboardEventType.keyUp), 1);
      expect(count(events, LayeredKeyboardEventType.keyTap), 0);
    });
  }

  // The target layer's key at the reused position is itself momentary. The
  // second finger never emitted a keyDown for it, so no keyUp may be emitted
  // for it either — that would leave the controller's momentary stack empty
  // while the widget believes a second hold is still active.
  const backToDefault = KeyBinding(
    action: KeyboardAction.layerMomentary('default'),
    label: 'ABC',
  );

  KeyboardKeymap nestedKeymap() => KeyboardKeymap(
    name: 'nested',
    defaultLayerName: 'default',
    layers: {
      'default': KeyboardLayer.rows('default', [
        [momentary],
      ]),
      'symbols': KeyboardLayer.rows('symbols', [
        [backToDefault],
      ]),
    },
  );

  for (final firstLiftsFirst in [true, false]) {
    final order = firstLiftsFirst ? 'first' : 'second';
    testWidgets('nested momentary target key gets no phantom keyUp ($order '
        'lifted first)', (tester) async {
      final events = <LayeredKeyboardEvent>[];
      final controller = LayeredKeyboardController(
        keymap: nestedKeymap(),
        onKeyEvent: events.add,
      );
      addTearDown(controller.dispose);
      await pumpKeyboard(tester, controller);

      final center = tester.getCenter(find.text('?123'));
      final first = await tester.startGesture(center);
      await tester.pump(const Duration(milliseconds: 16));
      expect(controller.currentLayerName, 'symbols');
      expect(find.text('ABC'), findsOneWidget);

      final second = await tester.startGesture(center);
      await tester.pump(const Duration(milliseconds: 16));
      expect(count(events, LayeredKeyboardEventType.keyDown), 1);

      if (firstLiftsFirst) {
        await first.up();
        await tester.pumpAndSettle();
        expect(controller.currentLayerName, 'default');
        expect(KeyboardRuntime.of(controller).heldMomentaryKeys, isEmpty);
        final eventCount = events.length;
        await second.up();
        await tester.pumpAndSettle();
        expect(events.length, eventCount, reason: 'second lift adds no events');
      } else {
        // The second finger never owned a press, so lifting it first is a
        // no-op; only the first finger's release unwinds the layer.
        final eventCount = events.length;
        await second.up();
        await tester.pumpAndSettle();
        expect(events.length, eventCount, reason: 'second lift adds no events');
        expect(controller.currentLayerName, 'symbols');

        await first.up();
        await tester.pumpAndSettle();
        expect(controller.currentLayerName, 'default');
        expect(KeyboardRuntime.of(controller).heldMomentaryKeys, isEmpty);
      }

      final keyUps = events
          .where((e) => e.type == LayeredKeyboardEventType.keyUp)
          .toList();
      expect(keyUps, hasLength(1));
      expect(keyUps.single.key.label, '?123');
      for (final type in [
        LayeredKeyboardEventType.keyDown,
        LayeredKeyboardEventType.keyUp,
        LayeredKeyboardEventType.keyTap,
      ]) {
        expect(
          events.where((e) => e.type == type && e.key.label == 'ABC'),
          isEmpty,
          reason: 'no $type for the nested target-layer key',
        );
      }
      expect(controller.currentLayerName, 'default');
    });
  }

  testWidgets('disposing while a momentary key is held does not throw', (
    tester,
  ) async {
    final controller = LayeredKeyboardController(keymap: twoLayerKeymap());
    addTearDown(controller.dispose);
    await pumpKeyboard(tester, controller);

    final gesture = await tester.startGesture(
      tester.getCenter(find.text('?123')),
    );
    await tester.pump(const Duration(milliseconds: 16));
    expect(KeyboardRuntime.of(controller).heldMomentaryKeys, hasLength(1));

    await tester.pumpWidget(const MaterialApp(home: SizedBox.shrink()));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(controller.currentLayerName, 'default');
    expect(KeyboardRuntime.of(controller).heldMomentaryKeys, isEmpty);

    // Clean up the still-active gesture after the keyboard is gone.
    await gesture.up();
    await tester.pumpAndSettle();
  });
}
