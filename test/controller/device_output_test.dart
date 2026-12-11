import 'package:fake_async/fake_async.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';

import '../devices/device_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeEmulationScheduler scheduler;
  late EmulatedDevices devices;
  late List<EmulatedDeviceEvent> events;

  EmulatedDevices createDevices({
    bool mouse = true,
    bool gamepad = true,
    bool touchpad = true,
  }) => EmulatedDevices(
    mouse: mouse ? const EmulatedMouseConfig(buttons: 5) : null,
    gamepad: gamepad ? const EmulatedGamepadConfig() : null,
    touchpad: touchpad
        ? const EmulatedTouchpadConfig(widthMm: 100, heightMm: 65)
        : null,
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

  setUp(() {
    scheduler = FakeEmulationScheduler();
    devices = createDevices();
    events = recordEvents(devices);
  });

  tearDown(() => devices.dispose());

  group('output', () {
    test('defaults to text input without devices', () {
      final controller = LayeredKeyboardController(
        keymap: keymapOf(const KeyBinding(action: KeyboardAction.enter())),
      );
      addTearDown(controller.dispose);

      expect(controller.output, KeyboardOutput.textInput);
      expect(controller.devices, isNull);
    });

    test('defaults to the emulated devices with them', () {
      final controller = controllerFor(
        const KeyBinding(action: KeyboardAction.enter()),
      );
      expect(controller.output, KeyboardOutput.emulatedDevices);
    });

    test('an explicit output wins', () {
      final controller = controllerFor(
        const KeyBinding(action: KeyboardAction.enter()),
        output: KeyboardOutput.both,
      );
      expect(controller.output, KeyboardOutput.both);
    });

    test('setting a device output without devices throws', () {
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
        output: KeyboardOutput.textInput,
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
        action: KeyboardAction.key(PhysicalKeyboardKey.keyA),
      );
      final controller = controllerFor(
        binding,
        output: KeyboardOutput.textInput,
      );

      controller.pressKey(binding);
      controller.releaseKey(binding);

      expect(keyEdges(), ['down 4', 'up 4']);
    });

    test('drive the mouse, gamepad and touchpad', () {
      final controller = controllerFor(
        const KeyBinding(action: KeyboardAction.mouseButton(MouseButton.left)),
        output: KeyboardOutput.textInput,
      );
      final gamepad = controllerFor(
        const KeyBinding(
          action: KeyboardAction.gamepadButton(GamepadButton.south),
        ),
        output: KeyboardOutput.textInput,
      );
      final touchpad = controllerFor(
        const KeyBinding(action: KeyboardAction.touchpadClick()),
        output: KeyboardOutput.textInput,
      );

      controller.pressKey(controller.keymap.defaultLayer.bindings.values.first);
      controller.releaseKey(
        controller.keymap.defaultLayer.bindings.values.first,
      );
      final south = gamepad.keymap.defaultLayer.bindings.values.first;
      gamepad.pressKey(south);
      gamepad.releaseKey(south);
      final click = touchpad.keymap.defaultLayer.bindings.values.first;
      touchpad.pressKey(click);
      expect(devices.touchpad!.state.value.isButtonPressed, isTrue);
      touchpad.releaseKey(click);
      expect(devices.touchpad!.state.value.isButtonPressed, isFalse);

      expect(
        events.whereType<EmulatedMouseButtonEvent>().map(
          (event) => '${event.button.name} ${event.isPressed}',
        ),
        ['left true', 'left false'],
      );
      expect(
        events.whereType<EmulatedGamepadButtonEvent>().map(
          (event) => '${event.button.name} ${event.isPressed}',
        ),
        ['south true', 'south false'],
      );
      expect(devices.touchpad!.state.value.isButtonPressed, isFalse);
    });

    test('a touchpad click falls back to the left mouse button', () {
      devices.dispose();
      devices = createDevices(touchpad: false);
      events = recordEvents(devices);
      final binding = const KeyBinding(action: KeyboardAction.touchpadClick());
      final controller = controllerFor(binding);

      controller.pressKey(binding);
      expect(devices.mouse!.state.value.buttons, [MouseButton.left]);
      controller.releaseKey(binding);
      expect(events.whereType<EmulatedMouseButtonEvent>(), hasLength(2));
    });
  });

  group('structural table', () {
    Future<List<String>> edgesFor(
      KeyboardAction action, {
      KeyboardOutput? output,
    }) async {
      events.clear();
      final binding = KeyBinding(action: action);
      final controller = controllerFor(binding, output: output);
      controller.pressKey(binding);
      controller.releaseKey(binding);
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
        controller.pressKey(binding);

        async.elapse(const Duration(seconds: 1));

        expect(controller.isCapsLocked, isFalse);
        expect(controller.isShifted, isFalse);
        controller.releaseKey(binding);
        expect(keyEdges(), ['down e1', 'up e1']);
      });
    });

    test('text output sends nothing to the devices', () async {
      expect(
        await edgesFor(
          const KeyboardAction.enter(),
          output: KeyboardOutput.textInput,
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
      controller.pressKey(binding);
      controller.tapKey(binding);
      controller.releaseKey(binding);

      expect(logs, isNotEmpty);
      expect(logs.first, contains('dropped'));
      expect(events.whereType<EmulatedKeyEvent>(), isEmpty);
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
      controller.tapKey(binding);

      expect(controller.topPanelId, 'symbols');
      expect(logs, isNotEmpty);
    });
  });

  group('press tokens', () {
    test('a release after a keymap change sends the original action', () {
      final binding = const KeyBinding(
        action: KeyboardAction.key(PhysicalKeyboardKey.keyA),
      );
      final controller = controllerFor(binding);
      controller.pressKey(binding);

      controller.keymap = keymapOf(
        const KeyBinding(action: KeyboardAction.key(PhysicalKeyboardKey.keyB)),
      );
      controller.releaseKey(binding);

      expect(keyEdges(), ['down 4', 'up 4']);
    });

    test('a release after an output change sends the original action', () {
      final binding = const KeyBinding(action: KeyboardAction.enter());
      final controller = controllerFor(binding);
      controller.pressKey(binding);

      controller.output = KeyboardOutput.textInput;
      controller.releaseKey(binding);

      expect(keyEdges(), ['down 28', 'up 28']);
    });

    test('a release after a Shift change sends the original action', () {
      final binding = const KeyBinding(action: KeyboardAction.shift());
      final controller = controllerFor(binding);
      controller.pressKey(binding);

      controller.setCapsLock(true);
      controller.releaseKey(binding);

      expect(keyEdges(), ['down e1', 'up e1']);
      expect(devices.keyboard.state.value.heldKeys, isEmpty);
    });

    test('two presses of one binding keep the key held until both release', () {
      final binding = const KeyBinding(
        action: KeyboardAction.key(PhysicalKeyboardKey.keyA),
      );
      final controller = controllerFor(binding);

      controller.pressKey(binding);
      controller.pressKey(binding);
      controller.releaseKey(binding);

      expect(devices.keyboard.state.value.heldKeys, [PhysicalKeyboardKey.keyA]);
      controller.releaseKey(binding);

      expect(devices.keyboard.state.value.heldKeys, isEmpty);
      expect(keyEdges(), ['down 4', 'up 4']);
    });
  });

  group('controller dispose', () {
    test('detaches its source and releases its presses', () {
      final binding = const KeyBinding(
        action: KeyboardAction.key(PhysicalKeyboardKey.keyA),
      );
      final controller = LayeredKeyboardController(
        keymap: keymapOf(binding),
        devices: devices,
      );
      controller.pressKey(binding);

      controller.dispose();

      expect(devices.keyboard.state.value.heldKeys, isEmpty);
      expect(keyEdges(), ['down 4', 'up 4']);
    });
  });

  group('validation', () {
    test('rejects a mouse action without a mouse', () {
      devices.dispose();
      devices = createDevices(mouse: false);

      expect(
        () => LayeredKeyboardController(
          keymap: keymapOf(
            const KeyBinding(
              action: KeyboardAction.mouseButton(MouseButton.left),
            ),
          ),
          devices: devices,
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
      devices.dispose();
      devices = createDevices(gamepad: false);

      expect(
        () => LayeredKeyboardController(
          keymap: keymapOf(
            const KeyBinding(
              action: KeyboardAction.gamepadButton(GamepadButton.south),
            ),
          ),
          devices: devices,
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
      devices.dispose();
      devices = createDevices(mouse: false, touchpad: false);

      expect(
        () => LayeredKeyboardController(
          keymap: keymapOf(
            const KeyBinding(action: KeyboardAction.touchpadClick()),
          ),
          devices: devices,
        ),
        throwsStateError,
      );
    });

    test('accepts a touchpad click with only a mouse', () {
      devices.dispose();
      devices = createDevices(touchpad: false);
      final controller = LayeredKeyboardController(
        keymap: keymapOf(
          const KeyBinding(action: KeyboardAction.touchpadClick()),
        ),
        devices: devices,
      );
      addTearDown(controller.dispose);
    });

    test('validates a new keymap too', () {
      devices.dispose();
      devices = createDevices(gamepad: false);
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
      final bare = EmulatedDevices(keyboard: const EmulatedKeyboardConfig());
      addTearDown(bare.dispose);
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
          devices: bare,
        ),
        throwsStateError,
      );
    });
  });

  group('hold-tap', () {
    const binding = KeyBinding(
      action: KeyboardAction.holdTap(
        tap: KeyboardAction.key(PhysicalKeyboardKey.keyA),
        hold: KeyboardAction.mouseButton(MouseButton.left),
      ),
    );
    final hold = (binding.action as HoldTapAction).hold;

    test('a hold presses the hold action until release', () {
      final controller = controllerFor(binding);

      controller.pressKey(binding);
      expect(events, isEmpty);
      controller.activateHold(binding, hold);

      expect(devices.mouse!.state.value.buttons, [MouseButton.left]);
      controller.releaseHold(binding, hold);
      controller.releaseKey(binding);

      expect(devices.mouse!.state.value.buttons, isEmpty);
      expect(keyEdges(), isEmpty);
    });

    test('a hold of a key sends the key until release', () {
      const chordBinding = KeyBinding(
        action: KeyboardAction.holdTap(
          tap: KeyboardAction.enter(),
          hold: KeyboardAction.keyChord([
            PhysicalKeyboardKey.controlLeft,
            PhysicalKeyboardKey.keyC,
          ]),
        ),
      );
      final controller = controllerFor(chordBinding);
      final chordHold = (chordBinding.action as HoldTapAction).hold;

      controller.pressKey(chordBinding);
      controller.activateHold(chordBinding, chordHold);
      expect(keyEdges(), ['down e0', 'down 6']);
      controller.releaseHold(chordBinding, chordHold);
      controller.releaseKey(chordBinding);
      expect(keyEdges(), ['down e0', 'down 6', 'up 6', 'up e0']);
    });

    test('a synthetic tap holds the minimum duration', () {
      final controller = controllerFor(binding);

      controller.tapDeviceAction(
        const KeyboardAction.key(PhysicalKeyboardKey.keyA),
      );

      expect(keyEdges(), ['down 4']);
      scheduler.advance(const Duration(milliseconds: 10));
      expect(keyEdges(), ['down 4', 'up 4']);
    });
  });

  group('macros', () {
    test('each step is held the minimum tap duration', () {
      final binding = const KeyBinding(
        action: KeyboardAction.macroSequence([
          KeyboardAction.key(PhysicalKeyboardKey.keyA),
          KeyboardAction.key(PhysicalKeyboardKey.keyB),
        ]),
      );
      final controller = controllerFor(binding);

      controller.pressKey(binding);
      expect(keyEdges(), ['down 4']);
      scheduler.advance(const Duration(milliseconds: 10));
      expect(keyEdges(), ['down 4', 'up 4', 'down 5']);
      scheduler.advance(const Duration(milliseconds: 10));
      expect(keyEdges(), ['down 4', 'up 4', 'down 5', 'up 5']);
    });

    test('a repeated key releases between its presses', () {
      final binding = const KeyBinding(
        action: KeyboardAction.macroSequence([
          KeyboardAction.key(PhysicalKeyboardKey.keyA),
          KeyboardAction.key(PhysicalKeyboardKey.keyA),
        ]),
      );
      final controller = controllerFor(binding);

      controller.pressKey(binding);
      scheduler.advance(const Duration(milliseconds: 10));

      expect(keyEdges(), ['down 4', 'up 4', 'down 4']);
      scheduler.advance(const Duration(milliseconds: 10));
      expect(keyEdges(), ['down 4', 'up 4', 'down 4', 'up 4']);
    });

    test('a delay step waits between steps', () {
      final binding = const KeyBinding(
        action: KeyboardAction.macroSequence([
          KeyboardAction.key(PhysicalKeyboardKey.keyA),
          KeyboardAction.delay(Duration(milliseconds: 100)),
          KeyboardAction.key(PhysicalKeyboardKey.keyB),
        ]),
      );
      final controller = controllerFor(binding);

      controller.pressKey(binding);
      expect(keyEdges(), ['down 4']);
      scheduler.advance(const Duration(milliseconds: 10));
      expect(keyEdges(), ['down 4', 'up 4']);
      scheduler.advance(const Duration(milliseconds: 99));
      expect(keyEdges(), ['down 4', 'up 4'], reason: 'still waiting');
      scheduler.advance(const Duration(milliseconds: 1));
      expect(keyEdges(), ['down 4', 'up 4', 'down 5']);
      scheduler.advance(const Duration(milliseconds: 10));
      expect(keyEdges(), ['down 4', 'up 4', 'down 5', 'up 5']);
    });

    test('a chord presses in order and releases in reverse', () {
      final binding = const KeyBinding(
        action: KeyboardAction.keyChord([
          PhysicalKeyboardKey.controlLeft,
          PhysicalKeyboardKey.keyC,
        ]),
      );
      final controller = controllerFor(binding);

      controller.pressKey(binding);
      expect(keyEdges(), ['down e0', 'down 6']);
      controller.releaseKey(binding);
      expect(keyEdges(), ['down e0', 'down 6', 'up 6', 'up e0']);
    });

    test('both output plays the device steps once', () {
      final binding = const KeyBinding(
        action: KeyboardAction.macroSequence([
          KeyboardAction.key(PhysicalKeyboardKey.keyA),
        ]),
      );
      final controller = controllerFor(binding, output: KeyboardOutput.both);

      controller.pressKey(binding);
      controller.tapKey(binding);
      scheduler.advance(const Duration(milliseconds: 10));

      expect(keyEdges(), ['down 4', 'up 4']);
    });
  });

  group('host LEDs', () {
    test('show the host Caps Lock without changing the local one', () {
      final controller = controllerFor(
        const KeyBinding(action: KeyboardAction.enter()),
      );
      expect(controller.isCapsLockShown, isFalse);

      devices.keyboard.setHostLeds(const KeyboardLeds(isCapsLock: true));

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
        output: KeyboardOutput.textInput,
      );
      devices.keyboard.setHostLeds(const KeyboardLeds(isCapsLock: true));

      expect(controller.isCapsLockShown, isFalse);
    });
  });

  group('keymap checks and notifications', () {
    test('a keymap with an invalid device key fails on construction', () {
      expect(
        () => LayeredKeyboardController(
          keymap: keymapOf(
            const KeyBinding(
              action: KeyboardAction.key(PhysicalKeyboardKey(0x00070001)),
            ),
          ),
          devices: devices,
        ),
        throwsArgumentError,
      );
      expect(
        () => LayeredKeyboardController(
          keymap: keymapOf(
            const KeyBinding(action: KeyboardAction.keyChord([])),
          ),
          devices: devices,
        ),
        throwsArgumentError,
      );
    });

    test('a sensor action with an invalid device key fails', () {
      KeyboardKeymap wheelKeymap(KeyboardAction increase) => KeyboardKeymap(
        name: 'test',
        defaultLayerName: 'default',
        layouts: const {
          'regions': KeyboardLayout(
            'regions',
            RowNode([LayoutChild.flex(RegionSlot('wheel'), 1)]),
          ),
        },
        layers: {
          'default': KeyboardLayer(
            name: 'default',
            layoutId: 'regions',
            bindings: const {},
            sensorBindings: {
              'wheel': StepBinding(
                increase: increase,
                decrease: const KeyboardAction.arrowDown(),
              ),
            },
          ),
        },
        sensors: const {'wheel': WheelSensor()},
      );

      expect(
        () => LayeredKeyboardController(
          keymap: wheelKeymap(
            const KeyboardAction.key(PhysicalKeyboardKey(0x00070001)),
          ),
          devices: devices,
        ),
        throwsArgumentError,
      );
      expect(
        LayeredKeyboardController(
          keymap: wheelKeymap(const KeyboardAction.arrowUp()),
          devices: devices,
        ).dispose,
        returnsNormally,
      );
    });

    test('held keys do not notify, host LEDs do', () {
      final controller = controllerFor(
        const KeyBinding(action: KeyboardAction.key(PhysicalKeyboardKey.keyA)),
      );
      var notifications = 0;
      controller.addListener(() => notifications++);
      final other = devices.attach();
      other.pressKey(PhysicalKeyboardKey.keyB);
      other.releaseKey(PhysicalKeyboardKey.keyB);
      expect(notifications, 0);

      devices.keyboard.setHostLeds(const KeyboardLeds(isCapsLock: true));
      expect(notifications, 1);
      expect(controller.isCapsLockShown, isTrue);
    });

    test('a long Shift press still turns on Caps Lock in both', () {
      fakeAsync((async) {
        const shift = KeyBinding(action: KeyboardAction.shift());
        final controller = LayeredKeyboardController(
          keymap: keymapOf(shift),
          devices: devices,
          output: KeyboardOutput.both,
          shiftLongPressDuration: const Duration(milliseconds: 100),
        );
        final key = controller.currentLayer.bindings.values.single;
        controller.pressKey(key);
        async.elapse(const Duration(milliseconds: 150));
        expect(controller.isCapsLocked, isTrue);
        controller.releaseKey(key);
        controller.dispose();
      });
    });
  });
}
