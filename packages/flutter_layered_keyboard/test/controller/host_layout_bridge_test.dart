import 'package:fake_async/fake_async.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/src/controller/keyboard_runtime.dart';
import 'package:flutter_test/flutter_test.dart';

import '../devices/fake_device_output.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeDeviceOutput output;

  FakeDeviceOutput createOutput({HostKeyboardLayout? hostLayout}) =>
      FakeDeviceOutput(hostLayout: hostLayout);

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
    KeyboardOutput? initialOutput,
  }) {
    final controller = LayeredKeyboardController(
      keymap: keymapOf(binding),
      deviceOutput: output,
      output: initialOutput,
    );
    addTearDown(controller.dispose);
    return controller;
  }

  List<String> keyEdges() => [
    for (final event in output.keyEvents)
      '${event.isPressed ? "down" : "up"} '
          '${(event.key.usbHidUsage & 0xFFFF).toRadixString(16)}',
  ];

  KeyBinding firstKey(LayeredKeyboardController controller) =>
      controller.keymap.defaultLayer.bindings.values.single;

  setUp(() {
    output = createOutput(hostLayout: HostKeyboardLayout.us);
  });

  tearDown(() => output.dispose());

  group('characters on the host', () {
    test('a character key types its key on the tap', () {
      fakeAsync((async) {
        final controller = controllerFor(
          const KeyBinding(action: KeyboardAction.character('a')),
        );
        final key = firstKey(controller);

        KeyboardRuntime.of(controller).pressBinding(key);
        expect(keyEdges(), isEmpty);

        KeyboardRuntime.of(controller).tapBinding(key);
        async.elapse(const Duration(milliseconds: 10));
        KeyboardRuntime.of(controller).releaseBinding(key);

        expect(keyEdges(), ['down 4', 'up 4']);
      });
    });

    test('a capital adds Shift around the key', () {
      fakeAsync((async) {
        final controller = controllerFor(
          const KeyBinding(action: KeyboardAction.character('A')),
        );
        final key = firstKey(controller);

        KeyboardRuntime.of(controller).tapBinding(key);
        async.elapse(const Duration(milliseconds: 10));

        expect(keyEdges(), ['down e1', 'down 4', 'up 4', 'up e1']);
      });
    });

    test('a symbol types the key and Shift that make it', () {
      fakeAsync((async) {
        final controller = controllerFor(
          const KeyBinding(action: KeyboardAction.character('!')),
        );
        final key = firstKey(controller);

        KeyboardRuntime.of(controller).tapBinding(key);
        async.elapse(const Duration(milliseconds: 10));

        expect(keyEdges(), ['down e1', 'down 1e', 'up 1e', 'up e1']);
      });
    });

    test('a text macro types one character after another', () {
      fakeAsync((async) {
        final controller = controllerFor(
          const KeyBinding(action: KeyboardAction.macro('hi!')),
        );
        final key = firstKey(controller);

        KeyboardRuntime.of(controller).tapBinding(key);
        expect(keyEdges(), ['down b']);
        async.elapse(const Duration(milliseconds: 10));
        expect(keyEdges(), ['down b', 'up b', 'down c']);
        async.elapse(const Duration(milliseconds: 10));
        expect(keyEdges(), [
          'down b',
          'up b',
          'down c',
          'up c',
          'down e1',
          'down 1e',
        ]);
        async.elapse(const Duration(milliseconds: 10));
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
    });

    test('a character the layout cannot type is dropped whole', () {
      final logs = <String>[];
      final original = debugPrint;
      debugPrint = (message, {wrapWidth}) => logs.add(message ?? '');
      addTearDown(() => debugPrint = original);

      final controller = controllerFor(
        const KeyBinding(action: KeyboardAction.character('é')),
      );

      KeyboardRuntime.of(controller).tapBinding(firstKey(controller));

      expect(output.keyEvents, isEmpty);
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

      KeyboardRuntime.of(controller).tapBinding(firstKey(controller));

      expect(output.keyEvents, isEmpty);
      expect(logs.single, contains('cannot type "abé"'));
    });

    test('without a layout, characters stay dropped', () {
      output.dispose();
      output = createOutput();

      final controller = controllerFor(
        const KeyBinding(action: KeyboardAction.character('a')),
      );

      KeyboardRuntime.of(controller).tapBinding(firstKey(controller));

      expect(output.keyEvents, isEmpty);
    });
  });

  group('Shift and Caps Lock', () {
    test('the local Shift turns the next character into a capital', () {
      fakeAsync((async) {
        final controller = controllerFor(
          const KeyBinding(action: KeyboardAction.character('a')),
          initialOutput: KeyboardOutput.both,
        );
        final key = firstKey(controller);

        KeyboardRuntime.of(
          controller,
        ).tapBinding(const KeyBinding(action: KeyboardAction.shift()));
        expect(controller.isShifted, isTrue);

        KeyboardRuntime.of(controller).tapBinding(key);
        async.elapse(const Duration(milliseconds: 10));

        expect(keyEdges(), ['down e1', 'down 4', 'up 4', 'up e1']);
        expect(controller.isShifted, isFalse);
      });
    });

    test('a Shift tap latches in device output when a layout is set', () {
      final controller = controllerFor(
        const KeyBinding(action: KeyboardAction.shift()),
      );

      KeyboardRuntime.of(controller).tapBinding(firstKey(controller));

      expect(controller.isShifted, isTrue);
      expect(controller.isCapsLocked, isFalse);
    });

    test('Caps Lock stays with the host', () {
      fakeAsync((async) {
        final controller = controllerFor(
          const KeyBinding(action: KeyboardAction.character('a')),
          initialOutput: KeyboardOutput.both,
        );
        final key = firstKey(controller);

        controller.setCapsLock(true);
        KeyboardRuntime.of(controller).tapBinding(key);
        async.elapse(const Duration(milliseconds: 10));

        // The host flips the letter itself, so a Shift would flip it back.
        expect(keyEdges(), ['down 4', 'up 4']);
      });
    });
  });

  group('both output', () {
    test('types the character once, not once per output', () {
      fakeAsync((async) {
        final controller = controllerFor(
          const KeyBinding(action: KeyboardAction.character('a')),
          initialOutput: KeyboardOutput.both,
        );
        final key = firstKey(controller);

        KeyboardRuntime.of(controller).tapBinding(key);
        async.elapse(const Duration(milliseconds: 10));

        expect(keyEdges(), ['down 4', 'up 4']);
      });
    });
  });

  group('sensor taps', () {
    test('a tapped character types it once', () {
      fakeAsync((async) {
        final controller = controllerFor(
          const KeyBinding(action: KeyboardAction.character('a')),
          initialOutput: KeyboardOutput.both,
        );
        final key = firstKey(controller);

        KeyboardRuntime.of(controller).tapBindingForOutput(key);
        async.elapse(const Duration(milliseconds: 10));

        expect(keyEdges(), ['down 4', 'up 4']);
      });
    });
  });
}
