import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

bool _isCharacterTap(LayeredKeyboardEvent event) =>
    event.type == LayeredKeyboardEventType.keyTap &&
    event.key.action is CharacterAction;

void main() {
  const keymap = KeyboardKeymap(
    name: 'test',
    layers: {'default': KeyboardLayer(name: 'default', rows: [])},
    defaultLayerName: 'default',
  );

  const shiftKey = KeyDefinition(action: KeyboardAction.shift(), label: '⇧');
  const capsKey = KeyDefinition(action: KeyboardAction.capsLock(), label: '⇪');
  const charKey = KeyDefinition(
    action: KeyboardAction.character('a'),
    label: 'a',
  );
  const macroKey = KeyDefinition(
    action: KeyboardAction.macro('hi'),
    label: 'hi',
  );
  const ctrlKey = KeyDefinition(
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

      controller.tapKey(shiftKey);
      expect(controller.isShifted, isTrue);

      controller.tapKey(charKey);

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

      controller.tapKey(shiftKey);
      controller.tapKey(macroKey);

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

      controller.tapKey(capsKey);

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

      controller.tapKey(capsKey);
      expect(controller.isCapsLocked, isTrue);
      expect(controller.isShifted, isFalse);
      expect(controller.isUpperCase, isTrue);
      expect(controller.activeModifiers, contains(ModifierType.shift));

      controller.tapKey(capsKey);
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

      controller.tapKey(shiftKey);
      now = now.add(const Duration(milliseconds: 50));
      controller.tapKey(shiftKey);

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

        controller.pressKey(shiftKey);
        now = now.add(const Duration(milliseconds: 150));
        async.elapse(const Duration(milliseconds: 150));

        expect(controller.isCapsLocked, isTrue);
        expect(controller.isShifted, isFalse);
        expect(controller.isUpperCase, isTrue);
        expect(controller.activeModifiers, contains(ModifierType.shift));

        controller.releaseKey(shiftKey);
      });
    });
  });

  group('mutable latchModifiers', () {
    test('constructor still honours latchModifiers', () {
      final controller = LayeredKeyboardController(
        keymap: keymap,
        latchModifiers: true,
      );
      addTearDown(controller.dispose);

      expect(controller.latchModifiers, isTrue);
    });

    test('setter toggles at runtime and notifies only on real changes', () {
      final controller = LayeredKeyboardController(keymap: keymap);
      addTearDown(controller.dispose);
      var notifications = 0;
      controller.addListener(() => notifications++);

      expect(controller.latchModifiers, isFalse);

      controller.latchModifiers = true;
      expect(controller.latchModifiers, isTrue);
      expect(notifications, 1);

      controller.latchModifiers = true;
      expect(
        notifications,
        1,
        reason: 'no notification for an unchanged value',
      );

      controller.latchModifiers = false;
      expect(controller.latchModifiers, isFalse);
      expect(notifications, 2);
    });

    test('runtime toggle changes modifier auto-release behaviour', () {
      final controller = LayeredKeyboardController(keymap: keymap);
      addTearDown(controller.dispose);

      // Default: non-sticky, ctrl is released after a character.
      controller.tapKey(ctrlKey);
      expect(controller.isModifierActive(ModifierType.ctrl), isTrue);
      controller.tapKey(charKey);
      expect(controller.isModifierActive(ModifierType.ctrl), isFalse);

      // Flip to sticky at runtime: ctrl now survives the character.
      controller.latchModifiers = true;
      controller.tapKey(ctrlKey);
      controller.tapKey(charKey);
      expect(controller.isModifierActive(ModifierType.ctrl), isTrue);

      // Flip back off: the next character clears ctrl again.
      controller.latchModifiers = false;
      controller.tapKey(ctrlKey); // toggle ctrl off
      expect(controller.isModifierActive(ModifierType.ctrl), isFalse);
      controller.tapKey(ctrlKey); // toggle ctrl back on
      controller.tapKey(charKey);
      expect(controller.isModifierActive(ModifierType.ctrl), isFalse);
    });
  });

  group('tapKey notification gating', () {
    const twoLayerKeymap = KeyboardKeymap(
      name: 'test',
      layers: {
        'default': KeyboardLayer(name: 'default', rows: []),
        'symbols': KeyboardLayer(name: 'symbols', rows: []),
      },
      defaultLayerName: 'default',
    );
    const layerKey = KeyDefinition(
      action: KeyboardAction.layerTo('symbols'),
      label: 'sym',
    );

    test('plain lowercase character tap does not notify', () {
      final controller = LayeredKeyboardController(keymap: keymap);
      addTearDown(controller.dispose);
      var notifications = 0;
      controller.addListener(() => notifications++);

      controller.tapKey(charKey);

      expect(notifications, 0);
    });

    test('longPressKey does not notify', () {
      final controller = LayeredKeyboardController(keymap: keymap);
      addTearDown(controller.dispose);
      var notifications = 0;
      controller.addListener(() => notifications++);

      controller.longPressKey(charKey);

      expect(notifications, 0);
    });

    test('shift tap notifies exactly once', () {
      final controller = LayeredKeyboardController(keymap: keymap);
      addTearDown(controller.dispose);
      var notifications = 0;
      controller.addListener(() => notifications++);

      controller.tapKey(shiftKey);

      expect(notifications, 1);
    });

    test('caps lock tap notifies exactly once', () {
      final controller = LayeredKeyboardController(keymap: keymap);
      addTearDown(controller.dispose);
      var notifications = 0;
      controller.addListener(() => notifications++);

      controller.tapKey(capsKey);

      expect(notifications, 1);
    });

    test('modifier toggle tap notifies exactly once', () {
      final controller = LayeredKeyboardController(keymap: keymap);
      addTearDown(controller.dispose);
      var notifications = 0;
      controller.addListener(() => notifications++);

      controller.tapKey(ctrlKey);

      expect(notifications, 1);
    });

    test('layer switch to a valid layer notifies exactly once', () {
      final controller = LayeredKeyboardController(keymap: twoLayerKeymap);
      addTearDown(controller.dispose);
      var notifications = 0;
      controller.addListener(() => notifications++);

      controller.tapKey(layerKey);

      expect(controller.currentLayerName, 'symbols');
      expect(notifications, 1);
    });

    test('shift-consuming character tap notifies exactly once', () {
      final controller = LayeredKeyboardController(keymap: keymap);
      addTearDown(controller.dispose);
      var notifications = 0;
      controller.addListener(() => notifications++);

      controller.tapKey(shiftKey);
      expect(notifications, 1);
      notifications = 0;

      controller.tapKey(charKey);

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

      controller.tapKey(shiftKey);
      controller.tapKey(charKey);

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
          keymap: UsEnKeymap.defaultKeymap,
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
      final controller = LayeredKeyboardController(
        keymap: UsEnKeymap.defaultKeymap,
      );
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
    const twoLayerKeymap = KeyboardKeymap(
      name: 'test',
      layers: {
        'default': KeyboardLayer(name: 'default', rows: []),
        'symbols': KeyboardLayer(name: 'symbols', rows: []),
      },
      defaultLayerName: 'default',
    );
    const unknownMomentaryKey = KeyDefinition(
      action: KeyboardAction.layerMomentary('missing'),
      label: 'missing',
    );
    const validMomentaryKey = KeyDefinition(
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

      controller.pressKey(unknownMomentaryKey);

      expect(controller.currentLayerName, 'default');
      expect(controller.currentLayer, same(baseLayerName));
      expect(controller.heldMomentaryKeys, isEmpty);
      expect(events.last.type, LayeredKeyboardEventType.keyDown);
      expect(
        events.last.layerName,
        'default',
        reason: 'the keyDown event still describes the current layer',
      );

      controller.releaseKey(unknownMomentaryKey);

      expect(events.last.type, LayeredKeyboardEventType.keyUp);
      expect(controller.currentLayerName, 'default');
      expect(controller.currentLayer, same(baseLayerName));
      expect(controller.heldMomentaryKeys, isEmpty);
    });

    test('a later valid momentary key still stacks and releases', () {
      final controller = LayeredKeyboardController(keymap: twoLayerKeymap);
      addTearDown(controller.dispose);

      controller.pressKey(unknownMomentaryKey);
      controller.pressKey(validMomentaryKey);

      expect(controller.currentLayerName, 'symbols');
      expect(controller.heldMomentaryKeys, [validMomentaryKey]);

      controller.releaseKey(unknownMomentaryKey);
      expect(controller.currentLayerName, 'symbols');
      expect(controller.heldMomentaryKeys, [validMomentaryKey]);

      controller.releaseKey(validMomentaryKey);
      expect(controller.currentLayerName, 'default');
      expect(controller.heldMomentaryKeys, isEmpty);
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
              event.key.action is CharacterAction) {
            controller.tapKey(shiftKey);
          }
        },
      );
      addTearDown(controller.dispose);

      controller.tapKey(charKey);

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

      controller.tapKey(charKey);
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
                event.key.action is CharacterAction) {
              controller.tapKey(ctrlKey);
            }
          },
        );
        addTearDown(controller.dispose);

        controller.tapKey(charKey);

        expect(
          controller.isModifierActive(ModifierType.ctrl),
          isTrue,
          reason: 'only modifiers active before the emit may be released',
        );
      },
    );
  });

  group('sticky and one-shot modifiers', () {
    const shiftModifierKey = KeyDefinition(
      action: KeyboardAction.modifier(ModifierType.shift),
      label: 'Shift',
    );
    const tabKey = KeyDefinition(action: KeyboardAction.tab(), label: 'Tab');
    const spaceKey = KeyDefinition(action: KeyboardAction.space(), label: ' ');
    const enterKey = KeyDefinition(action: KeyboardAction.enter(), label: '↵');

    test('sticky explicit shift survives repeated character taps', () {
      final events = <LayeredKeyboardEvent>[];
      final controller = LayeredKeyboardController(
        keymap: keymap,
        latchModifiers: true,
        onKeyEvent: events.add,
      );
      addTearDown(controller.dispose);

      controller.tapKey(shiftModifierKey);
      expect(controller.isShifted, isTrue);
      expect(controller.activeModifiers, contains(ModifierType.shift));

      controller.tapKey(charKey);
      expect(events.where(_isCharacterTap).last.character, 'A');
      expect(controller.isShifted, isTrue);
      expect(controller.activeModifiers, contains(ModifierType.shift));

      controller.tapKey(charKey);
      expect(events.where(_isCharacterTap).last.character, 'A');
      expect(controller.isShifted, isTrue);

      controller.tapKey(shiftModifierKey);
      expect(controller.isShifted, isFalse);
      expect(controller.activeModifiers, isNot(contains(ModifierType.shift)));

      controller.tapKey(charKey);
      expect(events.where(_isCharacterTap).last.character, 'a');
    });

    test('non-sticky explicit shift lasts for one character only', () {
      final events = <LayeredKeyboardEvent>[];
      final controller = LayeredKeyboardController(
        keymap: keymap,
        onKeyEvent: events.add,
      );
      addTearDown(controller.dispose);

      controller.tapKey(shiftModifierKey);
      controller.tapKey(charKey);
      expect(events.where(_isCharacterTap).last.character, 'A');
      expect(controller.isShifted, isFalse);
      expect(controller.activeModifiers, isNot(contains(ModifierType.shift)));

      controller.tapKey(charKey);
      expect(events.where(_isCharacterTap).last.character, 'a');
    });

    test('a normal shift tap stays one-shot even when sticky', () {
      final events = <LayeredKeyboardEvent>[];
      final controller = LayeredKeyboardController(
        keymap: keymap,
        latchModifiers: true,
        onKeyEvent: events.add,
      );
      addTearDown(controller.dispose);

      controller.tapKey(shiftKey);
      controller.tapKey(charKey);
      expect(events.where(_isCharacterTap).last.character, 'A');
      expect(controller.isShifted, isFalse);

      controller.tapKey(charKey);
      expect(events.where(_isCharacterTap).last.character, 'a');
    });

    test('non-sticky Tab consumes one-shot shift', () {
      final controller = LayeredKeyboardController(keymap: keymap);
      addTearDown(controller.dispose);

      controller.tapKey(shiftKey);
      expect(controller.isShifted, isTrue);

      controller.tapKey(tabKey);

      expect(controller.isShifted, isFalse);
      expect(controller.activeModifiers, isNot(contains(ModifierType.shift)));
    });

    test('sticky Shift+Tab keeps shift active until toggled off', () {
      final controller = LayeredKeyboardController(
        keymap: keymap,
        latchModifiers: true,
      );
      addTearDown(controller.dispose);

      // An explicit shift modifier is persistent under latchModifiers.
      controller.tapKey(shiftModifierKey);
      expect(controller.isShifted, isTrue);

      // Tab does not consume sticky shift: sticky means "until toggled off".
      controller.tapKey(tabKey);
      expect(
        controller.isShifted,
        isTrue,
        reason: 'Tab must not consume a sticky shift modifier',
      );
      expect(controller.activeModifiers, contains(ModifierType.shift));

      // It survives further keystrokes and is released by its own toggle.
      controller.tapKey(charKey);
      expect(controller.isShifted, isTrue);

      controller.tapKey(shiftModifierKey);
      expect(controller.isShifted, isFalse);
      expect(controller.activeModifiers, isNot(contains(ModifierType.shift)));
    });

    test('non-sticky Space keeps shift active (documented behavior)', () {
      final controller = LayeredKeyboardController(keymap: keymap);
      addTearDown(controller.dispose);

      controller.tapKey(shiftKey);
      controller.tapKey(spaceKey);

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

      controller.tapKey(shiftKey);
      controller.tapKey(enterKey);

      expect(
        controller.isShifted,
        isTrue,
        reason: 'Enter deliberately does not consume one-shot shift',
      );
      expect(controller.activeModifiers, contains(ModifierType.shift));
    });

    test('caps lock, shift tap and keymap change clear the sticky marker', () {
      final events = <LayeredKeyboardEvent>[];
      const replacementKeymap = KeyboardKeymap(
        name: 'replacement',
        layers: {'default': KeyboardLayer(name: 'default', rows: [])},
        defaultLayerName: 'default',
      );
      final controller = LayeredKeyboardController(
        keymap: keymap,
        latchModifiers: true,
        onKeyEvent: events.add,
      );
      addTearDown(controller.dispose);

      controller.tapKey(shiftModifierKey);
      controller.tapKey(capsKey);
      expect(controller.isCapsLocked, isTrue);
      expect(controller.isShifted, isFalse);
      controller.tapKey(capsKey);
      expect(controller.isCapsLocked, isFalse);
      controller.tapKey(charKey);
      expect(events.where(_isCharacterTap).last.character, 'a');

      controller.tapKey(shiftModifierKey);
      controller.tapKey(shiftKey);
      expect(controller.isShifted, isFalse);
      controller.tapKey(charKey);
      expect(events.where(_isCharacterTap).last.character, 'a');

      controller.tapKey(shiftModifierKey);
      controller.keymap = replacementKeymap;
      controller.tapKey(charKey);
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

      controller.tapKey(charKey);
      expect(calls, hasLength(1));

      controller.dispose();

      controller.tapKey(charKey);
      controller.pressKey(charKey);
      controller.releaseKey(charKey);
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
      controller.tapKey(charKey);
      controller.pressKey(charKey);
      controller.releaseKey(charKey);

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
      controller.tapKey(charKey);
      expect(calls, isEmpty);
    });
  });
}
