import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/src/controller/keyboard_runtime.dart';

/// When a second finger switches layers while
/// a normal key is held, releasing must emit `keyUp` for the binding that
/// was pressed (`a`), never for the binding now occupying that position
/// (`@`). No phantom `keyTap` may be emitted for either binding, and `a`
/// must be unpressed when the base layer is restored.
void main() {
  const a = KeyBinding(action: KeyboardAction.character('a'), label: 'a');
  const at = KeyBinding(action: KeyboardAction.character('@'), label: '@');
  const momentary = KeyBinding(
    action: KeyboardAction.layerMomentary('symbols'),
    label: '?123',
  );
  const z = KeyBinding(action: KeyboardAction.character('z'), label: 'z');

  bool isChar(KeyBinding key, String value) =>
      key.action is CharacterAction &&
      (key.action as CharacterAction).character == value;

  int count(List<LayeredKeyboardEvent> events, LayeredKeyboardEventType type) =>
      events.where((e) => e.type == type).length;

  Keymap keymap() => Keymap(
    name: 'switch-hold',
    defaultLayerName: 'default',
    layers: [
      KeyboardLayer.rows('default', [
        [a, momentary],
      ]),
      KeyboardLayer.rows('symbols', [
        [at, z],
      ]),
    ],
  );

  Future<void> pumpKeyboard(
    WidgetTester tester, {
    required LayeredKeyboardController controller,
  }) async {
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
  }

  void expectNoPhantomTaps(List<LayeredKeyboardEvent> events) {
    final taps = events
        .where((e) => e.type == LayeredKeyboardEventType.keyTap)
        .toList();
    expect(taps, isEmpty, reason: 'no keyTap may name any binding');
    for (final value in ['a', '@', 'z']) {
      expect(
        taps.where((e) => isChar(e.binding, value)),
        isEmpty,
        reason: 'no phantom keyTap for $value',
      );
    }
  }

  testWidgets('releasing a held key after a layer switch releases the original '
      'binding, not the new layer key at the same position', (tester) async {
    final events = <LayeredKeyboardEvent>[];
    final controller = LayeredKeyboardController(
      keymap: keymap(),
      onKeyEvent: events.add,
    );
    addTearDown(controller.dispose);
    await pumpKeyboard(tester, controller: controller);

    // First finger holds `a` at (0,0).
    final fingerA = await tester.startGesture(tester.getCenter(find.text('a')));
    await tester.pump();
    expect(controller.currentLayerName, 'default');

    // Second finger presses the momentary key at (0,1), switching layers.
    final fingerLayer = await tester.startGesture(
      tester.getCenter(find.text('?123')),
    );
    await tester.pumpAndSettle();
    expect(controller.currentLayerName, 'symbols');

    // Release the first finger while `symbols` is active.
    await fingerA.up();
    await tester.pumpAndSettle();

    final keyUps = events
        .where((e) => e.type == LayeredKeyboardEventType.keyUp)
        .toList();
    expect(keyUps, hasLength(1));
    expect(
      isChar(keyUps.single.binding, 'a'),
      isTrue,
      reason: 'must release the key that was actually pressed',
    );
    expect(
      isChar(keyUps.single.binding, '@'),
      isFalse,
      reason: 'must never release the new layer key at the same position',
    );
    expectNoPhantomTaps(events);

    // Release the momentary key; the base layer returns.
    await fingerLayer.up();
    await tester.pumpAndSettle();
    expect(controller.currentLayerName, 'default');

    final allKeyUps = events
        .where((e) => e.type == LayeredKeyboardEventType.keyUp)
        .toList();
    expect(allKeyUps, hasLength(2));
    expectNoPhantomTaps(events);

    final scope = tester.widget<LayeredKeyboardScope>(
      find.byType(LayeredKeyboardScope).first,
    );
    expect(
      scope.pressedBindings!.value.any((k) => isChar(k, 'a')),
      isFalse,
      reason: 'a must be unpressed when switching back',
    );
  });

  testWidgets('releasing the layer key before the held key emits no tap for '
      'the held key or the new layer keys', (tester) async {
    final events = <LayeredKeyboardEvent>[];
    final controller = LayeredKeyboardController(
      keymap: keymap(),
      onKeyEvent: events.add,
    );
    addTearDown(controller.dispose);
    await pumpKeyboard(tester, controller: controller);

    final fingerA = await tester.startGesture(tester.getCenter(find.text('a')));
    await tester.pump(const Duration(milliseconds: 16));

    final fingerLayer = await tester.startGesture(
      tester.getCenter(find.text('?123')),
    );
    await tester.pump(const Duration(milliseconds: 16));
    expect(controller.currentLayerName, 'symbols');

    // Release the layer key first: the base layer comes back while `a` is
    // still held. The handler at (0,0) is reused twice in one press.
    await fingerLayer.up();
    await tester.pump(const Duration(milliseconds: 16));
    expect(controller.currentLayerName, 'default');

    await fingerA.up();
    await tester.pump();
    await tester.pumpAndSettle();

    final keyUps = events
        .where((e) => e.type == LayeredKeyboardEventType.keyUp)
        .toList();
    expect(keyUps, hasLength(2));
    expect(keyUps.any((e) => isChar(e.binding, 'a')), isTrue);
    expect(keyUps.any((e) => isChar(e.binding, '@')), isFalse);
    expectNoPhantomTaps(events);
  });

  testWidgets('releasing the first finger after a second joins the '
      'target-layer key emits nothing for that binding', (tester) async {
    final events = <LayeredKeyboardEvent>[];
    final controller = LayeredKeyboardController(
      keymap: keymap(),
      onKeyEvent: events.add,
    );
    addTearDown(controller.dispose);
    await pumpKeyboard(tester, controller: controller);

    final center = tester.getCenter(find.text('?123'));
    final first = await tester.startGesture(center);
    await tester.pump(const Duration(milliseconds: 16));
    expect(controller.currentLayerName, 'symbols');
    expect(find.text('@'), findsOneWidget);

    // The second finger lands on the key that the target layer placed at the
    // same position as the held momentary key.
    final second = await tester.startGesture(center);
    await tester.pump(const Duration(milliseconds: 16));
    expect(count(events, LayeredKeyboardEventType.keyDown), 1);

    await first.up();
    await tester.pumpAndSettle();

    // The second finger is on a target-layer key, not a second hold of the
    // momentary key: the layer must unwind on the first finger's release.
    expect(controller.currentLayerName, 'default');
    expect(KeyboardRuntime.of(controller).heldMomentaryKeys, isEmpty);
    final keyUps = events
        .where((e) => e.type == LayeredKeyboardEventType.keyUp)
        .toList();
    expect(keyUps, hasLength(1));
    expect(
      keyUps.single.binding.action,
      isA<LayerMomentaryAction>(),
      reason: 'exactly one keyUp for the held momentary key',
    );

    for (final type in [
      LayeredKeyboardEventType.keyUp,
      LayeredKeyboardEventType.keyTap,
      LayeredKeyboardEventType.keyDown,
    ]) {
      expect(
        events.where((e) => e.type == type && isChar(e.binding, '@')),
        isEmpty,
        reason: 'no $type for the second finger binding',
      );
      expect(
        events.where((e) => e.type == type && isChar(e.binding, 'z')),
        isEmpty,
        reason: 'no $type for a target-layer binding',
      );
    }

    await second.up();
    await tester.pumpAndSettle();
    expect(controller.currentLayerName, 'default');
    expect(KeyboardRuntime.of(controller).heldMomentaryKeys, isEmpty);
    expect(count(events, LayeredKeyboardEventType.keyUp), 1);
    expect(count(events, LayeredKeyboardEventType.keyTap), 0);
  });

  testWidgets('a controller swapped in mid-hold receives no tap or keyUp for '
      'a press it did not own', (tester) async {
    final eventsA = <LayeredKeyboardEvent>[];
    final eventsB = <LayeredKeyboardEvent>[];
    final first = LayeredKeyboardController(
      keymap: keymap(),
      onKeyEvent: eventsA.add,
    );
    final second = LayeredKeyboardController(
      keymap: keymap(),
      onKeyEvent: eventsB.add,
    );
    addTearDown(first.dispose);
    addTearDown(second.dispose);

    await pumpKeyboard(tester, controller: first);

    final gesture = await tester.startGesture(tester.getCenter(find.text('a')));
    await tester.pump(const Duration(milliseconds: 16));
    expect(count(eventsA, LayeredKeyboardEventType.keyDown), 1);

    // Swap the controller while the pointer is still down.
    await pumpKeyboard(tester, controller: second);
    expect(second.currentLayerName, 'default');

    await gesture.up();
    await tester.pump();
    await tester.pumpAndSettle();

    expect(
      eventsB.where(
        (e) =>
            e.type == LayeredKeyboardEventType.keyTap ||
            e.type == LayeredKeyboardEventType.keyUp,
      ),
      isEmpty,
      reason:
          'the new controller must not receive a tap or release for a press '
          'that started on the old controller',
    );
    expect(count(eventsA, LayeredKeyboardEventType.keyUp), 1);
  });
}
