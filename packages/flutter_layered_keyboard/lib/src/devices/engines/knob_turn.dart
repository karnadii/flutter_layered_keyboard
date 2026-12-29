// The engines are pure Dart: they may import only dart:core, dart:math,
// dart:async, package:collection and package:meta, and never Flutter. The
// test test/devices/engine_boundary_test.dart enforces the imports.

import 'dart:math' as math;

/// Turns finger motion into degrees of a knob, positive clockwise.
///
/// Positions are relative to the middle of the knob in logical pixels, with X
/// positive to the right and Y positive down.
final class KnobTurn {
  /// Creates a measure for a knob of [radius] pixels.
  ///
  /// With [isDragged] the finger moves along a line instead of around the
  /// knob.
  KnobTurn({required this.radius, required this.isDragged});

  /// The radius of the knob, in logical pixels.
  final double radius;

  /// Whether the finger moves along a line instead of around the knob.
  final bool isDragged;

  /// The turn of a drag, in degrees per pixel.
  ///
  /// One detent of a 24-detent encoder takes 12 pixels, like a wheel's, and a
  /// knob with the usual sweep of 270 degrees takes 216 from end to end.
  static const double degreesPerPixel = 1.25;

  double? _x;
  double? _y;

  /// Starts at ([x], [y]), where the finger landed.
  void start(double x, double y) {
    _x = x;
    _y = y;
  }

  /// Moves the finger to ([x], [y]) and returns the turn in degrees.
  double move(double x, double y) {
    final fromX = _x ?? x;
    final fromY = _y ?? y;
    _x = x;
    _y = y;
    if (isDragged) return ((x - fromX) - (y - fromY)) * degreesPerPixel;
    // Near the middle a small motion is a large angle, so the knob does not
    // follow a finger that crosses it.
    final dead = radius * 0.2;
    if (math.sqrt(fromX * fromX + fromY * fromY) < dead ||
        math.sqrt(x * x + y * y) < dead) {
      return 0;
    }
    var turn = math.atan2(y, x) - math.atan2(fromY, fromX);
    if (turn > math.pi) turn -= 2 * math.pi;
    if (turn < -math.pi) turn += 2 * math.pi;
    return turn * 180 / math.pi;
  }
}
