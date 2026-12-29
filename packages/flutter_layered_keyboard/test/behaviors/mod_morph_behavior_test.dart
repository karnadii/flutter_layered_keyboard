import 'package:fake_async/fake_async.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/src/controller/keyboard_runtime.dart';
import 'package:flutter_test/flutter_test.dart';

import '../widgets/keyboard_harness.dart';

class _Rig {
  _Rig(this.controller, this.morph) : runtime = KeyboardRuntime.of(controller) {
    controller.addKeyEventListener(events.add);
  }

  final LayeredKeyboardController controller;
  final KeyboardRuntime runtime;
  final KeyBinding morph;
  final List<LayeredKeyboardEvent> events = [];

  void down() => runtime.pressBinding(morph, behaviorSlotId: 'morph');

  void tapDownUp() {
    down();
    up();
  }

  void up() => runtime.releaseBinding(morph);

  /// The character taps [morph] emitted, with their events.
  List<LayeredKeyboardEvent> get taps => [
    for (final event in events)
      if (event.type == LayeredKeyboardEventType.keyTap &&
          identical(event.binding, morph) &&
          event.effectiveAction is CharacterAction)
        event,
  ];

  int count(LayeredKeyboardEventType type) =>
      events.where((event) => event.type == type).length;
}

Keymap _keymap(KeyBinding morph) => Keymap(
  name: 'modmorph',
  defaultLayerName: 'default',
  layers: [
    KeyboardLayer.rows('default', [
      [morph, KeyBinding.character('x')],
    ]),
  ],
);

ModMorphBehavior _morph({
  Set<ModifierType> modifiers = const {},
  bool shouldMorphWhenShifted = true,
  bool shouldKeepModifiers = false,
}) => ModMorphBehavior(
  normal: const KeyboardAction.character('/'),
  morphed: const KeyboardAction.character('?'),
  modifiers: modifiers,
  shouldMorphWhenShifted: shouldMorphWhenShifted,
  shouldKeepModifiers: shouldKeepModifiers,
);

void main() {
  group('ModMorphBehavior', () {
    test('Shift morphs, and is released for the morphed tap', () {
      fakeAsync((async) {
        final morph = KeyBinding.behavior(_morph(), label: '/');
        final rig = _Rig(
          LayeredKeyboardController(keymap: _keymap(morph)),
          morph,
        );
        addTearDown(rig.controller.dispose);

        rig.controller.setShift(true);
        rig.tapDownUp();
        expect(rig.taps, hasLength(1));
        expect(
          rig.taps.single.effectiveAction,
          const KeyboardAction.character('?'),
        );
        expect(
          rig.taps.single.modifiers,
          isNot(contains(ModifierType.shift)),
          reason: 'the triggering modifier is released for the morph',
        );
        expect(
          rig.controller.isShifted,
          isTrue,
          reason: 'and restored on release',
        );
      });
    });

    test('without Shift it emits the normal action', () {
      fakeAsync((async) {
        final morph = KeyBinding.behavior(_morph(), label: '/');
        final rig = _Rig(
          LayeredKeyboardController(keymap: _keymap(morph)),
          morph,
        );
        addTearDown(rig.controller.dispose);

        rig.tapDownUp();
        expect(
          rig.taps.single.effectiveAction,
          const KeyboardAction.character('/'),
        );
      });
    });

    test('a named modifier morphs the same way', () {
      fakeAsync((async) {
        final morph = KeyBinding.behavior(
          _morph(modifiers: const {ModifierType.ctrl}),
          label: '/',
        );
        final rig = _Rig(
          LayeredKeyboardController(keymap: _keymap(morph)),
          morph,
        );
        addTearDown(rig.controller.dispose);
        final ctrl = KeyBinding.modifier(ModifierType.ctrl, label: 'Ctrl');
        rig.runtime.tapBinding(ctrl);
        expect(rig.controller.isModifierActive(ModifierType.ctrl), isTrue);

        rig.tapDownUp();
        expect(
          rig.taps.single.effectiveAction,
          const KeyboardAction.character('?'),
        );
        expect(rig.taps.single.modifiers, isNot(contains(ModifierType.ctrl)));
        expect(
          rig.controller.isModifierActive(ModifierType.ctrl),
          isTrue,
          reason: 'restored after the morph',
        );
      });
    });

    test('shouldKeepModifiers leaves the triggering modifiers on', () {
      fakeAsync((async) {
        final morph = KeyBinding.behavior(
          _morph(shouldKeepModifiers: true),
          label: '/',
        );
        final rig = _Rig(
          LayeredKeyboardController(keymap: _keymap(morph)),
          morph,
        );
        addTearDown(rig.controller.dispose);

        rig.controller.setShift(true);
        rig.tapDownUp();
        expect(
          rig.taps.single.effectiveAction,
          const KeyboardAction.character('?'),
        );
        expect(rig.taps.single.modifiers, contains(ModifierType.shift));
      });
    });

    test('shouldMorphWhenShifted off leaves Shift alone', () {
      fakeAsync((async) {
        final morph = KeyBinding.behavior(
          _morph(shouldMorphWhenShifted: false),
          label: '/',
        );
        final rig = _Rig(
          LayeredKeyboardController(keymap: _keymap(morph)),
          morph,
        );
        addTearDown(rig.controller.dispose);

        rig.controller.setShift(true);
        rig.tapDownUp();
        expect(
          rig.taps.single.effectiveAction,
          const KeyboardAction.character('/'),
        );
        expect(rig.taps.single.modifiers, contains(ModifierType.shift));
      });
    });

    test('the modifier stays off while the morphed key is held', () {
      fakeAsync((async) {
        final morph = KeyBinding.behavior(_morph(), label: '/');
        final rig = _Rig(
          LayeredKeyboardController(keymap: _keymap(morph)),
          morph,
        );
        addTearDown(rig.controller.dispose);

        rig.controller.setShift(true);
        rig.down();
        expect(rig.controller.isShifted, isFalse);
        rig.up();
        expect(rig.controller.isShifted, isTrue);
        expect(rig.count(LayeredKeyboardEventType.keyDown), 1);
        expect(rig.count(LayeredKeyboardEventType.keyUp), 1);
      });
    });

    test('cancelling mid-press restores the modifier', () {
      fakeAsync((async) {
        final morph = KeyBinding.behavior(_morph(), label: '/');
        final rig = _Rig(
          LayeredKeyboardController(keymap: _keymap(morph)),
          morph,
        );
        addTearDown(rig.controller.dispose);

        rig.controller.setShift(true);
        rig.down();
        expect(rig.controller.isShifted, isFalse);
        rig.runtime.cancelBehaviorPress(morph);
        expect(rig.controller.isShifted, isTrue, reason: 'restored by cancel');

        rig.up();
        expect(rig.count(LayeredKeyboardEventType.keyDown), 1);
        expect(rig.count(LayeredKeyboardEventType.keyUp), 1);
      });
    });

    test('another keymap mid-press resets the modifier with the others', () {
      final morph = KeyBinding.behavior(_morph(), label: '/');
      final rig = _Rig(
        LayeredKeyboardController(keymap: _keymap(morph)),
        morph,
      );
      addTearDown(rig.controller.dispose);

      rig.controller.setShift(true);
      rig.down();
      rig.controller.keymap = _keymap(morph);
      expect(rig.controller.isShifted, isFalse);
      expect(rig.controller.activeModifiers, isEmpty);

      rig.up();
      expect(rig.count(LayeredKeyboardEventType.keyDown), 1);
      expect(rig.count(LayeredKeyboardEventType.keyUp), 1);
    });

    test('a morphed modifier is held and released with the key', () {
      fakeAsync((async) {
        final behavior = const ModMorphBehavior(
          normal: KeyboardAction.character('a'),
          morphed: KeyboardAction.modifier(ModifierType.ctrl),
        );
        final morph = KeyBinding.behavior(behavior, label: 'a');
        final rig = _Rig(
          LayeredKeyboardController(keymap: _keymap(morph)),
          morph,
        );
        addTearDown(rig.controller.dispose);

        rig.controller.setShift(true);
        rig.down();
        expect(rig.controller.isModifierActive(ModifierType.ctrl), isTrue);
        expect(rig.controller.isShifted, isFalse);
        rig.up();
        expect(rig.controller.isModifierActive(ModifierType.ctrl), isFalse);
        expect(rig.controller.isShifted, isTrue);
      });
    });
  });

  testWidgets('the label follows the morphed action while Shift is on', (
    tester,
  ) async {
    final morph = KeyBinding.behavior(_morph(), label: '/');
    final harness = await pumpKeymap(tester, _keymap(morph));
    expect(find.text('/'), findsOneWidget);

    harness.controller.setShift(true);
    await tester.pump();
    expect(find.text('?'), findsOneWidget);
    expect(find.text('/'), findsNothing);

    harness.controller.setShift(false);
    await tester.pump();
    expect(find.text('/'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
  });
}
