import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_layered_keyboard/src/models/keyboard_repeat_config.dart';

/// Simulates a release build: `assert` is stripped there, so [assertValid] is a
/// no-op and an otherwise-valid config with zero timing values reaches the
/// interval math. The test runner has asserts enabled, so override it here.
class _ReleaseLikeRepeatConfig extends KeyboardRepeatConfig {
  const _ReleaseLikeRepeatConfig()
    : super(
        initialDelay: const Duration(milliseconds: 300),
        startInterval: Duration.zero,
        intervalStep: Duration.zero,
        rampTicks: 10,
        minInterval: Duration.zero,
      );

  @override
  void assertValid() {}
}

void main() {
  group('KeyboardRepeatConfig', () {
    test('keeps the public defaults backwards compatible', () {
      const config = KeyboardRepeatConfig();

      expect(config.initialDelay, const Duration(milliseconds: 300));
      expect(config.startInterval, const Duration(milliseconds: 80));
      expect(config.intervalStep, const Duration(milliseconds: 5));
      expect(config.rampTicks, 10);
      expect(config.minInterval, const Duration(milliseconds: 30));
    });

    test('accepts a valid custom config', () {
      const config = KeyboardRepeatConfig(
        initialDelay: Duration(milliseconds: 120),
        startInterval: Duration(milliseconds: 60),
        intervalStep: Duration(milliseconds: 4),
        rampTicks: 5,
        minInterval: Duration(milliseconds: 20),
      );

      expect(config.initialDelay, const Duration(milliseconds: 120));
      expect(config.startInterval, const Duration(milliseconds: 60));
      expect(config.intervalStep, const Duration(milliseconds: 4));
      expect(config.rampTicks, 5);
      expect(config.minInterval, const Duration(milliseconds: 20));
      expect(config.intervalForTick(1), const Duration(milliseconds: 56));
      expect(config.intervalForTick(5), const Duration(milliseconds: 40));
      expect(config.intervalForTick(6), const Duration(milliseconds: 20));
    });

    test('accepts a zero intervalStep and zero rampTicks', () {
      const noStep = KeyboardRepeatConfig(intervalStep: Duration.zero);
      expect(noStep.intervalForTick(1), const Duration(milliseconds: 80));
      expect(noStep.intervalForTick(10), const Duration(milliseconds: 80));

      const noRamp = KeyboardRepeatConfig(rampTicks: 0);
      expect(noRamp.intervalForTick(1), const Duration(milliseconds: 30));
    });

    test('rejects a zero or negative initialDelay', () {
      expect(
        () =>
            const KeyboardRepeatConfig(initialDelay: Duration.zero)
                .assertValid(),
        throwsAssertionError,
      );
      expect(
        () =>
            const KeyboardRepeatConfig(initialDelay: Duration(milliseconds: -1))
                .assertValid(),
        throwsAssertionError,
      );
    });

    test('rejects a zero or negative startInterval', () {
      expect(
        () =>
            const KeyboardRepeatConfig(startInterval: Duration.zero)
                .assertValid(),
        throwsAssertionError,
      );
      expect(
        () => const KeyboardRepeatConfig(
          startInterval: Duration(milliseconds: -1),
        ).assertValid(),
        throwsAssertionError,
      );
    });

    test('rejects a negative intervalStep', () {
      expect(
        () =>
            const KeyboardRepeatConfig(intervalStep: Duration(milliseconds: -1))
                .assertValid(),
        throwsAssertionError,
      );
    });

    test('rejects a zero or negative minInterval', () {
      expect(
        () =>
            const KeyboardRepeatConfig(minInterval: Duration.zero)
                .assertValid(),
        throwsAssertionError,
      );
      expect(
        () =>
            const KeyboardRepeatConfig(minInterval: Duration(milliseconds: -1))
                .assertValid(),
        throwsAssertionError,
      );
    });

    test('rejects a negative rampTicks', () {
      expect(
        // ignore: prefer_const_constructors
        () => KeyboardRepeatConfig(rampTicks: -1).assertValid(),
        throwsAssertionError,
      );
    });

    test('intervalForTick never returns a non-positive duration', () {
      // A steep ramp that would go negative is floored at minInterval, and a
      // sub-millisecond minInterval is floored at that exact Duration rather
      // than truncated to Duration.zero by integer milliseconds.
      const steep = KeyboardRepeatConfig(
        startInterval: Duration(milliseconds: 1),
        intervalStep: Duration(milliseconds: 100),
        rampTicks: 100,
        minInterval: Duration(milliseconds: 1),
      );
      const subMillisecond = KeyboardRepeatConfig(
        startInterval: Duration(microseconds: 500),
        minInterval: Duration(microseconds: 250),
      );

      for (final config in <KeyboardRepeatConfig>[steep, subMillisecond]) {
        for (var tick = 1; tick <= 200; tick++) {
          expect(config.intervalForTick(tick) > Duration.zero, isTrue);
        }
      }
    });

    test('floors an invalid interval at 1 microsecond in release mode', () {
      // Release builds strip asserts, so intervalForTick can be handed a config
      // with zero durations. Without the floor it would return Duration.zero
      // and KeyRepeatScheduler would arm Timer(Duration.zero), spinning a hot
      // loop. One microsecond is the smallest positive Duration available.
      const config = _ReleaseLikeRepeatConfig();
      for (var tick = 1; tick <= 12; tick++) {
        expect(
          config.intervalForTick(tick),
          const Duration(microseconds: 1),
          reason: 'tick $tick must never floor to zero',
        );
      }
    });
  });
}
