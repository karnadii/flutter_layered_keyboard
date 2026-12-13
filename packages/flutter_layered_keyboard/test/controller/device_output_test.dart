import 'package:fake_async/fake_async.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/src/controller/keyboard_runtime.dart';
import 'package:flutter_test/flutter_test.dart';

import '../devices/fake_device_output.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeDeviceOutput output;

  FakeDeviceOutput createOutput({
    bool mouse = true,
    bool gamepad = true,
    bool touchpad = true,
  }) => FakeDeviceOutput(
    mouseButtons: mouse ? 5 : 0,
    hasGamepad: gamepad,
    hasTouchpad: touchpad,
  );

  Keymap keymapOf(KeyBinding binding) => Keymap(
    name: 'test',
    defaultLayerName: 'default',
    layers: [
      KeyboardLayer.rows('default', [
        [binding],
      ]),
    ],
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

  setUp(() {
    output = createOutput();
  });

  tearDown(() => output.dispose());

  group('output', () {
    test('defaults to text input without an output', () {
      final controller = LayeredKeyboardController(
        keymap: keymapOf(const KeyBinding(action: KeyboardAction.enter())),
      );
      addTearDown(controller.dispose);

      expect(controller.output, KeyboardOutput.textInput);
      expect(controller.deviceOutput, isNull);
    });

    test('defaults to device output with one', () {
      final controller = controllerFor(
        const KeyBinding(action: KeyboardAction.enter()),
      );
      expect(controller.output, KeyboardOutput.emulatedDevices);
    });

    test('an explicit output wins', () {
      final controller = controllerFor(
        const KeyBinding(action: KeyboardAction.enter()),
        initialOutput: KeyboardOutput.both,
      );
      expect(controller.output, KeyboardOutput.both);
    });

    test('setting a device output without an output throws', () {
      final controller = LayeredKeyboardController(
        keymap: keymapOf(const KeyBinding(action: KeyboardAction.enter())),
      );
      addTearDown(controller.dispose);

      expect(
        () => controller.output = KeyboardOutput.emulatedDevices,
        throwsStateError,
      );
      expect(() => controller.output = KeyboardOutput.both, throwsStateError);
      expect(controller.output, KeyboardOutput.textInput);
    });

    test('changes at runtime', () {
      final controller = controllerFor(
        const KeyBinding(action: KeyboardAction.enter()),
        initialOutput: KeyboardOutput.textInput,
      );
      var notified = 0;
      controller.addListener(() => notified++);

      controller.output = KeyboardOutput.both;

      expect(controller.output, KeyboardOutput.both);
      expect(notified, 1);
    });
  });

  group('explicit device actions', () {
    test('drive the devices in text output', () {
      final binding = const KeyBinding(
        action: KeyboardAction.deviceKey(PhysicalKeyboardKey.keyA),
      );
      final controller = controllerFor(
        binding,
        initialOutput: KeyboardOutput.textInput,
      );

      KeyboardRuntime.of(controller).pressBinding(binding);
      KeyboardRuntime.of(controller).releaseBinding(binding);

      expect(keyEdges(), ['down 4', 'up 4']);
    });

    test('drive the mouse, gamepad and touchpad', () {
      final controller = controllerFor(
        const KeyBinding(action: KeyboardAction.mouseButton(MouseButton.left)),
        initialOutput: KeyboardOutput.textInput,
      );
      final gamepad = controllerFor(
        const KeyBinding(
          action: KeyboardAction.gamepadButton(GamepadButton.south),
        ),
        initialOutput: KeyboardOutput.textInput,
      );
      final touchpad = controllerFor(
        const KeyBinding(action: KeyboardAction.touchpadClick()),
        initialOutput: KeyboardOutput.textInput,
      );

      KeyboardRuntime.of(
        controller,
      ).pressBinding(controller.keymap.defaultLayer.bindings.values.first);
      KeyboardRuntime.of(
        controller,
      ).releaseBinding(controller.keymap.defaultLayer.bindings.values.first);
      final south = gamepad.keymap.defaultLayer.bindings.values.first;
      KeyboardRuntime.of(gamepad).pressBinding(south);
      KeyboardRuntime.of(gamepad).releaseBinding(south);
      final click = touchpad.keymap.defaultLayer.bindings.values.first;
      KeyboardRuntime.of(touchpad).pressBinding(click);
      expect(output.isTouchpadButtonPressed, isTrue);
      KeyboardRuntime.of(touchpad).releaseBinding(click);
      expect(output.isTouchpadButtonPressed, isFalse);

      expect(
        output.mouseButtonEvents.map(
          (event) => '${event.button.name} ${event.isPressed}',
        ),
        ['left true', 'left false'],
      );
      expect(
        output.gamepadButtonEvents.map(
          (event) => '${event.button.name} ${event.isPressed}',
        ),
        ['south true', 'south false'],
      );
      expect(output.isTouchpadButtonPressed, isFalse);
    });

    test('a touchpad click falls back to the left mouse button', () {
      output.dispose();
      output = createOutput(touchpad: false);
      final binding = const KeyBinding(action: KeyboardAction.touchpadClick());
      final controller = controllerFor(binding);

      KeyboardRuntime.of(controller).pressBinding(binding);
      expect(output.heldMouseButtons, [MouseButton.left]);
      KeyboardRuntime.of(controller).releaseBinding(binding);
      expect(output.mouseButtonEvents, hasLength(2));
    });
  });

  group('custom device actions', () {
    List<String> customEdges() => [
      for (final event in output.customActionEvents)
        '${event.action.runtimeType} ${event.isDown ? 'down' : 'up'}',
    ];

    test('press and release reach the output in device output', () {
      final binding = const KeyBinding(action: _BeaconAction());
      final controller = controllerFor(binding);

      KeyboardRuntime.of(controller).pressBinding(binding);
      expect(customEdges(), ['_BeaconAction down']);
      KeyboardRuntime.of(controller).releaseBinding(binding);
      expect(customEdges(), ['_BeaconAction down', '_BeaconAction up']);
    });

    test('text output keeps them ordinary custom actions', () {
      final binding = const KeyBinding(action: _BeaconAction());
      final controller = controllerFor(
        binding,
        initialOutput: KeyboardOutput.textInput,
      );
      final activations = <LayeredKeyboardEvent>[];
      controller.addActivationListener(activations.add);

      KeyboardRuntime.of(controller).pressBinding(binding);
      KeyboardRuntime.of(controller).tapBinding(binding);
      KeyboardRuntime.of(controller).releaseBinding(binding);

      expect(output.customActionEvents, isEmpty);
      expect(activations.single.effectiveAction, isA<_BeaconAction>());
    });

    test('a plain custom action never reaches the output', () {
      final binding = const KeyBinding(action: KeyboardAction.custom('beacon'));
      final controller = controllerFor(binding);

      KeyboardRuntime.of(controller).pressBinding(binding);
      KeyboardRuntime.of(controller).tapBinding(binding);
      KeyboardRuntime.of(controller).releaseBinding(binding);

      expect(output.customActionEvents, isEmpty);
    });

    test('a tap reaches the output and the activation listeners', () {
      fakeAsync((async) {
        final binding = const KeyBinding(action: _BeaconAction());
        final controller = controllerFor(
          binding,
          initialOutput: KeyboardOutput.both,
        );
        final activations = <LayeredKeyboardEvent>[];
        controller.addActivationListener(activations.add);

        controller.tapBinding(binding);
        expect(customEdges(), ['_BeaconAction down']);
        async.elapse(const Duration(milliseconds: 20));

        expect(customEdges(), ['_BeaconAction down', '_BeaconAction up']);
        expect(activations.single.effectiveAction, isA<_BeaconAction>());
      });
    });

    test('a hold-tap hold reaches the output on hold and release', () {
      final binding = const KeyBinding(
        action: KeyboardAction.holdTap(
          tap: KeyboardAction.space(),
          hold: _BeaconAction(),
        ),
      );
      final controller = controllerFor(binding);
      const hold = _BeaconAction();

      KeyboardRuntime.of(controller).activateHold(binding, hold);
      expect(customEdges(), ['_BeaconAction down']);
      KeyboardRuntime.of(controller).releaseHold(binding, hold);
      expect(customEdges(), ['_BeaconAction down', '_BeaconAction up']);
    });

    test('a macro step reaches the output', () {
      fakeAsync((async) {
        final binding = const KeyBinding(
          action: KeyboardAction.macroSequence([
            _BeaconAction(),
            KeyboardAction.deviceKey(PhysicalKeyboardKey.keyA),
          ]),
        );
        final controller = controllerFor(binding);

        KeyboardRuntime.of(controller).tapBinding(binding);
        async.elapse(const Duration(milliseconds: 100));

        expect(customEdges(), ['_BeaconAction down', '_BeaconAction up']);
        expect(keyEdges(), ['down 4', 'up 4']);
      });
    });

    test('a sensor tap reaches the output', () {
      fakeAsync((async) {
        final binding = const KeyBinding(action: _BeaconAction());
        final controller = controllerFor(binding);

        KeyboardRuntime.of(controller).tapBindingForOutput(binding);
        async.elapse(const Duration(milliseconds: 20));

        expect(customEdges(), ['_BeaconAction down', '_BeaconAction up']);
      });
    });
  });

  group('structural table', () {
    Future<List<String>> edgesFor(
      KeyboardAction action, {
      KeyboardOutput? initialOutput,
    }) async {
      output.keyEvents.clear();
      final binding = KeyBinding(action: action);
      final controller = controllerFor(binding, initialOutput: initialOutput);
      KeyboardRuntime.of(controller).pressBinding(binding);
      KeyboardRuntime.of(controller).releaseBinding(binding);
      controller.dispose();
      return keyEdges();
    }

    test('maps navigation and editing actions', () async {
      expect(await edgesFor(const KeyboardAction.enter()), [
        'down 28',
        'up 28',
      ]);
      expect(await edgesFor(const KeyboardAction.backspace()), [
        'down 2a',
        'up 2a',
      ]);
      expect(await edgesFor(const KeyboardAction.tab()), ['down 2b', 'up 2b']);
      expect(await edgesFor(const KeyboardAction.space()), [
        'down 2c',
        'up 2c',
      ]);
      expect(await edgesFor(const KeyboardAction.arrowLeft()), [
        'down 50',
        'up 50',
      ]);
      expect(await edgesFor(const KeyboardAction.arrowRight()), [
        'down 4f',
        'up 4f',
      ]);
      expect(await edgesFor(const KeyboardAction.arrowUp()), [
        'down 52',
        'up 52',
      ]);
      expect(await edgesFor(const KeyboardAction.arrowDown()), [
        'down 51',
        'up 51',
      ]);
      expect(await edgesFor(const KeyboardAction.home()), ['down 4a', 'up 4a']);
      expect(await edgesFor(const KeyboardAction.end()), ['down 4d', 'up 4d']);
      expect(await edgesFor(const KeyboardAction.pageUp()), [
        'down 4b',
        'up 4b',
      ]);
      expect(await edgesFor(const KeyboardAction.pageDown()), [
        'down 4e',
        'up 4e',
      ]);
      expect(await edgesFor(const KeyboardAction.capsLock()), [
        'down 39',
        'up 39',
      ]);
    });

    test('maps deleteWord, selectAll, undo and redo as Ctrl chords', () async {
      expect(await edgesFor(const KeyboardAction.deleteWord()), [
        'down e0',
        'down 2a',
        'up 2a',
        'up e0',
      ]);
      expect(await edgesFor(const KeyboardAction.selectAll()), [
        'down e0',
        'down 4',
        'up 4',
        'up e0',
      ]);
      expect(await edgesFor(const KeyboardAction.undo()), [
        'down e0',
        'down 1d',
        'up 1d',
        'up e0',
      ]);
      expect(await edgesFor(const KeyboardAction.redo()), [
        'down e0',
        'down 1c',
        'up 1c',
        'up e0',
      ]);
    });

    test('maps cut, copy and paste as Ctrl chords', () async {
      expect(await edgesFor(const KeyboardAction.cut()), [
        'down e0',
        'down 1b',
        'up 1b',
        'up e0',
      ]);
      expect(await edgesFor(const KeyboardAction.copy()), [
        'down e0',
        'down 6',
        'up 6',
        'up e0',
      ]);
      expect(await edgesFor(const KeyboardAction.paste()), [
        'down e0',
        'down 19',
        'up 19',
        'up e0',
      ]);
    });

    test('maps Shift and modifiers to the left keys', () async {
      expect(await edgesFor(const KeyboardAction.shift()), [
        'down e1',
        'up e1',
      ]);
      expect(await edgesFor(const KeyboardAction.modifier(ModifierType.ctrl)), [
        'down e0',
        'up e0',
      ]);
      expect(await edgesFor(const KeyboardAction.modifier(ModifierType.alt)), [
        'down e2',
        'up e2',
      ]);
      expect(await edgesFor(const KeyboardAction.modifier(ModifierType.meta)), [
        'down e3',
        'up e3',
      ]);
      expect(
        await edgesFor(const KeyboardAction.modifier(ModifierType.shift)),
        ['down e1', 'up e1'],
      );
    });

    test('Shift never turns into Caps Lock in device output', () {
      fakeAsync((async) {
        final binding = const KeyBinding(action: KeyboardAction.shift());
        final controller = controllerFor(binding);
        KeyboardRuntime.of(controller).pressBinding(binding);

        async.elapse(const Duration(seconds: 1));

        expect(controller.isCapsLocked, isFalse);
        expect(controller.isShifted, isFalse);
        KeyboardRuntime.of(controller).releaseBinding(binding);
        expect(keyEdges(), ['down e1', 'up e1']);
      });
    });

    test('text output sends nothing to the devices', () async {
      expect(
        await edgesFor(
          const KeyboardAction.enter(),
          initialOutput: KeyboardOutput.textInput,
        ),
        isEmpty,
      );
    });
  });

  group('dropped actions', () {
    test('characters and text macros warn in device output', () {
      final logs = <String>[];
      final original = debugPrint;
      debugPrint = (message, {wrapWidth}) => logs.add(message ?? '');
      addTearDown(() => debugPrint = original);

      final controller = controllerFor(
        const KeyBinding(action: KeyboardAction.character('a')),
      );
      final binding = controller.keymap.defaultLayer.bindings.values.first;
      KeyboardRuntime.of(controller).pressBinding(binding);
      KeyboardRuntime.of(controller).tapBinding(binding);
      KeyboardRuntime.of(controller).releaseBinding(binding);

      expect(logs, isNotEmpty);
      expect(logs.first, contains('dropped'));
      expect(output.keyEvents, isEmpty);
    });

    test('panel and dismiss actions still act locally', () {
      final logs = <String>[];
      final original = debugPrint;
      debugPrint = (message, {wrapWidth}) => logs.add(message ?? '');
      addTearDown(() => debugPrint = original);

      final controller = controllerFor(
        const KeyBinding(action: KeyboardAction.openPanel('symbols')),
      );
      final binding = controller.keymap.defaultLayer.bindings.values.first;
      KeyboardRuntime.of(controller).tapBinding(binding);

      expect(controller.panels.topPanelId, 'symbols');
      expect(logs, isNotEmpty);
    });
  });

  group('press tokens', () {
    test('a release after a keymap change sends the original action', () {
      final binding = const KeyBinding(
        action: KeyboardAction.deviceKey(PhysicalKeyboardKey.keyA),
      );
      final controller = controllerFor(binding);
      KeyboardRuntime.of(controller).pressBinding(binding);

      controller.keymap = keymapOf(
        const KeyBinding(
          action: KeyboardAction.deviceKey(PhysicalKeyboardKey.keyB),
        ),
      );
      KeyboardRuntime.of(controller).releaseBinding(binding);

      expect(keyEdges(), ['down 4', 'up 4']);
    });

    test('a release after an output change sends the original action', () {
      final binding = const KeyBinding(action: KeyboardAction.enter());
      final controller = controllerFor(binding);
      KeyboardRuntime.of(controller).pressBinding(binding);

      controller.output = KeyboardOutput.textInput;
      KeyboardRuntime.of(controller).releaseBinding(binding);

      expect(keyEdges(), ['down 28', 'up 28']);
    });

    test('a release after a Shift change sends the original action', () {
      final binding = const KeyBinding(action: KeyboardAction.shift());
      final controller = controllerFor(binding);
      KeyboardRuntime.of(controller).pressBinding(binding);

      controller.setCapsLock(true);
      KeyboardRuntime.of(controller).releaseBinding(binding);

      expect(keyEdges(), ['down e1', 'up e1']);
      expect(output.heldKeys, isEmpty);
    });

    test('two presses of one binding keep the key held until both release', () {
      final binding = const KeyBinding(
        action: KeyboardAction.deviceKey(PhysicalKeyboardKey.keyA),
      );
      final controller = controllerFor(binding);

      KeyboardRuntime.of(controller).pressBinding(binding);
      KeyboardRuntime.of(controller).pressBinding(binding);
      KeyboardRuntime.of(controller).releaseBinding(binding);

      expect(output.heldKeys, [PhysicalKeyboardKey.keyA]);
      KeyboardRuntime.of(controller).releaseBinding(binding);

      expect(output.heldKeys, isEmpty);
      expect(keyEdges(), ['down 4', 'up 4']);
    });
  });

  group('controller dispose', () {
    test('releases its presses on dispose', () {
      final binding = const KeyBinding(
        action: KeyboardAction.deviceKey(PhysicalKeyboardKey.keyA),
      );
      final controller = LayeredKeyboardController(
        keymap: keymapOf(binding),
        deviceOutput: output,
      );
      KeyboardRuntime.of(controller).pressBinding(binding);

      controller.dispose();

      expect(output.heldKeys, isEmpty);
      expect(keyEdges(), ['down 4', 'up 4']);
    });
  });

  group('validation', () {
    test('rejects a mouse action without a mouse', () {
      output.dispose();
      output = createOutput(mouse: false);

      expect(
        () => LayeredKeyboardController(
          keymap: keymapOf(
            const KeyBinding(
              action: KeyboardAction.mouseButton(MouseButton.left),
            ),
          ),
          deviceOutput: output,
        ),
        throwsA(
          isA<StateError>().having(
            (error) => error.message,
            'message',
            contains('mouse'),
          ),
        ),
      );
    });

    test('rejects a gamepad action without a gamepad', () {
      output.dispose();
      output = createOutput(gamepad: false);

      expect(
        () => LayeredKeyboardController(
          keymap: keymapOf(
            const KeyBinding(
              action: KeyboardAction.gamepadButton(GamepadButton.south),
            ),
          ),
          deviceOutput: output,
        ),
        throwsA(
          isA<StateError>().having(
            (error) => error.message,
            'message',
            contains('gamepad'),
          ),
        ),
      );
    });

    test('rejects a touchpad click without a touchpad or mouse', () {
      output.dispose();
      output = createOutput(mouse: false, touchpad: false);

      expect(
        () => LayeredKeyboardController(
          keymap: keymapOf(
            const KeyBinding(action: KeyboardAction.touchpadClick()),
          ),
          deviceOutput: output,
        ),
        throwsStateError,
      );
    });

    test('accepts a touchpad click with only a mouse', () {
      output.dispose();
      output = createOutput(touchpad: false);
      final controller = LayeredKeyboardController(
        keymap: keymapOf(
          const KeyBinding(action: KeyboardAction.touchpadClick()),
        ),
        deviceOutput: output,
      );
      addTearDown(controller.dispose);
    });

    test('validates a new keymap too', () {
      output.dispose();
      output = createOutput(gamepad: false);
      final controller = controllerFor(
        const KeyBinding(action: KeyboardAction.enter()),
      );

      expect(
        () => controller.keymap = keymapOf(
          const KeyBinding(
            action: KeyboardAction.gamepadButton(GamepadButton.south),
          ),
        ),
        throwsStateError,
      );
    });

    test('validates a hold-tap hold and macro steps', () {
      expect(
        () => LayeredKeyboardController(
          keymap: keymapOf(
            const KeyBinding(
              action: KeyboardAction.holdTap(
                tap: KeyboardAction.enter(),
                hold: KeyboardAction.mouseButton(MouseButton.left),
              ),
            ),
          ),
          deviceOutput: FakeDeviceOutput(),
        ),
        throwsStateError,
      );
    });
  });

  group('hold-tap', () {
    const binding = KeyBinding(
      action: KeyboardAction.holdTap(
        tap: KeyboardAction.deviceKey(PhysicalKeyboardKey.keyA),
        hold: KeyboardAction.mouseButton(MouseButton.left),
      ),
    );
    final hold = (binding.action as HoldTapAction).hold;

    test('a hold presses the hold action until release', () {
      final controller = controllerFor(binding);

      KeyboardRuntime.of(controller).pressBinding(binding);
      expect(output.keyEvents, isEmpty);
      KeyboardRuntime.of(controller).activateHold(binding, hold);

      expect(output.heldMouseButtons, [MouseButton.left]);
      KeyboardRuntime.of(controller).releaseHold(binding, hold);
      KeyboardRuntime.of(controller).releaseBinding(binding);

      expect(output.heldMouseButtons, isEmpty);
      expect(keyEdges(), isEmpty);
    });

    test('a hold of a key sends the key until release', () {
      const chordBinding = KeyBinding(
        action: KeyboardAction.holdTap(
          tap: KeyboardAction.enter(),
          hold: KeyboardAction.deviceKeyChord([
            PhysicalKeyboardKey.controlLeft,
            PhysicalKeyboardKey.keyC,
          ]),
        ),
      );
      final controller = controllerFor(chordBinding);
      final chordHold = (chordBinding.action as HoldTapAction).hold;

      KeyboardRuntime.of(controller).pressBinding(chordBinding);
      KeyboardRuntime.of(controller).activateHold(chordBinding, chordHold);
      expect(keyEdges(), ['down e0', 'down 6']);
      KeyboardRuntime.of(controller).releaseHold(chordBinding, chordHold);
      KeyboardRuntime.of(controller).releaseBinding(chordBinding);
      expect(keyEdges(), ['down e0', 'down 6', 'up 6', 'up e0']);
    });

    test('a synthetic tap holds the minimum duration', () {
      fakeAsync((async) {
        final controller = controllerFor(binding);

        KeyboardRuntime.of(controller).tapDeviceAction(
          const KeyboardAction.deviceKey(PhysicalKeyboardKey.keyA),
        );

        expect(keyEdges(), ['down 4']);
        async.elapse(const Duration(milliseconds: 10));
        expect(keyEdges(), ['down 4', 'up 4']);
      });
    });
  });

  group('macros', () {
    test('each step is held the minimum tap duration', () {
      fakeAsync((async) {
        final binding = const KeyBinding(
          action: KeyboardAction.macroSequence([
            KeyboardAction.deviceKey(PhysicalKeyboardKey.keyA),
            KeyboardAction.deviceKey(PhysicalKeyboardKey.keyB),
          ]),
        );
        final controller = controllerFor(binding);

        KeyboardRuntime.of(controller).pressBinding(binding);
        expect(keyEdges(), ['down 4']);
        async.elapse(const Duration(milliseconds: 10));
        expect(keyEdges(), ['down 4', 'up 4', 'down 5']);
        async.elapse(const Duration(milliseconds: 10));
        expect(keyEdges(), ['down 4', 'up 4', 'down 5', 'up 5']);
      });
    });

    test('a repeated key releases between its presses', () {
      fakeAsync((async) {
        final binding = const KeyBinding(
          action: KeyboardAction.macroSequence([
            KeyboardAction.deviceKey(PhysicalKeyboardKey.keyA),
            KeyboardAction.deviceKey(PhysicalKeyboardKey.keyA),
          ]),
        );
        final controller = controllerFor(binding);

        KeyboardRuntime.of(controller).pressBinding(binding);
        async.elapse(const Duration(milliseconds: 10));

        expect(keyEdges(), ['down 4', 'up 4', 'down 4']);
        async.elapse(const Duration(milliseconds: 10));
        expect(keyEdges(), ['down 4', 'up 4', 'down 4', 'up 4']);
      });
    });

    test('a delay step waits between steps', () {
      fakeAsync((async) {
        final binding = const KeyBinding(
          action: KeyboardAction.macroSequence([
            KeyboardAction.deviceKey(PhysicalKeyboardKey.keyA),
            KeyboardAction.delay(Duration(milliseconds: 100)),
            KeyboardAction.deviceKey(PhysicalKeyboardKey.keyB),
          ]),
        );
        final controller = controllerFor(binding);

        KeyboardRuntime.of(controller).pressBinding(binding);
        expect(keyEdges(), ['down 4']);
        async.elapse(const Duration(milliseconds: 10));
        expect(keyEdges(), ['down 4', 'up 4']);
        async.elapse(const Duration(milliseconds: 99));
        expect(keyEdges(), ['down 4', 'up 4'], reason: 'still waiting');
        async.elapse(const Duration(milliseconds: 1));
        expect(keyEdges(), ['down 4', 'up 4', 'down 5']);
        async.elapse(const Duration(milliseconds: 10));
        expect(keyEdges(), ['down 4', 'up 4', 'down 5', 'up 5']);
      });
    });

    test('a chord presses in order and releases in reverse', () {
      final binding = const KeyBinding(
        action: KeyboardAction.deviceKeyChord([
          PhysicalKeyboardKey.controlLeft,
          PhysicalKeyboardKey.keyC,
        ]),
      );
      final controller = controllerFor(binding);

      KeyboardRuntime.of(controller).pressBinding(binding);
      expect(keyEdges(), ['down e0', 'down 6']);
      KeyboardRuntime.of(controller).releaseBinding(binding);
      expect(keyEdges(), ['down e0', 'down 6', 'up 6', 'up e0']);
    });

    test('both output plays the device steps once', () {
      fakeAsync((async) {
        final binding = const KeyBinding(
          action: KeyboardAction.macroSequence([
            KeyboardAction.deviceKey(PhysicalKeyboardKey.keyA),
          ]),
        );
        final controller = controllerFor(
          binding,
          initialOutput: KeyboardOutput.both,
        );

        KeyboardRuntime.of(controller).pressBinding(binding);
        KeyboardRuntime.of(controller).tapBinding(binding);
        async.elapse(const Duration(milliseconds: 10));

        expect(keyEdges(), ['down 4', 'up 4']);
      });
    });
  });

  group('host LEDs', () {
    test('show the host Caps Lock without changing the local one', () {
      final controller = controllerFor(
        const KeyBinding(action: KeyboardAction.enter()),
      );
      expect(controller.isCapsLockShown, isFalse);

      output.setTargetLeds(const KeyboardLeds(isCapsLock: true));

      expect(controller.isCapsLockShown, isTrue);
      expect(controller.isCapsLocked, isFalse);
    });

    test('fall back to the local Caps Lock without host LEDs', () {
      final controller = controllerFor(
        const KeyBinding(action: KeyboardAction.enter()),
      );
      controller.setCapsLock(true);

      expect(controller.isCapsLockShown, isTrue);
    });

    test('are ignored by the indicator in text output', () {
      final controller = controllerFor(
        const KeyBinding(action: KeyboardAction.enter()),
        initialOutput: KeyboardOutput.textInput,
      );
      output.setTargetLeds(const KeyboardLeds(isCapsLock: true));

      expect(controller.isCapsLockShown, isFalse);
    });
  });

  group('keymap checks and notifications', () {
    test('a keymap with an invalid device key fails on construction', () {
      expect(
        () => LayeredKeyboardController(
          keymap: keymapOf(
            const KeyBinding(
              action: KeyboardAction.deviceKey(PhysicalKeyboardKey(0x00070001)),
            ),
          ),
          deviceOutput: output,
        ),
        throwsArgumentError,
      );
      expect(
        () => LayeredKeyboardController(
          keymap: keymapOf(
            const KeyBinding(action: KeyboardAction.deviceKeyChord([])),
          ),
          deviceOutput: output,
        ),
        throwsArgumentError,
      );
    });

    test('a sensor action with an invalid device key fails', () {
      Keymap wheelKeymap(KeyboardAction increase) => Keymap(
        name: 'test',
        defaultLayerName: 'default',
        layouts: const [
          KeyboardLayout(
            'sensors',
            RowNode([LayoutChild.flex(SensorSlot('wheel'), 1)]),
          ),
        ],
        layers: [
          KeyboardLayer(
            name: 'default',
            layoutId: 'sensors',
            bindings: const {},
            sensorBindings: {
              'wheel': StepBinding(
                increase: increase,
                decrease: const KeyboardAction.arrowDown(),
              ),
            },
          ),
        ],
        sensors: const {'wheel': WheelSensor()},
      );

      expect(
        () => LayeredKeyboardController(
          keymap: wheelKeymap(
            const KeyboardAction.deviceKey(PhysicalKeyboardKey(0x00070001)),
          ),
          deviceOutput: output,
        ),
        throwsArgumentError,
      );
      expect(
        LayeredKeyboardController(
          keymap: wheelKeymap(const KeyboardAction.arrowUp()),
          deviceOutput: output,
        ).dispose,
        returnsNormally,
      );
    });

    test('held keys do not notify, host LEDs do', () {
      final controller = controllerFor(
        const KeyBinding(
          action: KeyboardAction.deviceKey(PhysicalKeyboardKey.keyA),
        ),
      );
      var notifications = 0;
      controller.addListener(() => notifications++);
      output.pressKey(PhysicalKeyboardKey.keyB);
      output.releaseKey(PhysicalKeyboardKey.keyB);
      expect(notifications, 0);

      output.setTargetLeds(const KeyboardLeds(isCapsLock: true));
      expect(notifications, 1);
      expect(controller.isCapsLockShown, isTrue);
    });

    test('a long Shift press still turns on Caps Lock in both', () {
      fakeAsync((async) {
        const shift = KeyBinding(action: KeyboardAction.shift());
        final controller = LayeredKeyboardController(
          keymap: keymapOf(shift),
          deviceOutput: output,
          output: KeyboardOutput.both,
          shiftLongPressDuration: const Duration(milliseconds: 100),
        );
        final key = controller.currentLayer.bindings.values.single;
        KeyboardRuntime.of(controller).pressBinding(key);
        async.elapse(const Duration(milliseconds: 150));
        expect(controller.isCapsLocked, isTrue);
        KeyboardRuntime.of(controller).releaseBinding(key);
        controller.dispose();
      });
    });
  });
}

/// A host's own action that also drives the device output.
final class _BeaconAction extends CustomAction {
  const _BeaconAction();

  @override
  String get semanticLabel => 'Beacon';

  @override
  bool get isDeviceAction => true;
}
