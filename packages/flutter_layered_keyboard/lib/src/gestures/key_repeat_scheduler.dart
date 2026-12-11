import 'dart:async';

import '../models/keyboard_repeat_config.dart';

/// Owns the [Timer] and tick cadence for key auto-repeat.
///
/// This helper is deliberately framework-minimal: it depends only on `Timer`
/// and [KeyboardRepeatConfig]. All user-visible side effects (controller event
/// dispatch, haptics, sounds) stay in the caller via `onTick`. The caller can
/// read [tickCount] from inside its callback to reproduce behaviours that are
/// keyed to a tick number, such as firing feedback every third tick.
///
/// Usage:
/// ```dart
/// final scheduler = KeyRepeatScheduler(config, () {
///   controller.repeatKey(definition);
///   if (scheduler.tickCount % 3 == 0) triggerFeedback();
/// });
/// scheduler.start();
/// // ... on release:
/// scheduler.stop();
/// ```
class KeyRepeatScheduler {
  /// Creates a scheduler that uses `config` for cadence and calls `onTick`
  /// once per repeat tick.
  KeyRepeatScheduler(this._config, this._onTick);

  final KeyboardRepeatConfig _config;
  final void Function() _onTick;

  Timer? _timer;
  int _tickCount = 0;

  /// Whether a repeat sequence is currently scheduled.
  bool get isRunning => _timer != null;

  /// The 1-based number of the tick that is firing / was most recently fired.
  ///
  /// This is `0` before [start] and after [stop]. Inside `onTick` it holds
  /// the number of the tick currently firing; the timer for the following
  /// gap is armed only after the callback returns. Callers read this from
  /// `onTick` (for example to fire feedback every third tick).
  int get tickCount => _tickCount;

  /// Starts (or restarts) the repeat sequence.
  ///
  /// An in-flight timer is cancelled and [tickCount] is reset to `0` before
  /// the initial delay from [KeyboardRepeatConfig.initialDelay] is scheduled.
  void start() {
    _config.assertValid();
    _timer?.cancel();
    _tickCount = 0;
    _timer = Timer(_config.initialDelay, _fireInitialTick);
  }

  /// Cancels the in-flight timer, if any, and resets [tickCount] to `0`.
  ///
  /// Safe to call repeatedly or when no sequence is running.
  void stop() {
    _timer?.cancel();
    _timer = null;
    _tickCount = 0;
  }

  /// Cancels any in-flight timer and resets the tick count.
  ///
  /// Call this from the owner's disposal path; it is equivalent to [stop].
  void dispose() {
    stop();
  }

  void _fireInitialTick() => _fireTick(1);

  void _fireSubsequentTick() => _fireTick(_tickCount + 1);

  /// Fires tick [tick] and arms the timer for the following tick.
  ///
  /// The first tick fires as soon as [KeyboardRepeatConfig.initialDelay]
  /// expires. Every later tick follows its predecessor by
  /// `intervalForTick(predecessor)`: the gap to tick 2 is `intervalForTick(1)`
  /// (75 ms with the default config), then 70 ms, 65 ms, and so on, floored at
  /// `minInterval` (30 ms by default). This keeps the ramp, its floor, and the
  /// steady interval intact; only the extra wait after the initial pause is
  /// removed.
  void _fireTick(int tick) {
    final firingTimer = _timer;
    if (firingTimer == null) return;

    _tickCount = tick;
    _onTick();

    // onTick may have called stop() (clearing the timer) or start() (arming a
    // fresh initial-delay timer). Either way this sequence must not arm
    // another timer or replace the one start() just installed.
    if (!identical(_timer, firingTimer)) return;

    _timer = Timer(_config.intervalForTick(tick), _fireSubsequentTick);
  }
}
