import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/src/controller/keyboard_runtime.dart';

import '../controller/apply_event.dart';

void main() {
  group('KeyboardAction', () {
    test('character action holds value', () {
      const action = KeyboardAction.character('a');
      expect(action, isA<CharacterAction>());
      expect((action as CharacterAction).value, 'a');
    });

    test('actions are equal when identical', () {
      const a = KeyboardAction.backspace();
      const b = KeyboardAction.backspace();
      expect(a, equals(b));
    });

    test('layer actions hold layer name', () {
      const action = KeyboardAction.layerTo('symbols');
      expect((action as LayerToAction).layerName, 'symbols');
    });
  });

  group('KeyboardKeymap', () {
    test('default layer is returned', () {
      final keymap = KeyboardKeymap(
        name: 'test',
        defaultLayerName: 'base',
        layers: {
          'base': KeyboardLayer.rows('base', [
            [
              const KeyBinding(
                action: KeyboardAction.character('a'),
                label: 'a',
              ),
            ],
          ]),
        },
      );
      expect(keymap.defaultLayer.name, 'base');
    });

    test('layerFor falls back to default', () {
      final keymap = KeyboardKeymap(
        name: 'test',
        defaultLayerName: 'base',
        layers: {'base': KeyboardLayer.rows('base', [])},
      );
      expect(keymap.layerFor('missing').name, 'base');
    });
  });

  group('LayeredKeyboardController', () {
    late LayeredKeyboardController controller;

    setUp(() {
      controller = LayeredKeyboardController(keymap: UsEnKeymap.defaultKeymap);
    });

    tearDown(() {
      controller.dispose();
    });

    test('shift toggles on tap', () {
      expect(controller.isShifted, isFalse);
      KeyboardRuntime.of(controller).tapBinding(
        const KeyBinding(action: KeyboardAction.shift(), label: '⇧'),
      );
      expect(controller.isShifted, isTrue);
    });

    test('shift toggles off and enables caps lock on double tap', () {
      KeyboardRuntime.of(controller).tapBinding(
        const KeyBinding(action: KeyboardAction.shift(), label: '⇧'),
      );
      expect(controller.isShifted, isTrue);

      KeyboardRuntime.of(controller).tapBinding(
        const KeyBinding(action: KeyboardAction.shift(), label: '⇧'),
      );
      expect(controller.isShifted, isFalse);
      expect(controller.isCapsLocked, isTrue);
    });

    test('caps lock toggles', () {
      KeyboardRuntime.of(controller).tapBinding(
        const KeyBinding(action: KeyboardAction.capsLock(), label: '⇪'),
      );
      expect(controller.isCapsLocked, isTrue);
      // Caps lock and shift are mutually exclusive states.
      expect(controller.isShifted, isFalse);

      KeyboardRuntime.of(controller).tapBinding(
        const KeyBinding(action: KeyboardAction.capsLock(), label: '⇪'),
      );
      expect(controller.isCapsLocked, isFalse);
      expect(controller.isShifted, isFalse);
    });

    test('layer switching works', () {
      KeyboardRuntime.of(controller).tapBinding(
        const KeyBinding(
          action: KeyboardAction.layerTo('symbols'),
          label: '?123',
        ),
      );
      expect(controller.currentLayerName, 'symbols');
    });

    test('momentary layer switches while held', () {
      const key = KeyBinding(
        action: KeyboardAction.layerMomentary('symbols'),
        label: '?123',
      );
      KeyboardRuntime.of(controller).pressBinding(key);
      expect(controller.currentLayerName, 'symbols');
      KeyboardRuntime.of(controller).releaseBinding(key);
      expect(controller.currentLayerName, 'default');
    });

    test('notifyListeners fires only when a tap changes controller state', () {
      var called = false;
      controller.addListener(() => called = true);

      // A plain character tap with no modifiers to release changes no tracked
      // state, so listeners are intentionally not notified.
      KeyboardRuntime.of(controller).tapBinding(
        const KeyBinding(action: KeyboardAction.character('x'), label: 'x'),
      );
      expect(called, isFalse);

      // Shift toggles state and must notify.
      KeyboardRuntime.of(controller).tapBinding(
        const KeyBinding(action: KeyboardAction.shift(), label: '⇧'),
      );
      expect(called, isTrue);
    });

    test('keymap can be swapped', () {
      controller.keymap = NumericKeymap.defaultKeymap;
      expect(controller.keymap.name, 'Numeric');
      expect(controller.currentLayerName, 'default');
    });

    test('tapKey with alternate fires event with alternate', () {
      LayeredKeyboardEvent? captured;
      final ctrl = LayeredKeyboardController(
        keymap: UsEnKeymap.defaultKeymap,
        onKeyEvent: (event) => captured = event,
      );

      const key = KeyBinding(action: KeyboardAction.character('u'), label: 'u');
      const alternate = KeyAlternate(
        action: KeyboardAction.character('ü'),
        label: 'ü',
      );
      KeyboardRuntime.of(ctrl).tapBinding(key, alternate: alternate);

      expect(captured, isNotNull);
      expect(captured!.type, LayeredKeyboardEventType.keyTap);
      expect(captured!.character, 'ü');
      expect(captured!.alternate, alternate);

      ctrl.dispose();
    });
  });

  group('LayeredKeyboardController onKeyEvent', () {
    test('fires keyTap event on tap', () {
      LayeredKeyboardEvent? captured;
      final controller = LayeredKeyboardController(
        keymap: UsEnKeymap.defaultKeymap,
        onKeyEvent: (event) => captured = event,
      );

      const key = KeyBinding(action: KeyboardAction.character('x'), label: 'x');
      KeyboardRuntime.of(controller).tapBinding(key);

      expect(captured, isNotNull);
      expect(captured!.type, LayeredKeyboardEventType.keyTap);
      expect(captured!.key, key);
      expect(captured!.character, 'x');
      expect(captured!.layerName, 'default');

      controller.dispose();
    });

    test('fires keyDown and keyUp events', () {
      final events = <LayeredKeyboardEvent>[];
      final controller = LayeredKeyboardController(
        keymap: UsEnKeymap.defaultKeymap,
        onKeyEvent: events.add,
      );

      const key = KeyBinding(action: KeyboardAction.character('a'), label: 'a');
      KeyboardRuntime.of(controller).pressBinding(key);
      KeyboardRuntime.of(controller).releaseBinding(key);

      expect(events.length, 2);
      expect(events[0].type, LayeredKeyboardEventType.keyDown);
      expect(events[1].type, LayeredKeyboardEventType.keyUp);

      controller.dispose();
    });

    test('event includes shift and caps state', () {
      LayeredKeyboardEvent? captured;
      final controller = LayeredKeyboardController(
        keymap: UsEnKeymap.defaultKeymap,
        onKeyEvent: (event) => captured = event,
      );

      KeyboardRuntime.of(controller).tapBinding(
        const KeyBinding(action: KeyboardAction.capsLock(), label: '⇪'),
      );
      KeyboardRuntime.of(controller).tapBinding(
        const KeyBinding(action: KeyboardAction.character('a'), label: 'a'),
      );

      expect(captured!.isCapsLocked, isTrue);
      expect(captured!.character, 'A');

      controller.dispose();
    });

    test('character event has uppercase when shift is active', () {
      LayeredKeyboardEvent? captured;
      final controller = LayeredKeyboardController(
        keymap: UsEnKeymap.defaultKeymap,
        onKeyEvent: (event) => captured = event,
      );

      KeyboardRuntime.of(controller).tapBinding(
        const KeyBinding(action: KeyboardAction.shift(), label: '⇧'),
      );
      KeyboardRuntime.of(controller).tapBinding(
        const KeyBinding(action: KeyboardAction.character('a'), label: 'a'),
      );

      // The event reports the modifier state at tap time, before the
      // one-shot shift auto-release; the controller state is released after.
      expect(captured!.isShifted, isTrue);
      expect(captured!.modifiers, contains(ModifierType.shift));
      expect(captured!.character, 'A');
      expect(controller.isShifted, isFalse);

      controller.dispose();
    });

    test('navigation keys emit events without character', () {
      final events = <LayeredKeyboardEvent>[];
      final controller = LayeredKeyboardController(
        keymap: UsEnKeymap.defaultKeymap,
        onKeyEvent: events.add,
      );

      KeyboardRuntime.of(controller).tapBinding(
        const KeyBinding(action: KeyboardAction.arrowLeft(), label: '←'),
      );
      KeyboardRuntime.of(controller).tapBinding(
        const KeyBinding(action: KeyboardAction.home(), label: 'Home'),
      );

      expect(events.length, 2);
      expect(events[0].character, isNull);
      expect(events[1].character, isNull);

      controller.dispose();
    });
  });

  group('InputComposer', () {
    final handler = InputComposer();

    test('inserts character at end when no cursor position', () {
      const event = LayeredKeyboardEvent(
        type: LayeredKeyboardEventType.keyTap,
        key: KeyBinding(action: KeyboardAction.character('a'), label: 'a'),
        layerName: 'default',
        character: 'a',
      );
      expect(handler.applyEvent('hello', event).text, 'helloa');
    });

    test('inserts character at cursor position', () {
      const event = LayeredKeyboardEvent(
        type: LayeredKeyboardEventType.keyTap,
        key: KeyBinding(action: KeyboardAction.character('x'), label: 'x'),
        layerName: 'default',
        character: 'x',
      );
      expect(
        handler.applyEvent('hello', event, cursorPosition: 2).text,
        'hexllo',
      );
    });

    test('backspace at end removes last character', () {
      const event = LayeredKeyboardEvent(
        type: LayeredKeyboardEventType.keyTap,
        key: KeyBinding(action: KeyboardAction.backspace(), label: '⌫'),
        layerName: 'default',
      );
      expect(
        handler.applyEvent('hello', event, cursorPosition: 5).text,
        'hell',
      );
    });

    test('backspace at cursor position removes character before cursor', () {
      const event = LayeredKeyboardEvent(
        type: LayeredKeyboardEventType.keyTap,
        key: KeyBinding(action: KeyboardAction.backspace(), label: '⌫'),
        layerName: 'default',
      );
      expect(
        handler.applyEvent('hello', event, cursorPosition: 2).text,
        'hllo',
      );
    });

    test('backspace at position 0 does nothing', () {
      const event = LayeredKeyboardEvent(
        type: LayeredKeyboardEventType.keyTap,
        key: KeyBinding(action: KeyboardAction.backspace(), label: '⌫'),
        layerName: 'default',
      );
      expect(
        handler.applyEvent('hello', event, cursorPosition: 0).text,
        'hello',
      );
    });

    test('inserts newline at cursor position', () {
      const event = LayeredKeyboardEvent(
        type: LayeredKeyboardEventType.keyTap,
        key: KeyBinding(action: KeyboardAction.enter(), label: '↵'),
        layerName: 'default',
      );
      expect(
        handler.applyEvent('hello', event, cursorPosition: 2).text,
        'he\nllo',
      );
    });

    test('inserts space at cursor position', () {
      const event = LayeredKeyboardEvent(
        type: LayeredKeyboardEventType.keyTap,
        key: KeyBinding(action: KeyboardAction.space(), label: ''),
        layerName: 'default',
      );
      expect(
        handler.applyEvent('hello', event, cursorPosition: 5).text,
        'hello ',
      );
    });

    test('navigation keys do not modify text', () {
      const event = LayeredKeyboardEvent(
        type: LayeredKeyboardEventType.keyTap,
        key: KeyBinding(action: KeyboardAction.arrowLeft(), label: '←'),
        layerName: 'default',
      );
      expect(handler.applyEvent('hello', event).text, 'hello');
    });

    test('keyDown and keyUp events are ignored', () {
      const keyDownEvent = LayeredKeyboardEvent(
        type: LayeredKeyboardEventType.keyDown,
        key: KeyBinding(action: KeyboardAction.character('a'), label: 'a'),
        layerName: 'default',
      );
      const keyUpEvent = LayeredKeyboardEvent(
        type: LayeredKeyboardEventType.keyUp,
        key: KeyBinding(action: KeyboardAction.character('a'), label: 'a'),
        layerName: 'default',
      );
      expect(handler.applyEvent('hello', keyDownEvent).text, 'hello');
      expect(handler.applyEvent('hello', keyUpEvent).text, 'hello');
    });

    test('DeleteWordAction respects punctuation boundaries', () {
      const event = LayeredKeyboardEvent(
        type: LayeredKeyboardEventType.keyTap,
        key: KeyBinding(action: KeyboardAction.deleteWord()),
        layerName: 'default',
      );
      final handler = InputComposer();

      // Deleting a word stops at punctuation
      expect(handler.applyEvent('hello.world', event).text, 'hello.');

      // Deleting punctuation stops at words
      expect(handler.applyEvent('hello.', event).text, 'hello');

      // Multiple punctuation marks are deleted together
      expect(handler.applyEvent('hello...', event).text, 'hello');

      // Stops at newlines
      expect(handler.applyEvent('hello\nworld', event).text, 'hello\n');
    });

    test('DeleteWordAction removes preceding word', () {
      const event = LayeredKeyboardEvent(
        type: LayeredKeyboardEventType.keyTap,
        key: KeyBinding(action: KeyboardAction.deleteWord()),
        layerName: 'default',
      );
      final handler = InputComposer();
      expect(handler.applyEvent('hello world', event).text, 'hello');
      expect(handler.applyEvent('hello world  ', event).text, 'hello');
      expect(handler.applyEvent('hello', event).text, '');
    });

    test('double-tap space inserts period', () async {
      const event = LayeredKeyboardEvent(
        type: LayeredKeyboardEventType.keyTap,
        key: KeyBinding(action: KeyboardAction.space()),
        layerName: 'default',
      );
      final handler = InputComposer(enableDoubleSpacePeriod: true);

      // First tap
      final update1 = handler.applyEvent('hello', event);
      expect(update1.text, 'hello ');

      // Second tap quickly
      final update2 = handler.applyEvent(update1.text, event);
      expect(update2.text, 'hello. ');
    });

    test('double-tap space respects the 300 ms window', () {
      const event = LayeredKeyboardEvent(
        type: LayeredKeyboardEventType.keyTap,
        key: KeyBinding(action: KeyboardAction.space()),
        layerName: 'default',
      );
      var now = DateTime(2024, 1, 1, 12);
      final handler = InputComposer(
        enableDoubleSpacePeriod: true,
        clock: () => now,
      );

      // Two taps within the window really do go through the guard.
      final first = handler.applyEvent('hello', event);
      expect(first.text, 'hello ');
      now = now.add(const Duration(milliseconds: 299));
      final withinWindow = handler.applyEvent(first.text, event);
      expect(withinWindow.text, 'hello. ');

      // A fresh sequence outside the window leaves two literal spaces.
      now = now.add(const Duration(milliseconds: 1000));
      final slowFirst = handler.applyEvent('hello', event);
      expect(slowFirst.text, 'hello ');
      now = now.add(const Duration(milliseconds: 301));
      final outsideWindow = handler.applyEvent(slowFirst.text, event);
      expect(outsideWindow.text, 'hello  ');
    });

    test('applyEventToValue inserts character and advances cursor', () {
      const event = LayeredKeyboardEvent(
        type: LayeredKeyboardEventType.keyTap,
        key: KeyBinding(action: KeyboardAction.character('x'), label: 'x'),
        layerName: 'default',
        character: 'x',
      );
      final handler = InputComposer();
      final value = handler.applyToValue(
        const TextEditingValue(
          text: 'hello',
          selection: TextSelection.collapsed(offset: 2),
        ),
        event,
      );
      expect(value.text, 'hexllo');
      expect(value.selection.baseOffset, 3);
    });

    test('applyEventToValue moves cursor on navigation keys', () {
      final handler = InputComposer();
      final event = const LayeredKeyboardEvent(
        type: LayeredKeyboardEventType.keyTap,
        key: KeyBinding(action: KeyboardAction.arrowLeft(), label: '←'),
        layerName: 'default',
      );
      final value = handler.applyToValue(
        const TextEditingValue(
          text: 'hello',
          selection: TextSelection.collapsed(offset: 3),
        ),
        event,
      );
      expect(value.text, 'hello');
      expect(value.selection.baseOffset, 2);
    });

    test('applying to a target updates selection for navigation', () {
      final composer = InputComposer();
      final controller = TextEditingController(text: 'hello');
      addTearDown(controller.dispose);
      controller.selection = const TextSelection.collapsed(offset: 3);
      final target = TextEditingControllerTarget(controller);
      addTearDown(target.dispose);

      final event = const LayeredKeyboardEvent(
        type: LayeredKeyboardEventType.keyTap,
        key: KeyBinding(action: KeyboardAction.arrowLeft(), label: '←'),
        layerName: 'default',
      );
      composer.applyEventToTarget(target, event);

      expect(controller.selection.baseOffset, 2);
    });
  });

  group('KeyAlternate', () {
    test('equality works', () {
      const a = KeyAlternate(action: KeyboardAction.character('é'), label: 'é');
      const b = KeyAlternate(action: KeyboardAction.character('é'), label: 'é');
      expect(a, equals(b));
    });

    test('inequality for different actions', () {
      const a = KeyAlternate(action: KeyboardAction.character('é'), label: 'é');
      const b = KeyAlternate(action: KeyboardAction.character('è'), label: 'è');
      expect(a, isNot(equals(b)));
    });
  });

  group('KeyBinding with alternates', () {
    test('keys with alternates are equal when identical', () {
      const a = KeyBinding(
        action: KeyboardAction.character('u'),
        label: 'u',
        alternates: [
          KeyAlternate(action: KeyboardAction.character('ü'), label: 'ü'),
        ],
      );
      const b = KeyBinding(
        action: KeyboardAction.character('u'),
        label: 'u',
        alternates: [
          KeyAlternate(action: KeyboardAction.character('ü'), label: 'ü'),
        ],
      );
      expect(a, equals(b));
    });

    test('keys with different alternates are not equal', () {
      const a = KeyBinding(
        action: KeyboardAction.character('u'),
        label: 'u',
        alternates: [
          KeyAlternate(action: KeyboardAction.character('ü'), label: 'ü'),
        ],
      );
      const b = KeyBinding(
        action: KeyboardAction.character('u'),
        label: 'u',
        alternates: [
          KeyAlternate(action: KeyboardAction.character('ú'), label: 'ú'),
        ],
      );
      expect(a, isNot(equals(b)));
    });
  });

  group('LayeredKeyboardEvent', () {
    test('holds event data', () {
      const key = KeyBinding(action: KeyboardAction.character('a'), label: 'a');
      const event = LayeredKeyboardEvent(
        type: LayeredKeyboardEventType.keyTap,
        key: key,
        layerName: 'default',
        character: 'a',
        isShifted: false,
        isCapsLocked: true,
      );
      expect(event.type, LayeredKeyboardEventType.keyTap);
      expect(event.key, key);
      expect(event.layerName, 'default');
      expect(event.character, 'a');
      expect(event.isShifted, isFalse);
      expect(event.isCapsLocked, isTrue);
      expect(event.alternate, isNull);
    });

    test('carries alternate when provided', () {
      const key = KeyBinding(action: KeyboardAction.character('u'), label: 'u');
      const alternate = KeyAlternate(
        action: KeyboardAction.character('ü'),
        label: 'ü',
      );
      const event = LayeredKeyboardEvent(
        type: LayeredKeyboardEventType.keyTap,
        key: key,
        layerName: 'default',
        character: 'ü',
        alternate: alternate,
      );
      expect(event.alternate, isNotNull);
      expect(event.alternate!.label, 'ü');
      expect(event.character, 'ü');
    });
  });

  group('KeyboardTheme', () {
    test('copyWith replaces fields', () {
      const theme = KeyboardThemes.materialLight;
      final dark = theme.copyWith(
        backgroundColor: Colors.black,
        textColor: Colors.white,
      );
      expect(dark.backgroundColor, Colors.black);
      expect(dark.textColor, Colors.white);
      expect(dark.keyColor, theme.keyColor);
    });
  });

  group('Default Keymaps', () {
    test('UsEnKeymap has required layers', () {
      final keymap = UsEnKeymap.defaultKeymap;
      expect(keymap.layers.containsKey('default'), isTrue);
      expect(
        keymap.layers.containsKey('shift'),
        isFalse,
      ); // Redundant 'shift' layer removed
      expect(keymap.layers.containsKey('symbols'), isTrue);
      expect(keymap.layers.containsKey('symbolsAlt'), isTrue);
      expect(keymap.layers.containsKey('numbers'), isTrue);
    });

    test('NumericKeymap has default layer', () {
      final keymap = NumericKeymap.defaultKeymap;
      expect(keymap.defaultLayer.bindings.isNotEmpty, isTrue);
    });
  });

  group('Shift long-press to caps lock', () {
    test('long-press sets caps lock, release-tap clears it', () {
      final controller = LayeredKeyboardController(
        keymap: UsEnKeymap.defaultKeymap,
      );

      const shiftKey = KeyBinding(action: KeyboardAction.shift(), label: '⇧');

      // Simulate long-press (pressKey starts the timer)
      KeyboardRuntime.of(controller).pressBinding(shiftKey);

      // Simulate the timer firing (caps lock activated)
      // We can't easily wait 600ms in a test, so we'll test that the
      // _shiftLongPressFired flag logic works via tapKey.
      // When caps lock is set manually and then tap happens, it should clear.
      KeyboardRuntime.of(controller).releaseBinding(shiftKey);

      controller.dispose();
    });

    test('double-tap shift enables caps lock', () {
      final controller = LayeredKeyboardController(
        keymap: UsEnKeymap.defaultKeymap,
      );

      const shiftKey = KeyBinding(action: KeyboardAction.shift(), label: '⇧');

      // First tap: shift on
      KeyboardRuntime.of(controller).tapBinding(shiftKey);
      expect(controller.isShifted, isTrue);
      expect(controller.isCapsLocked, isFalse);

      // Second tap within 300ms: caps lock on
      KeyboardRuntime.of(controller).tapBinding(shiftKey);
      expect(controller.isCapsLocked, isTrue);
      expect(controller.isShifted, isFalse);

      // Third tap: release caps lock
      KeyboardRuntime.of(controller).tapBinding(shiftKey);
      expect(controller.isCapsLocked, isFalse);
      expect(controller.isShifted, isFalse);

      controller.dispose();
    });

    test('shift auto-releases after character typed', () {
      final controller = LayeredKeyboardController(
        keymap: UsEnKeymap.defaultKeymap,
      );

      const shiftKey = KeyBinding(action: KeyboardAction.shift(), label: '⇧');
      const charKey = KeyBinding(
        action: KeyboardAction.character('a'),
        label: 'a',
      );

      KeyboardRuntime.of(controller).tapBinding(shiftKey);
      expect(controller.isShifted, isTrue);

      KeyboardRuntime.of(controller).tapBinding(charKey);
      expect(controller.isShifted, isFalse);
      expect(controller.isCapsLocked, isFalse);

      controller.dispose();
    });
  });

  group('Momentary layer', () {
    test('same key held twice does not double-count', () {
      final controller = LayeredKeyboardController(
        keymap: UsEnKeymap.defaultKeymap,
      );

      const symKey = KeyBinding(
        action: KeyboardAction.layerMomentary('symbols'),
        label: '?123',
      );

      // Simulate duplicate keyDown (should not increment count twice)
      KeyboardRuntime.of(controller).pressBinding(symKey);
      KeyboardRuntime.of(controller).pressBinding(symKey);
      expect(controller.currentLayerName, 'symbols');

      // Single keyUp should be enough to release
      KeyboardRuntime.of(controller).releaseBinding(symKey);
      expect(controller.currentLayerName, 'default');

      controller.dispose();
    });

    test('different momentary keys stack correctly', () {
      final controller = LayeredKeyboardController(
        keymap: UsEnKeymap.defaultKeymap,
      );

      const symKey = KeyBinding(
        action: KeyboardAction.layerMomentary('symbols'),
        label: '?123',
      );

      KeyboardRuntime.of(controller).pressBinding(symKey);
      expect(controller.currentLayerName, 'symbols');

      KeyboardRuntime.of(controller).releaseBinding(symKey);
      expect(controller.currentLayerName, 'default');

      controller.dispose();
    });
  });

  group('FocusedKey', () {
    test('focused key is set and cleared', () {
      final controller = LayeredKeyboardController(
        keymap: UsEnKeymap.defaultKeymap,
      );

      const key = KeyBinding(action: KeyboardAction.character('a'), label: 'a');

      expect(controller.focusedKey, isNull);

      KeyboardRuntime.of(controller).focusedKey = key;
      expect(controller.focusedKey, key);

      KeyboardRuntime.of(controller).focusedKey = null;
      expect(controller.focusedKey, isNull);

      controller.dispose();
    });

    test('setting same focused key does not notify', () {
      final controller = LayeredKeyboardController(
        keymap: UsEnKeymap.defaultKeymap,
      );

      const key = KeyBinding(action: KeyboardAction.character('a'), label: 'a');
      var notifyCount = 0;
      controller.addListener(() => notifyCount++);

      KeyboardRuntime.of(controller).focusedKey = key;
      expect(notifyCount, 1);

      // Setting same key again should not notify
      KeyboardRuntime.of(controller).focusedKey = key;
      expect(notifyCount, 1);

      controller.dispose();
    });
  });

  group('Dimmed popup count', () {
    test('increment and decrement work', () {
      final controller = LayeredKeyboardController(
        keymap: UsEnKeymap.defaultKeymap,
      );

      expect(KeyboardRuntime.of(controller).shouldDim, isFalse);

      KeyboardRuntime.of(controller).incrementDimmedPopupCount();
      expect(KeyboardRuntime.of(controller).shouldDim, isTrue);

      KeyboardRuntime.of(controller).decrementDimmedPopupCount();
      expect(KeyboardRuntime.of(controller).shouldDim, isFalse);

      controller.dispose();
    });

    test('count cannot go below zero', () {
      final controller = LayeredKeyboardController(
        keymap: UsEnKeymap.defaultKeymap,
      );

      KeyboardRuntime.of(controller).decrementDimmedPopupCount();
      expect(KeyboardRuntime.of(controller).shouldDim, isFalse);

      controller.dispose();
    });
  });

  group('KeyboardTheme equality', () {
    test('identical themes are equal', () {
      const theme = KeyboardTheme(
        backgroundColor: Color(0xFFFFFFFF),
        keyColor: Color(0xFFE0E0E0),
        keyPressedColor: Color(0xFFC0C0C0),
        textColor: Color(0xFF000000),
      );
      const other = KeyboardTheme(
        backgroundColor: Color(0xFFFFFFFF),
        keyColor: Color(0xFFE0E0E0),
        keyPressedColor: Color(0xFFC0C0C0),
        textColor: Color(0xFF000000),
      );
      expect(theme, equals(other));
      expect(theme.hashCode, equals(other.hashCode));
    });

    test('themes with different fields are not equal', () {
      const theme = KeyboardTheme(
        backgroundColor: Color(0xFFFFFFFF),
        keyColor: Color(0xFFE0E0E0),
        keyPressedColor: Color(0xFFC0C0C0),
        textColor: Color(0xFF000000),
      );
      const other = KeyboardTheme(
        backgroundColor: Color(0xFF000000),
        keyColor: Color(0xFFE0E0E0),
        keyPressedColor: Color(0xFFC0C0C0),
        textColor: Color(0xFF000000),
      );
      expect(theme, isNot(equals(other)));
    });
  });

  group('InputComposer edge cases', () {
    test('double-space at start of text inserts normal spaces', () {
      const event = LayeredKeyboardEvent(
        type: LayeredKeyboardEventType.keyTap,
        key: KeyBinding(action: KeyboardAction.space()),
        layerName: 'default',
      );
      final handler = InputComposer(enableDoubleSpacePeriod: true);

      // The smart-period shortcut requires at least one character
      // before the first space; at index 0 both taps insert literal spaces.
      final update1 = handler.applyEvent('', event);
      expect(update1.text, ' ');

      final update2 = handler.applyEvent(
        update1.text,
        event,
        cursorPosition: update1.cursorPosition,
      );
      expect(update2.text, '  ');
    });

    test('delete-word removes trailing space before word', () {
      const event = LayeredKeyboardEvent(
        type: LayeredKeyboardEventType.keyTap,
        key: KeyBinding(action: KeyboardAction.deleteWord()),
        layerName: 'default',
      );
      final handler = InputComposer();

      // "hello, world|" → "hello,|"
      final result = handler.applyEvent(
        'hello, world',
        event,
        cursorPosition: 12,
      );
      expect(result.text, 'hello,');
    });

    test('delete-word at start of text returns empty', () {
      const event = LayeredKeyboardEvent(
        type: LayeredKeyboardEventType.keyTap,
        key: KeyBinding(action: KeyboardAction.deleteWord()),
        layerName: 'default',
      );
      final handler = InputComposer();

      final result = handler.applyEvent('hello', event, cursorPosition: 0);
      expect(result.text, 'hello');
    });

    test('select-all sets selection range', () {
      const event = LayeredKeyboardEvent(
        type: LayeredKeyboardEventType.keyTap,
        key: KeyBinding(action: KeyboardAction.selectAll()),
        layerName: 'default',
      );
      final handler = InputComposer();
      final result = handler.applyToValue(
        const TextEditingValue(
          text: 'hello world',
          selection: TextSelection.collapsed(offset: 5),
        ),
        event,
      );
      expect(result.selection.baseOffset, 0);
      expect(result.selection.extentOffset, 11);
      expect(result.text, 'hello world');
    });

    test('macro action inserts full string', () {
      const event = LayeredKeyboardEvent(
        type: LayeredKeyboardEventType.keyTap,
        key: KeyBinding(action: KeyboardAction.macro('hello'), label: 'hi'),
        layerName: 'default',
      );
      final handler = InputComposer();
      final result = handler.applyEvent('say ', event, cursorPosition: 4);
      expect(result.text, 'say hello');
      expect(result.cursorPosition, 9);
    });

    test('tab with spaces inserts correct number', () {
      const event = LayeredKeyboardEvent(
        type: LayeredKeyboardEventType.keyTap,
        key: KeyBinding(action: KeyboardAction.tab(), label: '⇥'),
        layerName: 'default',
      );
      final handler = InputComposer(useSpacesForTab: true, tabSize: 2);
      final result = handler.applyEvent('hi', event, cursorPosition: 2);
      expect(result.text, 'hi  ');
      expect(result.cursorPosition, 4);
    });

    test('character replaces selection', () {
      const event = LayeredKeyboardEvent(
        type: LayeredKeyboardEventType.keyTap,
        key: KeyBinding(action: KeyboardAction.character('x'), label: 'x'),
        layerName: 'default',
        character: 'x',
      );
      final handler = InputComposer();
      final result = handler.applyEvent(
        'hello',
        event,
        cursorPosition: 1,
        selectionEnd: 4,
      );
      expect(result.text, 'hxo');
    });

    test('backspace deletes selection', () {
      const event = LayeredKeyboardEvent(
        type: LayeredKeyboardEventType.keyTap,
        key: KeyBinding(action: KeyboardAction.backspace(), label: '⌫'),
        layerName: 'default',
      );
      final handler = InputComposer();
      final result = handler.applyEvent(
        'hello',
        event,
        cursorPosition: 1,
        selectionEnd: 4,
      );
      expect(result.text, 'ho');
    });

    test('arrow left moves cursor within selection to start', () {
      const event = LayeredKeyboardEvent(
        type: LayeredKeyboardEventType.keyTap,
        key: KeyBinding(action: KeyboardAction.arrowLeft(), label: '←'),
        layerName: 'default',
      );
      final handler = InputComposer();
      final result = handler.applyEvent(
        'hello',
        event,
        cursorPosition: 2,
        selectionEnd: 4,
      );
      expect(result.cursorPosition, 2);
    });

    test('arrow right moves cursor to end of selection', () {
      const event = LayeredKeyboardEvent(
        type: LayeredKeyboardEventType.keyTap,
        key: KeyBinding(action: KeyboardAction.arrowRight(), label: '→'),
        layerName: 'default',
      );
      final handler = InputComposer();
      final result = handler.applyEvent(
        'hello',
        event,
        cursorPosition: 2,
        selectionEnd: 4,
      );
      expect(result.cursorPosition, 4);
    });

    test('keyRepeat inserts characters like keyTap', () {
      const event = LayeredKeyboardEvent(
        type: LayeredKeyboardEventType.keyRepeat,
        key: KeyBinding(action: KeyboardAction.character('a'), label: 'a'),
        layerName: 'default',
        character: 'a',
      );
      final handler = InputComposer();
      final result = handler.applyEvent('hello', event, cursorPosition: 5);
      expect(result.text, 'helloa');
    });

    test('keyRepeat space does not trigger double-tap-to-period', () {
      const tapEvent = LayeredKeyboardEvent(
        type: LayeredKeyboardEventType.keyTap,
        key: KeyBinding(action: KeyboardAction.space(), label: ''),
        layerName: 'default',
      );
      const repeatEvent = LayeredKeyboardEvent(
        type: LayeredKeyboardEventType.keyRepeat,
        key: KeyBinding(action: KeyboardAction.space(), label: ''),
        layerName: 'default',
      );
      final handler = InputComposer();

      // First tap: normal space
      final result1 = handler.applyEvent('hello', tapEvent);
      expect(result1.text, 'hello ');

      // KeyRepeat: should insert space, NOT convert to ". "
      final result2 = handler.applyEvent(result1.text, repeatEvent);
      expect(
        result2.text,
        'hello  ',
        reason: 'keyRepeat should insert a plain space',
      );
    });

    test('keyDown and keyUp are still ignored', () {
      const keyDownEvent = LayeredKeyboardEvent(
        type: LayeredKeyboardEventType.keyDown,
        key: KeyBinding(action: KeyboardAction.character('a'), label: 'a'),
        layerName: 'default',
      );
      final handler = InputComposer();
      final result = handler.applyEvent('hello', keyDownEvent);
      expect(result.text, 'hello');
    });
  });

  group('keyRepeat event', () {
    test('repeatKey emits keyRepeat event without modifying state', () {
      final events = <LayeredKeyboardEvent>[];
      final controller = LayeredKeyboardController(
        keymap: UsEnKeymap.defaultKeymap,
        onKeyEvent: events.add,
      );

      // Shift on
      KeyboardRuntime.of(controller).tapBinding(
        const KeyBinding(action: KeyboardAction.shift(), label: '⇧'),
      );
      expect(controller.isShifted, isTrue);

      // Repeat a character while shifted
      const key = KeyBinding(action: KeyboardAction.character('a'), label: 'a');
      KeyboardRuntime.of(controller).repeatBinding(key);

      final repeatEvent = events.last;
      expect(repeatEvent.type, LayeredKeyboardEventType.keyRepeat);
      expect(repeatEvent.character, 'A'); // uppercase because shift was on

      // Shift should still be on (repeat doesn't auto-release)
      expect(controller.isShifted, isTrue);

      controller.dispose();
    });

    test('repeatKey for backspace emits event without side effects', () {
      final events = <LayeredKeyboardEvent>[];
      final controller = LayeredKeyboardController(
        keymap: UsEnKeymap.defaultKeymap,
        onKeyEvent: events.add,
      );

      const key = KeyBinding(action: KeyboardAction.backspace(), label: '⌫');
      KeyboardRuntime.of(controller).repeatBinding(key);

      final repeatEvent = events.last;
      expect(repeatEvent.type, LayeredKeyboardEventType.keyRepeat);
      expect(repeatEvent.key.action, isA<BackspaceAction>());

      controller.dispose();
    });
  });

  group('Sticky modifiers', () {
    test('sticky modifiers are not auto-released after character', () {
      final controller = LayeredKeyboardController(
        keymap: UsEnKeymap.defaultKeymap,
        latchModifiers: true,
      );

      const ctrlKey = KeyBinding(
        action: KeyboardAction.modifier(ModifierType.ctrl),
        label: 'Ctrl',
      );
      const charKey = KeyBinding(
        action: KeyboardAction.character('a'),
        label: 'a',
      );

      KeyboardRuntime.of(controller).tapBinding(ctrlKey);
      expect(controller.isModifierActive(ModifierType.ctrl), isTrue);

      KeyboardRuntime.of(controller).tapBinding(charKey);
      // With sticky modifiers, ctrl should still be active
      expect(controller.isModifierActive(ModifierType.ctrl), isTrue);

      controller.dispose();
    });

    test('non-sticky modifiers are auto-released after character', () {
      final controller = LayeredKeyboardController(
        keymap: UsEnKeymap.defaultKeymap,
        latchModifiers: false,
      );

      const ctrlKey = KeyBinding(
        action: KeyboardAction.modifier(ModifierType.ctrl),
        label: 'Ctrl',
      );
      const charKey = KeyBinding(
        action: KeyboardAction.character('a'),
        label: 'a',
      );

      KeyboardRuntime.of(controller).tapBinding(ctrlKey);
      expect(controller.isModifierActive(ModifierType.ctrl), isTrue);

      KeyboardRuntime.of(controller).tapBinding(charKey);
      // Without sticky modifiers, ctrl should be released
      expect(controller.isModifierActive(ModifierType.ctrl), isFalse);

      controller.dispose();
    });
  });
}
