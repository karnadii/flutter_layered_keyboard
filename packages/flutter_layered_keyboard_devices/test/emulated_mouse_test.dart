// ignore_for_file: experimental_member_use

import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard_devices/flutter_layered_keyboard_devices.dart';
import 'package:flutter_test/flutter_test.dart';

import 'device_harness.dart';

void main() {
  group('mouse buttons', () {
    test('a 3-button mouse rejects the extra buttons', () {
      final devices = EmulatedDevices(
        mouse: const EmulatedMouseConfig(buttons: 3),
      );
      addTearDown(devices.dispose);
      final source = devices.attach();

      expect(
        () => source.pressMouseButton(MouseButton.back),
        throwsArgumentError,
      );
      expect(
        () => source.pressMouseButton(MouseButton.forward),
        throwsArgumentError,
      );
      source.pressMouseButton(MouseButton.middle);
      expect(devices.mouse!.state.value.buttons, [MouseButton.middle]);
    });

    test('a 5-button mouse holds every button in press order', () {
      final devices = EmulatedDevices(
        mouse: const EmulatedMouseConfig(buttons: 5),
      );
      addTearDown(devices.dispose);
      final source = devices.attach();
      final events = recordEvents(devices);

      for (final button in MouseButton.values) {
        source.pressMouseButton(button);
      }

      expect(devices.mouse!.state.value.buttons, MouseButton.values);
      expect(
        events.whereType<EmulatedMouseButtonEvent>().map((e) => e.button),
        MouseButton.values,
      );
    });

    test('two sources keep a button held until both release it', () {
      final devices = EmulatedDevices(
        mouse: const EmulatedMouseConfig(buttons: 3),
      );
      addTearDown(devices.dispose);
      final first = devices.attach();
      final second = devices.attach();

      first.pressMouseButton(MouseButton.left);
      second.pressMouseButton(MouseButton.left);
      first.releaseMouseButton(MouseButton.left);

      expect(devices.mouse!.state.value.buttons, [MouseButton.left]);

      second.releaseMouseButton(MouseButton.left);
      expect(devices.mouse!.state.value.buttons, isEmpty);
    });
  });

  group('motion and wheel', () {
    test('reports fractional counts and detents', () {
      final devices = EmulatedDevices(mouse: const EmulatedMouseConfig());
      addTearDown(devices.dispose);
      final source = devices.attach();
      final events = recordEvents(devices);

      source.moveMouse(1.5, -2.25);
      source.scrollMouse(vertical: 0.75);

      expect(events, [
        const MouseMotionEvent(1.5, -2.25),
        const MouseWheelEvent(0.75, 0),
      ]);
    });

    test('a zero motion or wheel emits nothing', () {
      final devices = EmulatedDevices(mouse: const EmulatedMouseConfig());
      addTearDown(devices.dispose);
      final source = devices.attach();
      final events = recordEvents(devices);

      source.moveMouse(0, 0);
      source.scrollMouse();

      expect(events, isEmpty);
    });

    test('the horizontal wheel needs the config', () {
      final devices = EmulatedDevices(mouse: const EmulatedMouseConfig());
      addTearDown(devices.dispose);
      final source = devices.attach();

      expect(() => source.scrollMouse(horizontal: 1), throwsArgumentError);
    });

    test('tilts sideways when the mouse has a horizontal wheel', () {
      final devices = EmulatedDevices(
        mouse: const EmulatedMouseConfig(hasHorizontalWheel: true),
      );
      addTearDown(devices.dispose);
      final source = devices.attach();
      final events = recordEvents(devices);

      source.scrollMouse(vertical: -1, horizontal: 2);

      expect(events, [const MouseWheelEvent(-1, 2)]);
    });

    test('stores the counts per pixel', () {
      expect(const EmulatedMouseConfig().countsPerPixel, 1);
      expect(
        const EmulatedMouseConfig(countsPerPixel: 2.5).countsPerPixel,
        2.5,
      );
    });

    test('rejects non-finite countsPerPixel in config', () {
      expect(
        () => EmulatedMouseConfig(countsPerPixel: double.nan),
        throwsAssertionError,
      );
      expect(
        () => EmulatedMouseConfig(countsPerPixel: double.infinity),
        throwsAssertionError,
      );
      expect(
        () => EmulatedMouseConfig(countsPerPixel: double.negativeInfinity),
        throwsAssertionError,
      );
    });

    test('ignores non-finite motion and wheel values', () {
      final devices = EmulatedDevices(
        mouse: const EmulatedMouseConfig(
          hasHorizontalWheel: true,
          countsPerPixel: 2,
        ),
      );
      addTearDown(devices.dispose);
      final source = devices.attach();
      final events = recordEvents(devices);

      for (final bad in [
        double.nan,
        double.infinity,
        double.negativeInfinity,
      ]) {
        source.moveMouse(bad, 1);
        source.moveMouse(1, bad);
        source.scrollMouse(vertical: bad);
        source.scrollMouse(horizontal: bad);
      }
      source.moveMouse(double.maxFinite, 0);

      expect(events, isEmpty);
    });

    test('non-finite horizontal scroll still checks hasHorizontalWheel', () {
      final devices = EmulatedDevices(mouse: const EmulatedMouseConfig());
      addTearDown(devices.dispose);
      final source = devices.attach();

      expect(
        () => source.scrollMouse(horizontal: double.nan),
        throwsArgumentError,
      );
      expect(
        () => source.scrollMouse(horizontal: double.infinity),
        throwsArgumentError,
      );
    });
  });
}
