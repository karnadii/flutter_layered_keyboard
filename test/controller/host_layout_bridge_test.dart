import 'package:flutter/foundation.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';

import '../devices/device_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeEmulationScheduler scheduler;
  late EmulatedDevices devices;
  late List<EmulatedDeviceEvent> events;

  EmulatedDevices createDevices({HostKeyboardLayout? hostLayout}) =>
      EmulatedDevices(
        keyboard: EmulatedKeyboardConfig(hostLayout: hostLayout),
        clock: scheduler,
        scheduler: scheduler,
      );

  KeyboardKeymap keymapOf(KeyBinding binding) => KeyboardKeymap(
    name: 'test',
    defaultLayerName: 'default',
    layers: {
      'default': KeyboardLayer.rows('default', [
        [binding],
      ]),
    },
  );

  LayeredKeyboardController controllerFor(
    KeyBinding binding, {
    KeyboardOutput? output,
  }) {
    final controller = LayeredKeyboardController(
      keymap: keymapOf(binding),
      devices: devices,
      output: output,
    );
    addTearDown(controller.dispose);
    return controller;
  }

  List<String> keyEdges() => [
    for (final event in events.whereType<EmulatedKeyEvent>())
      '${event.isPressed ? "down" : "up"} '
          '${(event.key.usbHidUsage & 0xFFFF).toRadixString(16)}',
  ];

  KeyBinding firstKey(LayeredKeyboardController controller) =>
      controller.keymap.defaultLayer.bindings.values.single;

  setUp(() {
    scheduler = FakeEmulationScheduler();
    devices = createDevices(hostLayout: HostKeyboardLayout.us);
    events = recordEvents(devices);
  });

  tearDown(() => devices.dispose());

  group('characters on the host', () {
    test('a character key types its key on the tap', () {
      final controller = controllerFor(
        const KeyBinding(action: KeyboardAction.character('a')),
      );
      final key = firstKey(controller);

      controller.pressKey(key);
      expect(keyEdges(), isEmpty);

      controller.tapKey(key);
      scheduler.advance(const Duration(milliseconds: 10));
      controller.releaseKey(key);

      expect(keyEdges(), ['down 4', 'up 4']);
    });

    test('a capital adds Shift around the key', () {
      final controller = controllerFor(
        const KeyBinding(action: KeyboardAction.character('A')),
      );
      final key = firstKey(controller);

      controller.tapKey(key);
      scheduler.advance(const Duration(milliseconds: 10));

      expect(keyEdges(), ['down e1', 'down 4', 'up 4', 'up e1']);
    });

    test('a symbol types the key and Shift that make it', () {
      final controller = controllerFor(
        const KeyBinding(action: KeyboardAction.character('!')),
      );
      final key = firstKey(controller);

      controller.tapKey(key);
      scheduler.advance(const Duration(milliseconds: 10));

      expect(keyEdges(), ['down e1', 'down 1e', 'up 1e', 'up e1']);
    });

    test('a text macro types one character after another', () {
      final controller = controllerFor(
        const KeyBinding(action: KeyboardAction.macro('hi!')),
      );
      final key = firstKey(controller);

      controller.tapKey(key);
      expect(keyEdges(), ['down b']);
      scheduler.advance(const Duration(milliseconds: 10));
      expect(keyEdges(), ['down b', 'up b', 'down c']);
      scheduler.advance(const Duration(milliseconds: 10));
      expect(keyEdges(), [
        'down b',
        'up b',
        'down c',
        'up c',
        'down e1',
        'down 1e',
      ]);
      scheduler.advance(const Duration(milliseconds: 10));
      expect(keyEdges(), [
        'down b',
        'up b',
        'down c',
        'up c',
        'down e1',
        'down 1e',
        'up 1e',
        'up e1',
      ]);
    });

    test('a character the layout cannot type is dropped whole', () {
      final logs = <String>[];
      final original = debugPrint;
      debugPrint = (message, {wrapWidth}) => logs.add(message ?? '');
      addTearDown(() => debugPrint = original);

      final controller = controllerFor(
        const KeyBinding(action: KeyboardAction.character('é')),
      );

      controller.tapKey(firstKey(controller));

      expect(events.whereType<EmulatedKeyEvent>(), isEmpty);
      expect(logs.single, contains('cannot type "é"'));
    });

    test('a macro with one untypeable character sends nothing', () {
      final logs = <String>[];
      final original = debugPrint;
      debugPrint = (message, {wrapWidth}) => logs.add(message ?? '');
      addTearDown(() => debugPrint = original);

      final controller = controllerFor(
        const KeyBinding(action: KeyboardAction.macro('abé')),
      );

      controller.tapKey(firstKey(controller));

      expect(events.whereType<EmulatedKeyEvent>(), isEmpty);
      expect(logs.single, contains('cannot type "abé"'));
    });

    test('without a layout, characters stay dropped', () {
      devices.dispose();
      devices = createDevices();
      events = recordEvents(devices);

      final controller = controllerFor(
        const KeyBinding(action: KeyboardAction.character('a')),
      );

      controller.tapKey(firstKey(controller));

      expect(events.whereType<EmulatedKeyEvent>(), isEmpty);
    });
  });

  group('Shift and Caps Lock', () {
    test('the local Shift turns the next character into a capital', () {
      final controller = controllerFor(
        const KeyBinding(action: KeyboardAction.character('a')),
        output: KeyboardOutput.both,
      );
      final key = firstKey(controller);

      controller.tapKey(const KeyBinding(action: KeyboardAction.shift()));
      expect(controller.isShifted, isTrue);

      controller.tapKey(key);
      scheduler.advance(const Duration(milliseconds: 10));

      expect(keyEdges(), ['down e1', 'down 4', 'up 4', 'up e1']);
      expect(controller.isShifted, isFalse);
    });

    test('a Shift tap latches in device output when a layout is set', () {
      final controller = controllerFor(
        const KeyBinding(action: KeyboardAction.shift()),
      );

      controller.tapKey(firstKey(controller));

      expect(controller.isShifted, isTrue);
      expect(controller.isCapsLocked, isFalse);
    });

    test('Caps Lock stays with the host', () {
      final controller = controllerFor(
        const KeyBinding(action: KeyboardAction.character('a')),
        output: KeyboardOutput.both,
      );
      final key = firstKey(controller);

      controller.setCapsLock(true);
      controller.tapKey(key);
      scheduler.advance(const Duration(milliseconds: 10));

      // The host flips the letter itself, so a Shift would flip it back.
      expect(keyEdges(), ['down 4', 'up 4']);
    });
  });

  group('both output', () {
    test('types the character once, not once per output', () {
      final controller = controllerFor(
        const KeyBinding(action: KeyboardAction.character('a')),
        output: KeyboardOutput.both,
      );
      final key = firstKey(controller);

      controller.tapKey(key);
      scheduler.advance(const Duration(milliseconds: 10));

      expect(keyEdges(), ['down 4', 'up 4']);
    });
  });

  group('sensor taps', () {
    test('a tapped character types it once', () {
      final controller = controllerFor(
        const KeyBinding(action: KeyboardAction.character('a')),
        output: KeyboardOutput.both,
      );
      final key = firstKey(controller);

      controller.tapKeyForOutput(key);
      scheduler.advance(const Duration(milliseconds: 10));

      expect(keyEdges(), ['down 4', 'up 4']);
    });
  });
}
