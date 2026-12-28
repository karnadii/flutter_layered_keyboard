import 'package:flutter/foundation.dart';

/// Timing for keys that repeat while held: Backspace, arrows, page keys, and
/// Space when the spacebar trackpad is off.
///
/// The first repeat comes after [initialDelay]. The gaps then shrink by
/// [intervalStep] for [rampTicks] repeats, and stay at [minInterval].
@immutable
final class KeyboardRepeatConfig {
  /// Creates repeat timing.
  ///
  /// Every duration must be positive, except [intervalStep], which may be zero.
  /// This is asserted when a key starts repeating.
  const KeyboardRepeatConfig({
    this.initialDelay = const Duration(milliseconds: 300),
    this.startInterval = const Duration(milliseconds: 80),
    this.intervalStep = const Duration(milliseconds: 5),
    this.rampTicks = 10,
    this.minInterval = const Duration(milliseconds: 30),
  }) : assert(rampTicks >= 0, 'rampTicks must not be negative.');

  /// The pause before the first repeat.
  final Duration initialDelay;

  /// What the shrinking gaps are counted down from.
  ///
  /// The gap after repeat `n` is `startInterval - n * intervalStep`, so with
  /// the defaults it is 75 ms after the first and 70 ms after the second.
  final Duration startInterval;

  /// How much shorter each gap is than the one before.
  final Duration intervalStep;

  /// How many repeats speed up before the pace stays at [minInterval].
  final int rampTicks;

  /// The shortest gap between repeats.
  final Duration minInterval;

  /// Asserts that the durations are valid.
  @internal
  void assertValid() {
    assert(initialDelay > Duration.zero, 'initialDelay must be positive.');
    assert(startInterval > Duration.zero, 'startInterval must be positive.');
    assert(intervalStep >= Duration.zero, 'intervalStep must not be negative.');
    assert(rampTicks >= 0, 'rampTicks must not be negative.');
    assert(minInterval > Duration.zero, 'minInterval must be positive.');
  }

  /// The gap after repeat number [tick], counted from 1.
  @internal
  Duration intervalForTick(int tick) {
    assertValid();
    return uncheckedIntervalForTick(tick);
  }

  /// [intervalForTick] as a release build runs it, without the asserts.
  @visibleForTesting
  Duration uncheckedIntervalForTick(int tick) {
    var interval = minInterval;
    if (tick <= rampTicks) {
      final ramped = startInterval - intervalStep * tick;
      if (ramped > minInterval) interval = ramped;
    }
    // Without asserts an invalid config must still not make a zero-length
    // timer, which would spin.
    const shortest = Duration(microseconds: 1);
    return interval < shortest ? shortest : interval;
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is KeyboardRepeatConfig &&
          other.initialDelay == initialDelay &&
          other.startInterval == startInterval &&
          other.intervalStep == intervalStep &&
          other.rampTicks == rampTicks &&
          other.minInterval == minInterval;

  @override
  int get hashCode => Object.hash(
    initialDelay,
    startInterval,
    intervalStep,
    rampTicks,
    minInterval,
  );
}
