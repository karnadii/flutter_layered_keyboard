// ignore_for_file: experimental_member_use

import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard_devices/flutter_layered_keyboard_devices.dart';
import 'package:flutter_layered_keyboard_devices/testing.dart';
import 'package:flutter_test/flutter_test.dart';

import 'device_harness.dart';

class _RecordingRumble implements RumbleFeedback {
  final List<RumbleState> states = [];

  @override
  void rumble(RumbleState state) => states.add(state);
}

void main() {
  group('sticks and triggers', () {
    test('clamps sticks to the unit circle', () {
      final devices = EmulatedDevices(gamepad: const EmulatedGamepadConfig());
      addTearDown(devices.dispose);
      final source = devices.attach();

      source.setLeftStick(3, 4);
      final left = devices.gamepad!.state.value.leftStick;
      expect(left.x, closeTo(0.6, 1e-9));
      expect(left.y, closeTo(0.8, 1e-9));

      source.setRightStick(0, -0.5);
      expect(devices.gamepad!.state.value.rightStick, (x: 0.0, y: -0.5));
    });

    test('clamps triggers from 0 to 1', () {
      final devices = EmulatedDevices(gamepad: const EmulatedGamepadConfig());
      addTearDown(devices.dispose);
      final source = devices.attach();

      source.setLeftTrigger(2);
      expect(devices.gamepad!.state.value.leftTrigger, 1);

      source.setLeftTrigger(-2);
      expect(devices.gamepad!.state.value.leftTrigger, 0);

      source.setRightTrigger(0.5);
      expect(devices.gamepad!.state.value.rightTrigger, 0.5);
    });

    test('emits an axis event only when a value changes', () {
      final devices = EmulatedDevices(gamepad: const EmulatedGamepadConfig());
      addTearDown(devices.dispose);
      final source = devices.attach();
      final events = recordEvents(devices);

      source.setLeftStick(0.5, 0);
      source.setLeftStick(0.5, 0);

      expect(events, [const GamepadAxisEvent(GamepadAxis.leftStickX, 0.5)]);
    });

    test(
      'ignores non-finite stick and trigger values without changing owner',
      () {
        final devices = EmulatedDevices(gamepad: const EmulatedGamepadConfig());
        addTearDown(devices.dispose);
        final owner = devices.attach();
        final other = devices.attach();
        final events = recordEvents(devices);

        owner.setLeftStick(0.4, -0.3);
        owner.setRightStick(-0.2, 0.6);
        owner.setLeftTrigger(0.7);
        owner.setRightTrigger(0.25);
        events.clear();

        for (final bad in [
          double.nan,
          double.infinity,
          double.negativeInfinity,
        ]) {
          other.setLeftStick(bad, 0.5);
          other.setLeftStick(0.5, bad);
          other.setRightStick(bad, 0.5);
          other.setRightStick(0.5, bad);
          other.setLeftTrigger(bad);
          other.setRightTrigger(bad);
        }

        expect(events, isEmpty);
        expect(devices.gamepad!.state.value.leftStick, (x: 0.4, y: -0.3));
        expect(devices.gamepad!.state.value.rightStick, (x: -0.2, y: 0.6));
        expect(devices.gamepad!.state.value.leftTrigger, 0.7);
        expect(devices.gamepad!.state.value.rightTrigger, 0.25);

        other.detach();
        expect(devices.gamepad!.state.value.leftStick, (x: 0.4, y: -0.3));
        expect(devices.gamepad!.state.value.rightStick, (x: -0.2, y: 0.6));
        expect(devices.gamepad!.state.value.leftTrigger, 0.7);
        expect(devices.gamepad!.state.value.rightTrigger, 0.25);
      },
    );
  });

  group('auxiliary axes', () {
    test('start at rest, clamp to the range and report the resting value', () {
      final devices = EmulatedDevices(
        gamepad: const EmulatedGamepadConfig(
          auxiliaryAxes: {
            AuxiliaryAxis.throttle: AuxiliaryAxisConfig(
              isBipolar: false,
              restingValue: 0.25,
            ),
            AuxiliaryAxis.rudder: AuxiliaryAxisConfig(isBipolar: true),
          },
        ),
      );
      addTearDown(devices.dispose);
      final source = devices.attach();
      final events = recordEvents(devices);

      expect(devices.gamepad!.state.value.auxiliaryAxes, {
        AuxiliaryAxis.throttle: 0.25,
        AuxiliaryAxis.rudder: 0,
      });

      source.setAuxiliaryAxis(AuxiliaryAxis.throttle, 2);
      expect(
        devices.gamepad!.state.value.auxiliaryAxes[AuxiliaryAxis.throttle],
        1,
      );

      source.setAuxiliaryAxis(AuxiliaryAxis.rudder, -2);
      expect(
        devices.gamepad!.state.value.auxiliaryAxes[AuxiliaryAxis.rudder],
        -1,
      );
      expect(events.whereType<GamepadAuxiliaryAxisEvent>(), hasLength(2));

      devices.releaseAll();
      expect(
        devices.gamepad!.state.value.auxiliaryAxes[AuxiliaryAxis.throttle],
        0.25,
      );
      expect(
        events
            .whereType<GamepadAuxiliaryAxisEvent>()
            .where((event) => event.axis == AuxiliaryAxis.throttle)
            .last
            .value,
        0.25,
      );
    });

    test('using an unconfigured axis throws', () {
      final devices = EmulatedDevices(gamepad: const EmulatedGamepadConfig());
      addTearDown(devices.dispose);
      final source = devices.attach();

      expect(
        () => source.setAuxiliaryAxis(AuxiliaryAxis.dial, 0.5),
        throwsArgumentError,
      );
      expect(
        () => source.setAuxiliaryAxis(AuxiliaryAxis.dial, double.nan),
        throwsArgumentError,
      );
    });

    test('ignores non-finite auxiliary axis values without changing owner', () {
      final devices = EmulatedDevices(
        gamepad: const EmulatedGamepadConfig(
          auxiliaryAxes: {
            AuxiliaryAxis.throttle: AuxiliaryAxisConfig(
              isBipolar: false,
              restingValue: 0.25,
            ),
          },
        ),
      );
      addTearDown(devices.dispose);
      final owner = devices.attach();
      final other = devices.attach();
      final events = recordEvents(devices);

      owner.setAuxiliaryAxis(AuxiliaryAxis.throttle, 0.8);
      events.clear();

      for (final bad in [
        double.nan,
        double.infinity,
        double.negativeInfinity,
      ]) {
        other.setAuxiliaryAxis(AuxiliaryAxis.throttle, bad);
      }

      expect(events, isEmpty);
      expect(
        devices.gamepad!.state.value.auxiliaryAxes[AuxiliaryAxis.throttle],
        0.8,
      );

      other.detach();
      expect(
        devices.gamepad!.state.value.auxiliaryAxes[AuxiliaryAxis.throttle],
        0.8,
      );
    });

    test('rejects non-finite restingValue in AuxiliaryAxisConfig', () {
      for (final bad in [
        double.nan,
        double.infinity,
        double.negativeInfinity,
      ]) {
        expect(
          () => AuxiliaryAxisConfig(isBipolar: false, restingValue: bad),
          throwsAssertionError,
        );
      }
    });
  });

  group('hat', () {
    test('counts D-pad cardinals per source and cleans opposites', () {
      final devices = EmulatedDevices(gamepad: const EmulatedGamepadConfig());
      addTearDown(devices.dispose);
      final first = devices.attach();
      final second = devices.attach();
      final events = recordEvents(devices);

      first.pressDPad(DPadDirection.up);
      expect(devices.gamepad!.state.value.hat, HatSwitchPosition.up);

      second.pressDPad(DPadDirection.up);
      first.releaseDPad(DPadDirection.up);
      expect(devices.gamepad!.state.value.hat, HatSwitchPosition.up);

      second.pressDPad(DPadDirection.down);
      expect(devices.gamepad!.state.value.hat, HatSwitchPosition.neutral);

      second.releaseDPad(DPadDirection.down);
      expect(devices.gamepad!.state.value.hat, HatSwitchPosition.up);

      expect(events.whereType<HatSwitchEvent>().map((e) => e.position), [
        HatSwitchPosition.up,
        HatSwitchPosition.neutral,
        HatSwitchPosition.up,
      ]);
    });
  });

  group('rumble', () {
    test('auto-stops after its duration', () {
      final scheduler = FakeEmulationScheduler();
      final rumble = _RecordingRumble();
      final devices = EmulatedDevices(
        gamepad: const EmulatedGamepadConfig(),
        rumble: rumble,
        clock: scheduler,
        scheduler: scheduler,
      );
      addTearDown(devices.dispose);

      const timed = RumbleState(
        lowFrequency: 1,
        duration: Duration(milliseconds: 100),
      );
      devices.gamepad!.setRumble(timed);

      expect(rumble.states, [timed]);

      scheduler.advance(const Duration(milliseconds: 99));
      expect(rumble.states, [timed]);

      scheduler.advance(const Duration(milliseconds: 1));
      expect(rumble.states, [timed, RumbleState.off]);
    });

    test('a new command cancels the pending stop', () {
      final scheduler = FakeEmulationScheduler();
      final rumble = _RecordingRumble();
      final devices = EmulatedDevices(
        gamepad: const EmulatedGamepadConfig(),
        rumble: rumble,
        clock: scheduler,
        scheduler: scheduler,
      );
      addTearDown(devices.dispose);

      const timed = RumbleState(
        highFrequency: 1,
        duration: Duration(milliseconds: 100),
      );
      const indefinite = RumbleState(lowFrequency: 0.5);
      devices.gamepad!.setRumble(timed);
      devices.gamepad!.setRumble(indefinite);

      scheduler.advance(const Duration(milliseconds: 200));

      expect(rumble.states, [timed, indefinite]);
    });

    test('releaseAll stops rumble and its timer', () {
      final scheduler = FakeEmulationScheduler();
      final rumble = _RecordingRumble();
      final devices = EmulatedDevices(
        gamepad: const EmulatedGamepadConfig(),
        rumble: rumble,
        clock: scheduler,
        scheduler: scheduler,
      );
      addTearDown(devices.dispose);
      final source = devices.attach();
      source.pressGamepadButton(GamepadButton.south);

      devices.gamepad!.setRumble(
        const RumbleState(
          lowFrequency: 1,
          duration: Duration(milliseconds: 100),
        ),
      );
      devices.releaseAll();
      scheduler.advance(const Duration(milliseconds: 200));

      expect(rumble.states, hasLength(2));
      expect(rumble.states.last, RumbleState.off);
    });

    test('setRumble and stopRumble do nothing after dispose', () {
      final scheduler = FakeEmulationScheduler();
      final rumble = _RecordingRumble();
      final devices = EmulatedDevices(
        gamepad: const EmulatedGamepadConfig(),
        rumble: rumble,
        clock: scheduler,
        scheduler: scheduler,
      );

      devices.dispose();
      expect(
        () => devices.gamepad!.setRumble(
          const RumbleState(
            lowFrequency: 1,
            duration: Duration(milliseconds: 100),
          ),
        ),
        returnsNormally,
      );
      expect(devices.gamepad!.stopRumble, returnsNormally);

      scheduler.advance(const Duration(milliseconds: 200));
      expect(rumble.states, [RumbleState.off]);
    });

    test('rejects non-finite values in RumbleState', () {
      for (final bad in [
        double.nan,
        double.infinity,
        double.negativeInfinity,
      ]) {
        expect(() => RumbleState(lowFrequency: bad), throwsAssertionError);
        expect(() => RumbleState(highFrequency: bad), throwsAssertionError);
        expect(() => RumbleState(leftTrigger: bad), throwsAssertionError);
        expect(() => RumbleState(rightTrigger: bad), throwsAssertionError);
      }
    });
  });
}
