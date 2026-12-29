// ignore_for_file: experimental_member_use

import 'package:flutter/services.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard_devices/flutter_layered_keyboard_devices.dart';
import 'package:flutter_test/flutter_test.dart';

import 'device_harness.dart';

void main() {
  late EmulatedDevices devices;
  late EmulatedInputSource source;
  late List<EmulatedDeviceEvent> events;

  setUp(() {
    devices = EmulatedDevices(
      mouse: const EmulatedMouseConfig(buttons: 5, hasHorizontalWheel: true),
      gamepad: const EmulatedGamepadConfig(
        auxiliaryAxes: {
          AuxiliaryAxis.throttle: AuxiliaryAxisConfig(
            isBipolar: false,
            restingValue: 0.2,
          ),
        },
      ),
      touchpad: const EmulatedTouchpadConfig(widthMm: 100, heightMm: 65),
    );
    source = devices.attach();
    events = recordEvents(devices);
  });

  tearDown(() => devices.dispose());

  group('sources', () {
    test('detach releases only the presses of its source', () {
      final other = devices.attach();
      source.pressKey(PhysicalKeyboardKey.keyA);
      other.pressKey(PhysicalKeyboardKey.keyB);

      source.detach();

      expect(devices.keyboard.state.value.heldKeys, [PhysicalKeyboardKey.keyB]);
      expect(
        events
            .whereType<EmulatedKeyEvent>()
            .where((event) => !event.isPressed)
            .map((event) => event.key),
        [PhysicalKeyboardKey.keyA],
      );
    });

    test('detach is idempotent and input afterwards is ignored', () {
      source.detach();
      source.detach();
      source.pressKey(PhysicalKeyboardKey.keyA);

      expect(events, isEmpty);
    });

    test('stays attached to presses of another source', () {
      final other = devices.attach();
      source.pressKey(PhysicalKeyboardKey.keyA);
      other.pressKey(PhysicalKeyboardKey.keyA);

      source.detach();

      expect(devices.keyboard.state.value.heldKeys, [PhysicalKeyboardKey.keyA]);
      expect(
        events.whereType<EmulatedKeyEvent>().map((event) => event.isPressed),
        [true],
      );
    });
  });

  group('axis ownership', () {
    test('the source that moved an axis last owns it', () {
      final other = devices.attach();
      source.setLeftStick(0.5, 0.5);
      other.setLeftStick(0.1, 0.2);

      source.detach();
      expect(devices.gamepad!.state.value.leftStick, (x: 0.1, y: 0.2));

      other.detach();
      expect(devices.gamepad!.state.value.leftStick, (x: 0.0, y: 0.0));
    });

    test('detach resets only the axes of its source', () {
      final other = devices.attach();
      source.setLeftStick(0.5, 0.5);
      other.setLeftTrigger(0.8);

      source.detach();

      expect(devices.gamepad!.state.value.leftStick, (x: 0.0, y: 0.0));
      expect(devices.gamepad!.state.value.leftTrigger, 0.8);
    });

    test('an auxiliary axis returns to its resting value on detach', () {
      source.setAuxiliaryAxis(AuxiliaryAxis.throttle, 0.9);
      source.detach();

      expect(
        devices.gamepad!.state.value.auxiliaryAxes[AuxiliaryAxis.throttle],
        0.2,
      );
    });
  });

  group('releaseAll', () {
    test('releases in press order and resets every axis', () {
      final other = devices.attach();
      source.pressKey(PhysicalKeyboardKey.keyA);
      source.pressKey(PhysicalKeyboardKey.keyB);
      other.pressKey(PhysicalKeyboardKey.keyC);
      source.setLeftStick(0.5, 0.5);
      source.setLeftTrigger(0.7);
      source.setAuxiliaryAxis(AuxiliaryAxis.throttle, 0.9);
      events.clear();

      devices.releaseAll();

      expect(
        events.whereType<EmulatedKeyEvent>().map(
          (event) => (event.key, event.isPressed),
        ),
        [
          (PhysicalKeyboardKey.keyA, false),
          (PhysicalKeyboardKey.keyB, false),
          (PhysicalKeyboardKey.keyC, false),
        ],
      );
      final gamepad = devices.gamepad!.state.value;
      expect(gamepad.leftStick, (x: 0.0, y: 0.0));
      expect(gamepad.leftTrigger, 0);
      expect(gamepad.auxiliaryAxes[AuxiliaryAxis.throttle], 0.2);
      expect(events.whereType<GamepadAuxiliaryAxisEvent>().single.value, 0.2);
    });

    test('does nothing after dispose', () {
      devices.dispose();
      expect(devices.releaseAll, returnsNormally);
    });
  });

  group('events', () {
    test('are delivered FIFO even when a listener emits', () {
      final delivered = <String>[];
      devices.addEventListener((event) {
        if (event is! EmulatedKeyEvent) return;
        final name = event.key == PhysicalKeyboardKey.keyA ? 'A' : 'B';
        delivered.add('first:$name:${event.isPressed}');
        if (name == 'A' && event.isPressed) {
          source.pressKey(PhysicalKeyboardKey.keyB);
        }
      });
      devices.addEventListener((event) {
        if (event is! EmulatedKeyEvent) return;
        final name = event.key == PhysicalKeyboardKey.keyA ? 'A' : 'B';
        delivered.add('second:$name:${event.isPressed}');
      });

      source.pressKey(PhysicalKeyboardKey.keyA);

      expect(delivered, [
        'first:A:true',
        'second:A:true',
        'first:B:true',
        'second:B:true',
      ]);
    });

    test('a removed listener stops receiving', () {
      var count = 0;
      void listener(EmulatedDeviceEvent event) => count++;
      devices.addEventListener(listener);
      source.pressKey(PhysicalKeyboardKey.keyA);
      devices.removeEventListener(listener);
      source.pressKey(PhysicalKeyboardKey.keyB);

      expect(count, 1);
    });
  });

  group('absent devices', () {
    test('using one throws a StateError', () {
      final bare = EmulatedDevices();
      addTearDown(bare.dispose);
      final bareSource = bare.attach();

      expect(
        () => bareSource.pressMouseButton(MouseButton.left),
        throwsStateError,
      );
      expect(() => bareSource.moveMouse(1, 1), throwsStateError);
      expect(() => bareSource.scrollMouse(vertical: 1), throwsStateError);
      expect(
        () => bareSource.pressGamepadButton(GamepadButton.south),
        throwsStateError,
      );
      expect(() => bareSource.setLeftStick(0, 0), throwsStateError);
      expect(() => bareSource.setLeftTrigger(0), throwsStateError);
      expect(() => bareSource.pressDPad(DPadDirection.up), throwsStateError);
      expect(
        () => bareSource.touchDown(
          const TouchpadContactDetails(pointerId: 1, x: 0, y: 0),
        ),
        throwsStateError,
      );
      expect(() => bareSource.setTouchpadButton(true), throwsStateError);

      expect(bare.keyboard, isNotNull);
      expect(bare.mouse, isNull);
      expect(bare.gamepad, isNull);
      expect(bare.touchpad, isNull);
    });
  });

  group('dispose', () {
    test('ignores input and refuses new sources afterwards', () {
      devices.dispose();

      source.pressKey(PhysicalKeyboardKey.keyA);

      expect(events, isEmpty);
      expect(devices.keyboard.state.value.heldKeys, isEmpty);
      expect(() => devices.attach(), throwsStateError);
    });

    test('is idempotent', () {
      devices.dispose();
      expect(devices.dispose, returnsNormally);
    });

    test('handles re-entrant dispose from a releaseAll listener', () {
      source.pressKey(PhysicalKeyboardKey.keyA);
      source.pressMouseButton(MouseButton.left);
      source.pressGamepadButton(GamepadButton.south);
      source.touchDown(
        const TouchpadContactDetails(pointerId: 1, x: 0.5, y: 0.5),
      );
      events.clear();

      var disposedInListener = false;
      devices.addEventListener((event) {
        if (!disposedInListener) {
          disposedInListener = true;
          devices.dispose();
        }
      });

      expect(devices.dispose, returnsNormally);
      expect(disposedInListener, isTrue);
      expect(
        events.whereType<EmulatedKeyEvent>().map((e) => (e.key, e.isPressed)),
        [(PhysicalKeyboardKey.keyA, false)],
      );
      expect(
        events.whereType<EmulatedMouseButtonEvent>().map(
          (e) => (e.button, e.isPressed),
        ),
        [(MouseButton.left, false)],
      );
      expect(
        events.whereType<EmulatedGamepadButtonEvent>().map(
          (e) => (e.button, e.isPressed),
        ),
        [(GamepadButton.south, false)],
      );
      expect(events.whereType<TouchpadFrameEvent>(), hasLength(1));
      expect(() => devices.attach(), throwsStateError);
    });
  });

  test('release edges see the released snapshot', () {
    final devices = EmulatedDevices();
    addTearDown(devices.dispose);
    final source = devices.attach();
    final heldDuringRelease = <List<PhysicalKeyboardKey>>[];
    devices.addEventListener((event) {
      if (event case EmulatedKeyEvent(isPressed: false)) {
        heldDuringRelease.add(devices.keyboard.state.value.heldKeys);
      }
    });
    source.pressKey(PhysicalKeyboardKey.keyA);
    source.detach();
    final other = devices.attach();
    other.pressKey(PhysicalKeyboardKey.keyB);
    devices.releaseAll();
    expect(heldDuringRelease, [isEmpty, isEmpty]);
  });
}
