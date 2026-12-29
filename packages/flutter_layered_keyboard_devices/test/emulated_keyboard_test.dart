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
    devices = EmulatedDevices();
    source = devices.attach();
    events = recordEvents(devices);
  });

  tearDown(() => devices.dispose());

  group('key validation', () {
    test('rejects keys that are not real HID usages', () {
      final invalid = <PhysicalKeyboardKey>[
        const PhysicalKeyboardKey(0x00000000),
        const PhysicalKeyboardKey(0x00050001),
        const PhysicalKeyboardKey(0x00070000),
        const PhysicalKeyboardKey(0x00070001),
        const PhysicalKeyboardKey(0x00070002),
        const PhysicalKeyboardKey(0x00070003),
      ];

      for (final key in invalid) {
        expect(
          () => source.pressKey(key),
          throwsArgumentError,
          reason: '0x${key.usbHidUsage.toRadixString(16)} must be rejected',
        );
      }
      expect(devices.keyboard.state.value.heldKeys, isEmpty);
      expect(events, isEmpty);
    });

    test('accepts Consumer and System usages', () {
      source.pressKey(ConsumerKeys.volumeUp);
      source.pressKey(SystemKeys.power);

      expect(devices.keyboard.state.value.heldKeys, [
        ConsumerKeys.volumeUp,
        SystemKeys.power,
      ]);
    });
  });

  group('held keys', () {
    test('keeps one entry per key in first-press order', () {
      source.pressKey(PhysicalKeyboardKey.keyA);
      source.pressKey(PhysicalKeyboardKey.keyB);
      source.pressKey(PhysicalKeyboardKey.keyA);

      expect(devices.keyboard.state.value.heldKeys, [
        PhysicalKeyboardKey.keyA,
        PhysicalKeyboardKey.keyB,
      ]);
    });

    test('a press after a full release moves the key to the end', () {
      source.pressKey(PhysicalKeyboardKey.keyA);
      source.pressKey(PhysicalKeyboardKey.keyB);
      source.releaseKey(PhysicalKeyboardKey.keyA);

      source.pressKey(PhysicalKeyboardKey.keyA);

      expect(devices.keyboard.state.value.heldKeys, [
        PhysicalKeyboardKey.keyB,
        PhysicalKeyboardKey.keyA,
      ]);
    });

    test('stays held until the last source releases it', () {
      final other = devices.attach();
      source.pressKey(PhysicalKeyboardKey.keyA);
      other.pressKey(PhysicalKeyboardKey.keyA);

      source.releaseKey(PhysicalKeyboardKey.keyA);
      expect(devices.keyboard.state.value.heldKeys, [PhysicalKeyboardKey.keyA]);
      expect(
        events.whereType<EmulatedKeyEvent>().map((event) => event.isPressed),
        [true],
      );

      other.releaseKey(PhysicalKeyboardKey.keyA);
      expect(devices.keyboard.state.value.heldKeys, isEmpty);
      expect(
        events.whereType<EmulatedKeyEvent>().map((event) => event.isPressed),
        [true, false],
      );
    });

    test('releasing a key the source does not hold does nothing', () {
      source.releaseKey(PhysicalKeyboardKey.keyA);

      expect(events, isEmpty);
      expect(devices.keyboard.state.value.heldKeys, isEmpty);
    });

    test('two presses from one source need two releases', () {
      source.pressKey(PhysicalKeyboardKey.keyA);
      source.pressKey(PhysicalKeyboardKey.keyA);

      source.releaseKey(PhysicalKeyboardKey.keyA);
      expect(devices.keyboard.state.value.heldKeys, [PhysicalKeyboardKey.keyA]);

      source.releaseKey(PhysicalKeyboardKey.keyA);
      expect(devices.keyboard.state.value.heldKeys, isEmpty);
    });
  });

  group('host LEDs', () {
    test('are part of the snapshot, including unknown', () {
      expect(devices.keyboard.state.value.targetLeds, isNull);

      devices.keyboard.setTargetLeds(
        const KeyboardLeds(isCapsLock: true, isNumLock: true),
      );
      expect(
        devices.keyboard.state.value.targetLeds,
        const KeyboardLeds(isCapsLock: true, isNumLock: true),
      );

      devices.keyboard.setTargetLeds(null);
      expect(devices.keyboard.state.value.targetLeds, isNull);
    });

    test('notify snapshot listeners only on a change', () {
      var notifications = 0;
      devices.keyboard.state.addListener(() => notifications++);

      const leds = KeyboardLeds(isScrollLock: true);
      devices.keyboard.setTargetLeds(leds);
      devices.keyboard.setTargetLeds(leds);

      expect(notifications, 1);
    });

    test('setTargetLeds does nothing after dispose', () {
      devices.dispose();

      expect(
        () => devices.keyboard.setTargetLeds(
          const KeyboardLeds(isCapsLock: true),
        ),
        returnsNormally,
      );
    });
  });
}
