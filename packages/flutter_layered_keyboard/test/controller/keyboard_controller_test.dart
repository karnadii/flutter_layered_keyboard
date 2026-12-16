import 'package:fake_async/fake_async.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/src/controller/keyboard_runtime.dart';

import '../devices/fake_device_output.dart';

bool _isCharacterTap(LayeredKeyboardEvent event) =>
    event.type == LayeredKeyboardEventType.keyTap &&
    event.binding.action is CharacterAction;

void main() {
  final keymap = Keymap(
    name: 'test',
    layers: [KeyboardLayer.rows('default', [])],
    defaultLayerName: 'default',
  );

  const shiftKey = KeyBinding(action: KeyboardAction.shift(), label: '⇧');
  const capsKey = KeyBinding(action: KeyboardAction.capsLock(), label: '⇪');
  const charKey = KeyBinding(action: KeyboardAction.character('a'), label: 'a');
  const macroKey = KeyBinding(action: KeyboardAction.macro('hi'), label: 'hi');
  const ctrlKey = KeyBinding(
    action: KeyboardAction.modifier(ModifierType.ctrl),
    label: 'Ctrl',
  );

  group('keyTap reports pre-release shift/modifier state', () {
    test('shift then character emits uppercase event with shift still set', () {
      final events = <LayeredKeyboardEvent>[];
      final controller = LayeredKeyboardController(
        keymap: keymap,
        onKeyEvent: events.add,
      );
      addTearDown(controller.dispose);

      KeyboardRuntime.of(controller).tapBinding(shiftKey);
      expect(controller.isShifted, isTrue);

      KeyboardRuntime.of(controller).tapBinding(charKey);

      final event = events.last;
      expect(event.type, LayeredKeyboardEventType.keyTap);
      expect(event.character, 'A');
      expect(
        event.isShifted,
        isTrue,
        reason:
            'the event must describe the state at tap time, '
            'before the one-shot shift release',
      );
      expect(event.modifiers, contains(ModifierType.shift));
      expect(
        controller.isShifted,
        isFalse,
        reason: 'shift must be released after the event is emitted',
      );
    });

    test('macro consumes shift but its event still reports shift set', () {
      final events = <LayeredKeyboardEvent>[];
      final controller = LayeredKeyboardController(
        keymap: keymap,
        onKeyEvent: events.add,
      );
      addTearDown(controller.dispose);

      KeyboardRuntime.of(controller).tapBinding(shiftKey);
      KeyboardRuntime.of(controller).tapBinding(macroKey);

      final event = events.last;
      expect(event.isShifted, isTrue);
      expect(event.modifiers, contains(ModifierType.shift));
      expect(controller.isShifted, isFalse);
      expect(controller.isCapsLocked, isFalse);
    });

    test('latch keys emit their post-toggle state', () {
      final events = <LayeredKeyboardEvent>[];
      final controller = LayeredKeyboardController(
        keymap: keymap,
        onKeyEvent: events.add,
      );
      addTearDown(controller.dispose);

      KeyboardRuntime.of(controller).tapBinding(capsKey);

      final event = events.last;
      expect(event.isCapsLocked, isTrue);
      expect(event.isShifted, isFalse);
      expect(event.modifiers, contains(ModifierType.shift));
    });
  });

  group('unified caps lock invariant', () {
    test('CapsLockAction keeps isShifted false in both directions', () {
      final controller = LayeredKeyboardController(keymap: keymap);
      addTearDown(controller.dispose);

      KeyboardRuntime.of(controller).tapBinding(capsKey);
      expect(controller.isCapsLocked, isTrue);
      expect(controller.isShifted, isFalse);
      expect(controller.isUpperCase, isTrue);
      expect(controller.activeModifiers, contains(ModifierType.shift));

      KeyboardRuntime.of(controller).tapBinding(capsKey);
      expect(controller.isCapsLocked, isFalse);
      expect(controller.isShifted, isFalse);
      expect(controller.isUpperCase, isFalse);
      expect(controller.activeModifiers, isEmpty);
    });

    test('shift double-tap reaches the same caps invariant', () {
      var now = DateTime(2026, 1, 1);
      final controller = LayeredKeyboardController(
        keymap: keymap,
        clock: () => now,
      );
      addTearDown(controller.dispose);

      KeyboardRuntime.of(controller).tapBinding(shiftKey);
      now = now.add(const Duration(milliseconds: 50));
      KeyboardRuntime.of(controller).tapBinding(shiftKey);

      expect(controller.isCapsLocked, isTrue);
      expect(controller.isShifted, isFalse);
      expect(controller.isUpperCase, isTrue);
      expect(controller.activeModifiers, contains(ModifierType.shift));
    });

    test('shift long-press reaches the same caps invariant', () {
      fakeAsync((async) {
        var now = DateTime(2026, 1, 1);
        final controller = LayeredKeyboardController(
          keymap: keymap,
          shiftLongPressDuration: const Duration(milliseconds: 100),
          clock: () => now,
        );
        addTearDown(controller.dispose);

        KeyboardRuntime.of(controller).pressBinding(shiftKey);
        now = now.add(const Duration(milliseconds: 150));
        async.elapse(const Duration(milliseconds: 150));

        expect(controller.isCapsLocked, isTrue);
        expect(controller.isShifted, isFalse);
        expect(controller.isUpperCase, isTrue);
        expect(controller.activeModifiers, contains(ModifierType.shift));

        KeyboardRuntime.of(controller).releaseBinding(shiftKey);
      });
    });
  });

  group('mutable shouldLatchModifiers', () {
    test('constructor still honours shouldLatchModifiers', () {
      final controller = LayeredKeyboardController(
        keymap: keymap,
        shouldLatchModifiers: true,
      );
      addTearDown(controller.dispose);

      expect(controller.shouldLatchModifiers, isTrue);
    });

    test('setter toggles at runtime and notifies only on real changes', () {
      final controller = LayeredKeyboardController(keymap: keymap);
      addTearDown(controller.dispose);
      var notifications = 0;
      controller.addListener(() => notifications++);

      expect(controller.shouldLatchModifiers, isFalse);

      controller.shouldLatchModifiers = true;
      expect(controller.shouldLatchModifiers, isTrue);
      expect(notifications, 1);

      controller.shouldLatchModifiers = true;
      expect(
        notifications,
        1,
        reason: 'no notification for an unchanged value',
      );

      controller.shouldLatchModifiers = false;
      expect(controller.shouldLatchModifiers, isFalse);
      expect(notifications, 2);
    });

    test('runtime toggle changes modifier auto-release behaviour', () {
      final controller = LayeredKeyboardController(keymap: keymap);
      addTearDown(controller.dispose);

      // Default: non-sticky, ctrl is released after a character.
      KeyboardRuntime.of(controller).tapBinding(ctrlKey);
      expect(controller.isModifierActive(ModifierType.ctrl), isTrue);
      KeyboardRuntime.of(controller).tapBinding(charKey);
      expect(controller.isModifierActive(ModifierType.ctrl), isFalse);

      // Flip to sticky at runtime: ctrl now survives the character.
      controller.shouldLatchModifiers = true;
      KeyboardRuntime.of(controller).tapBinding(ctrlKey);
      KeyboardRuntime.of(controller).tapBinding(charKey);
      expect(controller.isModifierActive(ModifierType.ctrl), isTrue);

      // Flip back off: the next character clears ctrl again.
      controller.shouldLatchModifiers = false;
      KeyboardRuntime.of(controller).tapBinding(ctrlKey); // toggle ctrl off
      expect(controller.isModifierActive(ModifierType.ctrl), isFalse);
      KeyboardRuntime.of(controller).tapBinding(ctrlKey); // toggle ctrl back on
      KeyboardRuntime.of(controller).tapBinding(charKey);
      expect(controller.isModifierActive(ModifierType.ctrl), isFalse);
    });
  });

  group('tapKey notification gating', () {
    final twoLayerKeymap = Keymap(
      name: 'test',
      layers: [
        KeyboardLayer.rows('default', []),
        KeyboardLayer.rows('symbols', []),
      ],
      defaultLayerName: 'default',
    );
    const layerKey = KeyBinding(
      action: KeyboardAction.layerTo('symbols'),
      label: 'sym',
    );

    test('plain lowercase character tap does not notify', () {
      final controller = LayeredKeyboardController(keymap: keymap);
      addTearDown(controller.dispose);
      var notifications = 0;
      controller.addListener(() => notifications++);

      KeyboardRuntime.of(controller).tapBinding(charKey);

      expect(notifications, 0);
    });

    test('longPressKey does not notify', () {
      final controller = LayeredKeyboardController(keymap: keymap);
      addTearDown(controller.dispose);
      var notifications = 0;
      controller.addListener(() => notifications++);

      KeyboardRuntime.of(controller).longPressBinding(charKey);

      expect(notifications, 0);
    });

    test('shift tap notifies exactly once', () {
      final controller = LayeredKeyboardController(keymap: keymap);
      addTearDown(controller.dispose);
      var notifications = 0;
      controller.addListener(() => notifications++);

      KeyboardRuntime.of(controller).tapBinding(shiftKey);

      expect(notifications, 1);
    });

    test('caps lock tap notifies exactly once', () {
      final controller = LayeredKeyboardController(keymap: keymap);
      addTearDown(controller.dispose);
      var notifications = 0;
      controller.addListener(() => notifications++);

      KeyboardRuntime.of(controller).tapBinding(capsKey);

      expect(notifications, 1);
    });

    test('modifier toggle tap notifies exactly once', () {
      final controller = LayeredKeyboardController(keymap: keymap);
      addTearDown(controller.dispose);
      var notifications = 0;
      controller.addListener(() => notifications++);

      KeyboardRuntime.of(controller).tapBinding(ctrlKey);

      expect(notifications, 1);
    });

    test('layer switch to a valid layer notifies exactly once', () {
      final controller = LayeredKeyboardController(keymap: twoLayerKeymap);
      addTearDown(controller.dispose);
      var notifications = 0;
      controller.addListener(() => notifications++);

      KeyboardRuntime.of(controller).tapBinding(layerKey);

      expect(controller.currentLayerName, 'symbols');
      expect(notifications, 1);
    });

    test('shift-consuming character tap notifies exactly once', () {
      final controller = LayeredKeyboardController(keymap: keymap);
      addTearDown(controller.dispose);
      var notifications = 0;
      controller.addListener(() => notifications++);

      KeyboardRuntime.of(controller).tapBinding(shiftKey);
      expect(notifications, 1);
      notifications = 0;

      KeyboardRuntime.of(controller).tapBinding(charKey);

      expect(controller.isShifted, isFalse);
      expect(notifications, 1);
    });

    test('keyTap events still report pre-release shift state', () {
      final events = <LayeredKeyboardEvent>[];
      final controller = LayeredKeyboardController(
        keymap: keymap,
        onKeyEvent: events.add,
      );
      addTearDown(controller.dispose);
      var notifications = 0;
      controller.addListener(() => notifications++);

      KeyboardRuntime.of(controller).tapBinding(shiftKey);
      KeyboardRuntime.of(controller).tapBinding(charKey);

      final event = events.last;
      expect(event.type, LayeredKeyboardEventType.keyTap);
      expect(event.character, 'A');
      expect(
        event.isShifted,
        isTrue,
        reason: 'the event must describe the pre-release shift state',
      );
      expect(event.modifiers, contains(ModifierType.shift));
      expect(controller.isShifted, isFalse);
      expect(notifications, 2);
    });
  });
  group('switchLayer', () {
    test(
      'switches to a valid layer with one notification and no synthetic event',
      () {
        final events = <LayeredKeyboardEvent>[];
        final controller = LayeredKeyboardController(
          keymap: UsEnKeymap.standard,
          onKeyEvent: events.add,
        );
        addTearDown(controller.dispose);
        var notifications = 0;
        controller.addListener(() => notifications++);

        controller.switchLayer('symbols');

        expect(controller.currentLayerName, 'symbols');
        expect(notifications, 1);
        expect(events, isEmpty);
      },
    );

    test('unknown or current layer is a no-op', () {
      final controller = LayeredKeyboardController(keymap: UsEnKeymap.standard);
      addTearDown(controller.dispose);
      var notifications = 0;
      controller.addListener(() => notifications++);

      controller.switchLayer('does-not-exist');
      expect(controller.currentLayerName, 'default');
      expect(notifications, 0);

      controller.switchLayer('default');
      expect(notifications, 0);
    });
  });

  group('unknown momentary layers', () {
    final twoLayerKeymap = Keymap(
      name: 'test',
      layers: [
        KeyboardLayer.rows('default', []),
        KeyboardLayer.rows('symbols', []),
      ],
      defaultLayerName: 'default',
    );
    const unknownMomentaryKey = KeyBinding(
      action: KeyboardAction.layerMomentary('missing'),
      label: 'missing',
    );
    const validMomentaryKey = KeyBinding(
      action: KeyboardAction.layerMomentary('symbols'),
      label: 'symbols',
    );

    test('an unknown layer name is ignored on key down and key up', () {
      final events = <LayeredKeyboardEvent>[];
      final controller = LayeredKeyboardController(
        keymap: twoLayerKeymap,
        onKeyEvent: events.add,
      );
      addTearDown(controller.dispose);
      final baseLayerName = controller.currentLayer;

      KeyboardRuntime.of(controller).pressBinding(unknownMomentaryKey);

      expect(controller.currentLayerName, 'default');
      expect(controller.currentLayer, same(baseLayerName));
      expect(KeyboardRuntime.of(controller).heldMomentaryKeys, isEmpty);
      expect(events.last.type, LayeredKeyboardEventType.keyDown);
      expect(
        events.last.layerName,
        'default',
        reason: 'the keyDown event still describes the current layer',
      );

      KeyboardRuntime.of(controller).releaseBinding(unknownMomentaryKey);

      expect(events.last.type, LayeredKeyboardEventType.keyUp);
      expect(controller.currentLayerName, 'default');
      expect(controller.currentLayer, same(baseLayerName));
      expect(KeyboardRuntime.of(controller).heldMomentaryKeys, isEmpty);
    });

    test('a later valid momentary key still stacks and releases', () {
      final controller = LayeredKeyboardController(keymap: twoLayerKeymap);
      addTearDown(controller.dispose);

      KeyboardRuntime.of(controller).pressBinding(unknownMomentaryKey);
      KeyboardRuntime.of(controller).pressBinding(validMomentaryKey);

      expect(controller.currentLayerName, 'symbols');
      expect(KeyboardRuntime.of(controller).heldMomentaryKeys, [
        validMomentaryKey,
      ]);

      KeyboardRuntime.of(controller).releaseBinding(unknownMomentaryKey);
      expect(controller.currentLayerName, 'symbols');
      expect(KeyboardRuntime.of(controller).heldMomentaryKeys, [
        validMomentaryKey,
      ]);

      KeyboardRuntime.of(controller).releaseBinding(validMomentaryKey);
      expect(controller.currentLayerName, 'default');
      expect(KeyboardRuntime.of(controller).heldMomentaryKeys, isEmpty);
    });
  });

  group('re-entrant listeners', () {
    test('auto-cap shift enabled by a listener survives the outer tap', () {
      late final LayeredKeyboardController controller;
      final events = <LayeredKeyboardEvent>[];
      controller = LayeredKeyboardController(
        keymap: keymap,
        onKeyEvent: (event) {
          events.add(event);
          if (event.type == LayeredKeyboardEventType.keyTap &&
              event.binding.action is CharacterAction) {
            KeyboardRuntime.of(controller).tapBinding(shiftKey);
          }
        },
      );
      addTearDown(controller.dispose);

      KeyboardRuntime.of(controller).tapBinding(charKey);

      final charEvents = events.where(_isCharacterTap).toList();
      expect(charEvents.single.character, 'a');
      expect(
        charEvents.single.isShifted,
        isFalse,
        reason: 'the emitted event describes the state at tap time',
      );
      expect(charEvents.single.modifiers, isNot(contains(ModifierType.shift)));
      expect(
        controller.isShifted,
        isTrue,
        reason: 'shift enabled re-entrantly must not be wiped by the outer tap',
      );
      expect(controller.activeModifiers, contains(ModifierType.shift));

      KeyboardRuntime.of(controller).tapBinding(charKey);
      expect(events.where(_isCharacterTap).last.character, 'A');
    });

    test(
      'a non-shift modifier enabled by a listener survives the outer tap',
      () {
        late final LayeredKeyboardController controller;
        controller = LayeredKeyboardController(
          keymap: keymap,
          onKeyEvent: (event) {
            if (event.type == LayeredKeyboardEventType.keyTap &&
                event.binding.action is CharacterAction) {
              KeyboardRuntime.of(controller).tapBinding(ctrlKey);
            }
          },
        );
        addTearDown(controller.dispose);

        KeyboardRuntime.of(controller).tapBinding(charKey);

        expect(
          controller.isModifierActive(ModifierType.ctrl),
          isTrue,
          reason: 'only modifiers active before the emit may be released',
        );
      },
    );
  });

  group('sticky and one-shot modifiers', () {
    const shiftModifierKey = KeyBinding(
      action: KeyboardAction.modifier(ModifierType.shift),
      label: 'Shift',
    );
    const tabKey = KeyBinding(action: KeyboardAction.tab(), label: 'Tab');
    const spaceKey = KeyBinding(action: KeyboardAction.space(), label: ' ');
    const enterKey = KeyBinding(action: KeyboardAction.enter(), label: '↵');

    test('sticky explicit shift survives repeated character taps', () {
      final events = <LayeredKeyboardEvent>[];
      final controller = LayeredKeyboardController(
        keymap: keymap,
        shouldLatchModifiers: true,
        onKeyEvent: events.add,
      );
      addTearDown(controller.dispose);

      KeyboardRuntime.of(controller).tapBinding(shiftModifierKey);
      expect(controller.isShifted, isTrue);
      expect(controller.activeModifiers, contains(ModifierType.shift));

      KeyboardRuntime.of(controller).tapBinding(charKey);
      expect(events.where(_isCharacterTap).last.character, 'A');
      expect(controller.isShifted, isTrue);
      expect(controller.activeModifiers, contains(ModifierType.shift));

      KeyboardRuntime.of(controller).tapBinding(charKey);
      expect(events.where(_isCharacterTap).last.character, 'A');
      expect(controller.isShifted, isTrue);

      KeyboardRuntime.of(controller).tapBinding(shiftModifierKey);
      expect(controller.isShifted, isFalse);
      expect(controller.activeModifiers, isNot(contains(ModifierType.shift)));

      KeyboardRuntime.of(controller).tapBinding(charKey);
      expect(events.where(_isCharacterTap).last.character, 'a');
    });

    test('non-sticky explicit shift lasts for one character only', () {
      final events = <LayeredKeyboardEvent>[];
      final controller = LayeredKeyboardController(
        keymap: keymap,
        onKeyEvent: events.add,
      );
      addTearDown(controller.dispose);

      KeyboardRuntime.of(controller).tapBinding(shiftModifierKey);
      KeyboardRuntime.of(controller).tapBinding(charKey);
      expect(events.where(_isCharacterTap).last.character, 'A');
      expect(controller.isShifted, isFalse);
      expect(controller.activeModifiers, isNot(contains(ModifierType.shift)));

      KeyboardRuntime.of(controller).tapBinding(charKey);
      expect(events.where(_isCharacterTap).last.character, 'a');
    });

    test('a normal shift tap stays one-shot even when sticky', () {
      final events = <LayeredKeyboardEvent>[];
      final controller = LayeredKeyboardController(
        keymap: keymap,
        shouldLatchModifiers: true,
        onKeyEvent: events.add,
      );
      addTearDown(controller.dispose);

      KeyboardRuntime.of(controller).tapBinding(shiftKey);
      KeyboardRuntime.of(controller).tapBinding(charKey);
      expect(events.where(_isCharacterTap).last.character, 'A');
      expect(controller.isShifted, isFalse);

      KeyboardRuntime.of(controller).tapBinding(charKey);
      expect(events.where(_isCharacterTap).last.character, 'a');
    });

    test('non-sticky Tab consumes one-shot shift', () {
      final controller = LayeredKeyboardController(keymap: keymap);
      addTearDown(controller.dispose);

      KeyboardRuntime.of(controller).tapBinding(shiftKey);
      expect(controller.isShifted, isTrue);

      KeyboardRuntime.of(controller).tapBinding(tabKey);

      expect(controller.isShifted, isFalse);
      expect(controller.activeModifiers, isNot(contains(ModifierType.shift)));
    });

    test('sticky Shift+Tab keeps shift active until toggled off', () {
      final controller = LayeredKeyboardController(
        keymap: keymap,
        shouldLatchModifiers: true,
      );
      addTearDown(controller.dispose);

      // An explicit shift modifier is persistent under shouldLatchModifiers.
      KeyboardRuntime.of(controller).tapBinding(shiftModifierKey);
      expect(controller.isShifted, isTrue);

      // Tab does not consume sticky shift: sticky means "until toggled off".
      KeyboardRuntime.of(controller).tapBinding(tabKey);
      expect(
        controller.isShifted,
        isTrue,
        reason: 'Tab must not consume a sticky shift modifier',
      );
      expect(controller.activeModifiers, contains(ModifierType.shift));

      // It survives further keystrokes and is released by its own toggle.
      KeyboardRuntime.of(controller).tapBinding(charKey);
      expect(controller.isShifted, isTrue);

      KeyboardRuntime.of(controller).tapBinding(shiftModifierKey);
      expect(controller.isShifted, isFalse);
      expect(controller.activeModifiers, isNot(contains(ModifierType.shift)));
    });

    test('non-sticky Space keeps shift active (documented behavior)', () {
      final controller = LayeredKeyboardController(keymap: keymap);
      addTearDown(controller.dispose);

      KeyboardRuntime.of(controller).tapBinding(shiftKey);
      KeyboardRuntime.of(controller).tapBinding(spaceKey);

      expect(
        controller.isShifted,
        isTrue,
        reason: 'Space deliberately does not consume one-shot shift',
      );
      expect(controller.activeModifiers, contains(ModifierType.shift));
    });

    test('non-sticky Enter keeps shift active (documented behavior)', () {
      final controller = LayeredKeyboardController(keymap: keymap);
      addTearDown(controller.dispose);

      KeyboardRuntime.of(controller).tapBinding(shiftKey);
      KeyboardRuntime.of(controller).tapBinding(enterKey);

      expect(
        controller.isShifted,
        isTrue,
        reason: 'Enter deliberately does not consume one-shot shift',
      );
      expect(controller.activeModifiers, contains(ModifierType.shift));
    });

    test('caps lock, shift tap and keymap change clear the sticky marker', () {
      final events = <LayeredKeyboardEvent>[];
      final replacementKeymap = Keymap(
        name: 'replacement',
        layers: [KeyboardLayer.rows('default', [])],
        defaultLayerName: 'default',
      );
      final controller = LayeredKeyboardController(
        keymap: keymap,
        shouldLatchModifiers: true,
        onKeyEvent: events.add,
      );
      addTearDown(controller.dispose);

      KeyboardRuntime.of(controller).tapBinding(shiftModifierKey);
      KeyboardRuntime.of(controller).tapBinding(capsKey);
      expect(controller.isCapsLocked, isTrue);
      expect(controller.isShifted, isFalse);
      KeyboardRuntime.of(controller).tapBinding(capsKey);
      expect(controller.isCapsLocked, isFalse);
      KeyboardRuntime.of(controller).tapBinding(charKey);
      expect(events.where(_isCharacterTap).last.character, 'a');

      KeyboardRuntime.of(controller).tapBinding(shiftModifierKey);
      KeyboardRuntime.of(controller).tapBinding(shiftKey);
      expect(controller.isShifted, isFalse);
      KeyboardRuntime.of(controller).tapBinding(charKey);
      expect(events.where(_isCharacterTap).last.character, 'a');

      KeyboardRuntime.of(controller).tapBinding(shiftModifierKey);
      controller.keymap = replacementKeymap;
      KeyboardRuntime.of(controller).tapBinding(charKey);
      expect(events.where(_isCharacterTap).last.character, 'a');
    });
  });

  group('listener retention on dispose', () {
    test('a registered key-event listener is not called after dispose', () {
      final calls = <LayeredKeyboardEvent>[];
      final controller = LayeredKeyboardController(
        keymap: keymap,
        onKeyEvent: calls.add,
      );

      KeyboardRuntime.of(controller).tapBinding(charKey);
      expect(calls, hasLength(1));

      controller.dispose();

      KeyboardRuntime.of(controller).tapBinding(charKey);
      KeyboardRuntime.of(controller).pressBinding(charKey);
      KeyboardRuntime.of(controller).releaseBinding(charKey);
      expect(
        calls,
        hasLength(1),
        reason: 'no event may reach a disposed listener',
      );
    });

    test('a listener registered after dispose never receives events', () {
      final calls = <LayeredKeyboardEvent>[];
      final controller = LayeredKeyboardController(keymap: keymap);

      controller.dispose();
      controller.addKeyEventListener(calls.add);
      KeyboardRuntime.of(controller).tapBinding(charKey);
      KeyboardRuntime.of(controller).pressBinding(charKey);
      KeyboardRuntime.of(controller).releaseBinding(charKey);

      expect(calls, isEmpty);
    });

    test('disposing twice is safe', () {
      final calls = <LayeredKeyboardEvent>[];
      final controller = LayeredKeyboardController(
        keymap: keymap,
        onKeyEvent: calls.add,
      );

      controller.dispose();
      expect(controller.dispose, returnsNormally);
      KeyboardRuntime.of(controller).tapBinding(charKey);
      expect(calls, isEmpty);
    });

    test('re-entrant dispose during releaseAllKeys delivers release and '
        'disposes notifiers once', () {
      final map = Keymap(
        name: 'press',
        defaultLayerName: 'default',
        layers: [
          KeyboardLayer.rows('default', [
            [KeyBinding.character('a')],
          ]),
        ],
      );
      final events = <LayeredKeyboardEvent>[];
      late LayeredKeyboardController controller;
      controller = LayeredKeyboardController(
        keymap: map,
        onKeyEvent: (event) {
          events.add(event);
          if (event.type == LayeredKeyboardEventType.keyUp) {
            controller.dispose();
          }
        },
      );

      controller.pressKey('auto:0:0');
      expect(events.map((e) => e.type), [LayeredKeyboardEventType.keyDown]);

      expect(controller.dispose, returnsNormally);
      final types = events.map((e) => e.type);
      expect(
        types.where((t) => t == LayeredKeyboardEventType.keyUp),
        hasLength(1),
      );
      expect(types.last, LayeredKeyboardEventType.keyUp);
    });

    test('state setters are no-ops after dispose', () {
      final multiLayer = Keymap(
        name: 'multi',
        defaultLayerName: 'base',
        layers: [
          KeyboardLayer.rows('base', [
            [KeyBinding.character('a')],
          ]),
          KeyboardLayer.rows('sym', [
            [KeyBinding.character('1')],
          ]),
        ],
      );
      final controller = LayeredKeyboardController(keymap: multiLayer);
      final runtime = KeyboardRuntime.of(controller);

      controller.dispose();

      expect(() {
        controller.setShift(true);
        controller.setCapsLock(true);
        controller.toggleLayer('sym');
        controller.setStickyLayer('sym');
        controller.switchLayer('sym');
        controller.resetLayers();
        runtime.focusedBinding = charKey;
      }, returnsNormally);

      expect(controller.isShifted, isFalse);
      expect(controller.isCapsLocked, isFalse);
      expect(controller.currentLayerName, 'base');
      expect(controller.stickyLayerName, isNull);
      expect(controller.focusedBinding, isNull);
    });
  });

  group('currentLayer transparent resolution', () {
    test('preserves showKeyHints and sensor pressBindings when a key is '
        'transparent', () {
      final knobPressBase = KeyBinding.character('b');
      final knobPressTop = KeyBinding.character('t');
      final transPressBase = KeyBinding.character('x');
      final map = Keymap(
        name: 'hints-and-sensor-press',
        defaultLayerName: 'base',
        sensors: const {
          'knob': RotaryEncoderSensor(pressKeyId: 'knob_press'),
          'knob2': RotaryEncoderSensor(pressKeyId: 'knob2_press'),
        },
        layers: [
          KeyboardLayer.rows(
            'base',
            [
              [
                KeyBinding.character('a'),
                const RowSensor('knob'),
                const RowSensor('knob2'),
              ],
            ],
            pressBindings: {
              'knob_press': knobPressBase,
              'knob2_press': transPressBase,
            },
          ),
          KeyboardLayer.rows(
            'top',
            [
              [
                const KeyBinding.transparent(),
                const RowSensor('knob'),
                const RowSensor('knob2'),
              ],
            ],
            pressBindings: {
              'knob_press': knobPressTop,
              'knob2_press': const KeyBinding.transparent(),
            },
            showKeyHints: false,
          ),
        ],
      );
      final controller = LayeredKeyboardController(keymap: map);
      addTearDown(controller.dispose);

      controller.toggleLayer('top');
      final resolved = controller.currentLayer;

      expect(resolved.showKeyHints, isFalse);
      expect(
        resolved.bindings['auto:0:0']?.action,
        const KeyboardAction.character('a'),
      );
      expect(resolved.bindings['knob_press'], knobPressTop);
      expect(resolved.bindings['knob2_press'], transPressBase);
    });
  });

  group('keymap setter', () {
    test('is a no-op after dispose', () {
      final first = Keymap(
        name: 'first',
        defaultLayerName: 'default',
        layers: [
          KeyboardLayer.rows('default', [
            [KeyBinding.character('a')],
          ]),
        ],
      );
      final second = Keymap(
        name: 'second',
        defaultLayerName: 'default',
        layers: [
          KeyboardLayer.rows('default', [
            [KeyBinding.character('b')],
          ]),
        ],
      );
      final controller = LayeredKeyboardController(keymap: first);
      controller.dispose();

      expect(() => controller.keymap = second, returnsNormally);
      expect(controller.keymap, first);
    });

    test('releases pressed keys, resets isShiftAutomatic and releases device '
        'holds/timers', () {
      fakeAsync((async) {
        final output = FakeDeviceOutput();
        addTearDown(output.dispose);

        final first = Keymap(
          name: 'first',
          defaultLayerName: 'default',
          layers: [
            KeyboardLayer.rows('default', [
              [
                KeyBinding.character('a'),
                const KeyBinding(
                  action: KeyboardAction.deviceKey(PhysicalKeyboardKey.keyB),
                ),
              ],
            ]),
          ],
        );
        final second = Keymap(
          name: 'second',
          defaultLayerName: 'default',
          layers: [
            KeyboardLayer.rows('default', [
              [KeyBinding.character('c')],
            ]),
          ],
        );

        final events = <LayeredKeyboardEvent>[];
        final controller = LayeredKeyboardController(
          keymap: first,
          deviceOutput: output,
          output: KeyboardOutput.both,
          onKeyEvent: events.add,
        );
        addTearDown(controller.dispose);

        controller.setShift(true, isAutomatic: true);
        expect(controller.isShiftAutomatic, isTrue);

        controller.pressKey('auto:0:0');
        controller.tapKey('auto:0:1');
        expect(controller.pressedKeyIds.value, contains('auto:0:0'));
        expect(output.heldKeys, contains(PhysicalKeyboardKey.keyB));

        final eventsBeforeSwitch = output.keyEvents.length;
        controller.keymap = second;

        expect(controller.isShifted, isFalse);
        expect(controller.isShiftAutomatic, isFalse);
        expect(controller.pressedKeyIds.value, isEmpty);
        expect(
          events.any(
            (e) =>
                e.type == LayeredKeyboardEventType.keyUp &&
                e.binding.action == const KeyboardAction.character('a'),
          ),
          isTrue,
        );
        expect(output.releaseAllCount, greaterThanOrEqualTo(1));
        expect(output.heldKeys, isEmpty);

        // Advance past tap pulse duration: cancelled device timer must not
        // emit a stray keyUp on the output.
        final eventsAfterSwitch = output.keyEvents.length;
        async.elapse(const Duration(seconds: 1));
        expect(output.keyEvents.length, eventsAfterSwitch);
        expect(eventsAfterSwitch, greaterThanOrEqualTo(eventsBeforeSwitch));
      });
    });
  });
}
