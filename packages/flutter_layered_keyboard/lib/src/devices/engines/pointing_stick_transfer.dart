// The engines are pure Dart: they may import only dart:core, dart:math,
// dart:async, package:collection and package:meta, and never Flutter. The
// test test/devices/engine_boundary_test.dart enforces the imports.

import 'dart:math' as math;

/// Maps the force on a pointing stick to pointer speed.
///
/// It is the transfer function of a TrackPoint-like stick: the force is the
/// finger's displacement from its down point, in unscaled logical pixels, and
/// the speed is in logical pixels per second.
///
/// - Up to [deadZone] there is no motion, which hides a resting thumb.
/// - From [deadZone] to [plateauEnd] the speed is the constant
///   [plateauSpeed], for precise aiming without a jump at the dead zone's
///   edge.
/// - From [plateauEnd] to [rampEnd] it rises to [maxSpeed] by
///   [rampExponent].
/// - Beyond [rampEnd] it stays at [maxSpeed].
///
/// The direction of the motion is the direction of the force itself, not a
/// sector, so a diagonal moves both axes in proportion.
final class PointingStickCurve {
  /// Creates a pointing stick curve.
  ///
  /// [deadZone] is the displacement where motion starts, [plateauEnd] where
  /// the constant [plateauSpeed] ends, [rampEnd] where the ramp reaches
  /// [maxSpeed], and [rampExponent] bends the ramp: 1 is linear, larger
  /// values are finer near the plateau.
  const PointingStickCurve({
    this.deadZone = 1.5,
    this.plateauEnd = 6,
    this.plateauSpeed = 60,
    this.rampEnd = 40,
    this.rampExponent = 1.6,
    this.maxSpeed = 1500,
  });

  /// The balanced curve: a small dead zone, a precise plateau and a quick
  /// ramp to a pointer-friendly top speed.
  static const PointingStickCurve standard = PointingStickCurve();

  /// A slower curve for precise work: a wider dead zone and plateau, and a
  /// lower top speed.
  static const PointingStickCurve precise = PointingStickCurve(
    deadZone: 2,
    plateauEnd: 8,
    plateauSpeed: 30,
    rampEnd: 50,
    rampExponent: 1.8,
    maxSpeed: 800,
  );

  /// A quicker curve for crossing a large screen: a narrow dead zone, a fast
  /// plateau and an earlier, higher cap.
  static const PointingStickCurve fast = PointingStickCurve(
    deadZone: 1,
    plateauEnd: 4,
    plateauSpeed: 100,
    rampEnd: 28,
    rampExponent: 1.3,
    maxSpeed: 2500,
  );

  /// The displacement, in logical pixels, below which nothing moves.
  final double deadZone;

  /// The displacement where the constant plateau ends.
  final double plateauEnd;

  /// The constant speed of the plateau, in logical pixels per second.
  final double plateauSpeed;

  /// The displacement where the ramp reaches [maxSpeed].
  final double rampEnd;

  /// The exponent of the ramp from the plateau to [maxSpeed].
  final double rampExponent;

  /// The top speed in logical pixels per second.
  final double maxSpeed;

  /// The pointer speed for a force of [force] logical pixels.
  ///
  /// The force is the length of the displacement, so it is never negative;
  /// its sign is ignored if it is. Inside [deadZone] the speed is 0.
  double speedFor(double force) {
    final magnitude = force.abs();
    if (!(magnitude > deadZone)) return 0;
    if (magnitude <= plateauEnd) return plateauSpeed;
    if (magnitude >= rampEnd) return maxSpeed;
    final t = (magnitude - plateauEnd) / (rampEnd - plateauEnd);
    final ramp = math.pow(t, rampExponent).toDouble();
    return plateauSpeed + (maxSpeed - plateauSpeed) * ramp;
  }

  /// Throws an [ArgumentError] when an option is out of range.
  void validate() {
    if (!(deadZone >= 0) || !deadZone.isFinite) {
      throw ArgumentError.value(
        deadZone,
        'PointingStickCurve.deadZone',
        'must be finite and not negative',
      );
    }
    if (!(plateauEnd > deadZone) || !plateauEnd.isFinite) {
      throw ArgumentError.value(
        plateauEnd,
        'PointingStickCurve.plateauEnd',
        'must be finite and greater than deadZone',
      );
    }
    if (!(plateauSpeed >= 0) || !plateauSpeed.isFinite) {
      throw ArgumentError.value(
        plateauSpeed,
        'PointingStickCurve.plateauSpeed',
        'must be finite and not negative',
      );
    }
    if (!(rampEnd > plateauEnd) || !rampEnd.isFinite) {
      throw ArgumentError.value(
        rampEnd,
        'PointingStickCurve.rampEnd',
        'must be finite and greater than plateauEnd',
      );
    }
    if (!(rampExponent > 0) || !rampExponent.isFinite) {
      throw ArgumentError.value(
        rampExponent,
        'PointingStickCurve.rampExponent',
        'must be finite and greater than 0',
      );
    }
    if (!(maxSpeed >= plateauSpeed) || !maxSpeed.isFinite) {
      throw ArgumentError.value(
        maxSpeed,
        'PointingStickCurve.maxSpeed',
        'must be finite and at least plateauSpeed',
      );
    }
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PointingStickCurve &&
          other.deadZone == deadZone &&
          other.plateauEnd == plateauEnd &&
          other.plateauSpeed == plateauSpeed &&
          other.rampEnd == rampEnd &&
          other.rampExponent == rampExponent &&
          other.maxSpeed == maxSpeed;

  @override
  int get hashCode => Object.hash(
    deadZone,
    plateauEnd,
    plateauSpeed,
    rampEnd,
    rampExponent,
    maxSpeed,
  );

  @override
  String toString() =>
      'PointingStickCurve(deadZone: $deadZone, plateauEnd: $plateauEnd, '
      'plateauSpeed: $plateauSpeed, rampEnd: $rampEnd, '
      'rampExponent: $rampExponent, maxSpeed: $maxSpeed)';
}

/// A negative-inertia filter for the force on a pointing stick.
///
/// It filters the force with an exponential moving average and adds
/// [factor] times its derivative: `F + k * dF/dt`. A rising force gets a brief
/// boost and a falling one a brief brake, which is how a TrackPoint makes
/// starts and stops feel crisp.
///
/// The output never flips sign against the filtered force F: when the
/// derivative would push past zero it is clamped to it. A [factor] of 0
/// disables the filter and returns the force unchanged.
final class NegativeInertiaFilter {
  /// Creates a filter with [factor] and an EMA [smoothing] from 0 to 1.
  ///
  /// [smoothing] is the weight of each new sample: 1 follows the force
  /// exactly, smaller values lag more and so see a steadier derivative.
  NegativeInertiaFilter({this.factor = 0, this.smoothing = 0.5});

  /// The multiplier of the force's derivative, in seconds. 0 disables it.
  final double factor;

  /// The weight of a new sample in the moving average, from 0 to 1.
  final double smoothing;

  double _x = 0;
  double _y = 0;
  bool _hasSample = false;

  /// The filtered force ([x], [y]) after [elapsed], with the inertia added.
  ({double x, double y}) apply(double x, double y, Duration elapsed) {
    if (factor == 0) {
      _x = x;
      _y = y;
      _hasSample = true;
      return (x: x, y: y);
    }
    final seconds = elapsed.inMicroseconds / Duration.microsecondsPerSecond;
    final wasStarted = _hasSample;
    final alpha = wasStarted ? smoothing.clamp(0.0, 1.0) : 1.0;
    final nextX = _x + (x - _x) * alpha;
    final nextY = _y + (y - _y) * alpha;
    final dx = wasStarted && seconds > 0 ? (nextX - _x) / seconds : 0.0;
    final dy = wasStarted && seconds > 0 ? (nextY - _y) / seconds : 0.0;
    _x = nextX;
    _y = nextY;
    _hasSample = true;
    return (
      x: _clampAgainst(nextX + factor * dx, nextX),
      y: _clampAgainst(nextY + factor * dy, nextY),
    );
  }

  /// Forgets the samples, as a new touch does.
  void reset() {
    _x = 0;
    _y = 0;
    _hasSample = false;
  }

  /// Throws an [ArgumentError] when an option is out of range.
  void validate() {
    if (!(factor >= 0) || !factor.isFinite) {
      throw ArgumentError.value(
        factor,
        'NegativeInertiaFilter.factor',
        'must be finite and not negative',
      );
    }
    if (!(smoothing > 0 && smoothing <= 1)) {
      throw ArgumentError.value(
        smoothing,
        'NegativeInertiaFilter.smoothing',
        'must be greater than 0 and at most 1',
      );
    }
  }

  /// Keeps [value] on [reference]'s side of zero.
  static double _clampAgainst(double value, double reference) {
    if (reference > 0) return value < 0 ? 0 : value;
    if (reference < 0) return value > 0 ? 0 : value;
    return 0;
  }
}
