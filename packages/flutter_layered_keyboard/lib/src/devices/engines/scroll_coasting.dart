// The engines are pure Dart: they may import only dart:core, dart:math,
// dart:async, package:collection and package:meta, and never Flutter. The
// test test/devices/engine_boundary_test.dart enforces the imports.

import 'dart:math' as math;

/// Keeps a scroll moving after the fingers lift, slowing down each tick.
///
/// The touchpad engine calls [step] once per scheduler tick and sends the
/// returned travel as wheel detents. [decay] is applied every [tick], so the
/// speed falls geometrically until it is under [stopSpeed].
final class ScrollCoasting {
  /// Creates a coasting run.
  ///
  /// [decay] is the speed kept after one [tick], from 0 to less than 1.
  /// [stopSpeed] is where it stops, in logical pixels per second.
  ScrollCoasting({
    this.decay = 0.9,
    this.stopSpeed = 24,
    this.tick = const Duration(milliseconds: 16),
  });

  /// The fraction of the speed kept after one [tick].
  final double decay;

  /// The speed where coasting stops, in logical pixels per second.
  final double stopSpeed;

  /// How often [step] is called.
  final Duration tick;

  double _velocityX = 0;
  double _velocityY = 0;

  /// Whether the scroll still moves.
  bool get isActive => _velocityX != 0 || _velocityY != 0;

  /// The speed now, in logical pixels per second.
  double get speed =>
      math.sqrt(_velocityX * _velocityX + _velocityY * _velocityY);

  /// Starts coasting at [velocityX] and [velocityY] logical pixels per second.
  ///
  /// The input is the finger's travel: positive X is right and positive Y is
  /// down. Scrolling inverts it where it needs to, as it does for a moving
  /// finger.
  void start({required double velocityX, required double velocityY}) {
    if (!velocityX.isFinite || !velocityY.isFinite) {
      stop();
      return;
    }
    _velocityX = velocityX;
    _velocityY = velocityY;
    final currentSpeed = speed;
    if (!currentSpeed.isFinite || currentSpeed < stopSpeed) stop();
  }

  /// Stops at once.
  void stop() {
    _velocityX = 0;
    _velocityY = 0;
  }

  /// Advances one [tick] and returns the travel in logical pixels.
  ///
  /// It returns zero once the speed has fallen under [stopSpeed].
  ({double x, double y}) step() {
    if (!isActive) return (x: 0, y: 0);
    final seconds = tick.inMicroseconds / Duration.microsecondsPerSecond;
    final travel = (x: _velocityX * seconds, y: _velocityY * seconds);
    _velocityX *= decay;
    _velocityY *= decay;
    final currentSpeed = speed;
    if (!currentSpeed.isFinite || currentSpeed < stopSpeed) stop();
    return travel;
  }

  /// Throws an [ArgumentError] when an option is out of range.
  void validate() {
    if (!(decay >= 0 && decay < 1)) {
      throw ArgumentError.value(
        decay,
        'ScrollCoasting.decay',
        'must be from 0 to less than 1',
      );
    }
    if (!(stopSpeed >= 0) || !stopSpeed.isFinite) {
      throw ArgumentError.value(
        stopSpeed,
        'ScrollCoasting.stopSpeed',
        'must be finite and not negative',
      );
    }
    if (tick <= Duration.zero) {
      throw ArgumentError.value(
        tick,
        'ScrollCoasting.tick',
        'must be positive',
      );
    }
  }
}
