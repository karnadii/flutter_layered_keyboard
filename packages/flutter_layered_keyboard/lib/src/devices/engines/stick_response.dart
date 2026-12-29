// The engines are pure Dart: they may import only dart:core, dart:math,
// dart:async, package:collection and package:meta, and never Flutter. The
// test test/devices/engine_boundary_test.dart enforces the imports.

import 'dart:math' as math;

/// How a stick's dead zone is shaped.
///
/// A minor release may add values: end a `switch` with a default case.
enum DeadZoneShape {
  /// One circular dead zone around the centre, so the output keeps the
  /// direction of the input.
  radial,

  /// An independent dead zone per axis, so a square centre stays square and a
  /// diagonal leaves the dead zone sooner than a radial one would.
  axial,
}

/// Shapes a raw stick vector into the vector a device reports.
///
/// The dead zone is removed before rescaling, so the output rises from 0 at
/// its edge instead of jumping. [antiDeadZone] lifts the output just past the
/// dead zone, [outerDeadZone] is where the output reaches full scale, and
/// [exponent] bends the curve in between. The output is clamped to the unit
/// circle.
///
/// Inputs and outputs are plain doubles: X is positive to the right and Y is
/// positive down, as in HID. The class is pure Dart with no Flutter types, so
/// a host can use it without a widget tree.
final class StickResponse {
  /// Creates a stick response.
  ///
  /// [deadZone] is the fraction of travel where the output stays zero, from 0
  /// to less than 1. [antiDeadZone] is the output at the dead zone's edge, from
  /// 0 to less than 1. [outerDeadZone] is where the output reaches 1, greater
  /// than [deadZone] and at most 1. [exponent] is greater than 0: 1 is linear,
  /// larger values are finer near the centre.
  const StickResponse({
    this.deadZone = 0,
    this.deadZoneShape = DeadZoneShape.radial,
    this.antiDeadZone = 0,
    this.outerDeadZone = 1,
    this.exponent = 1,
  });

  /// The fraction of travel where the output stays zero.
  final double deadZone;

  /// How the dead zone is shaped.
  final DeadZoneShape deadZoneShape;

  /// The output at the dead zone's edge.
  final double antiDeadZone;

  /// The travel where the output reaches 1.
  final double outerDeadZone;

  /// The curve of the output between the dead and outer zones.
  final double exponent;

  /// Throws an [ArgumentError] when an option is out of range.
  ///
  /// A keymap validates every sensor it binds, so an invalid response is
  /// caught before it is used.
  void validate() {
    if (!(deadZone >= 0 && deadZone < 1)) {
      throw ArgumentError.value(
        deadZone,
        'StickResponse.deadZone',
        'must be from 0 to less than 1',
      );
    }
    if (!(outerDeadZone > deadZone && outerDeadZone <= 1)) {
      throw ArgumentError.value(
        outerDeadZone,
        'StickResponse.outerDeadZone',
        'must be greater than deadZone and at most 1',
      );
    }
    if (!(antiDeadZone >= 0 && antiDeadZone < 1)) {
      throw ArgumentError.value(
        antiDeadZone,
        'StickResponse.antiDeadZone',
        'must be from 0 to less than 1',
      );
    }
    if (!(exponent > 0) || !exponent.isFinite) {
      throw ArgumentError.value(
        exponent,
        'StickResponse.exponent',
        'must be finite and greater than 0',
      );
    }
  }

  /// Shapes the vector ([x], [y]), each from -1 to 1, into an output vector.
  ///
  /// The result has a length of at most 1. A vector inside the dead zone
  /// becomes zero.
  ({double x, double y}) apply(double x, double y) {
    final shaped = switch (deadZoneShape) {
      DeadZoneShape.radial => _shapeRadial(x, y),
      DeadZoneShape.axial => (x: _shapeAxis(x), y: _shapeAxis(y)),
    };
    return _clampToUnitCircle(shaped.x, shaped.y);
  }

  ({double x, double y}) _shapeRadial(double x, double y) {
    if (!x.isFinite || !y.isFinite) return (x: 0, y: 0);
    final maxAbs = math.max(x.abs(), y.abs());
    if (maxAbs == 0) return (x: 0, y: 0);
    final nx = x / maxAbs;
    final ny = y / maxAbs;
    final unitLength = math.sqrt(nx * nx + ny * ny);
    final length = maxAbs * unitLength;
    if (!(length > deadZone)) return (x: 0, y: 0);
    final magnitude = _shapeMagnitude(length);
    return (x: (nx / unitLength) * magnitude, y: (ny / unitLength) * magnitude);
  }

  double _shapeAxis(double value) {
    if (!value.isFinite) return 0;
    final magnitude = value.abs();
    if (!(magnitude > deadZone)) return 0;
    return value.sign * _shapeMagnitude(magnitude);
  }

  /// Maps a length past the dead zone to the output length.
  double _shapeMagnitude(double magnitude) {
    final t = ((magnitude - deadZone) / (outerDeadZone - deadZone)).clamp(
      0.0,
      1.0,
    );
    final curve = math.pow(t, exponent).toDouble();
    return antiDeadZone + (1 - antiDeadZone) * curve;
  }

  static ({double x, double y}) _clampToUnitCircle(double x, double y) {
    if (!x.isFinite || !y.isFinite) return (x: 0, y: 0);
    final length = math.sqrt(x * x + y * y);
    if (length <= 1 || length == 0) return (x: x, y: y);
    return (x: x / length, y: y / length);
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is StickResponse &&
          other.deadZone == deadZone &&
          other.deadZoneShape == deadZoneShape &&
          other.antiDeadZone == antiDeadZone &&
          other.outerDeadZone == outerDeadZone &&
          other.exponent == exponent;

  @override
  int get hashCode => Object.hash(
    deadZone,
    deadZoneShape,
    antiDeadZone,
    outerDeadZone,
    exponent,
  );

  @override
  String toString() =>
      'StickResponse(deadZone: $deadZone, deadZoneShape: $deadZoneShape, '
      'antiDeadZone: $antiDeadZone, outerDeadZone: $outerDeadZone, '
      'exponent: $exponent)';
}
