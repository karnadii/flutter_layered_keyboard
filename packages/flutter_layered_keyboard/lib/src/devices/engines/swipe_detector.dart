// The engines are pure Dart: they may import only dart:core, dart:math,
// dart:async, package:collection and package:meta, and never Flutter. The
// test test/devices/engine_boundary_test.dart enforces the imports.

/// The direction a multi-finger swipe went.
///
/// Closed: a `switch` over every value needs no default case.
enum SwipeDirection {
  /// The fingers moved up.
  up,

  /// The fingers moved down.
  down,

  /// The fingers moved left.
  left,

  /// The fingers moved right.
  right,
}

/// Recognises one multi-finger swipe per gesture.
///
/// It follows the mean travel of the fingers from where each landed, so
/// fingers that spread apart do not count as a swipe. Once the mean passes
/// [threshold] along the dominant axis it reports one direction and stays
/// quiet until [reset].
///
/// Positions are plain doubles in logical pixels: X is positive to the right
/// and Y is positive down.
final class SwipeDetector {
  /// Creates a detector with [threshold] logical pixels of travel.
  ///
  /// The default is a short deliberate swipe on a small pad, not a drag
  /// across most of it.
  SwipeDetector({this.threshold = 28});

  /// The mean travel that fires a swipe.
  final double threshold;

  final Map<int, ({double x, double y})> _starts = {};
  final Map<int, ({double x, double y})> _positions = {};
  bool _hasFired = false;

  /// How many fingers the detector follows.
  int get fingerCount => _starts.length;

  /// Whether this gesture already fired.
  bool get hasFired => _hasFired;

  /// Starts following [pointer] at ([x], [y]).
  void start(int pointer, double x, double y) {
    _starts[pointer] = (x: x, y: y);
    _positions[pointer] = (x: x, y: y);
  }

  /// Moves [pointer] to ([x], [y]).
  void move(int pointer, double x, double y) {
    if (!_starts.containsKey(pointer)) return;
    _positions[pointer] = (x: x, y: y);
  }

  /// Stops following [pointer].
  void end(int pointer) {
    _starts.remove(pointer);
    _positions.remove(pointer);
  }

  /// Checks the mean travel and returns the direction once it passes.
  ///
  /// It returns null before the threshold and after the one report of the
  /// gesture.
  SwipeDirection? update() {
    if (_hasFired || _starts.isEmpty) return null;
    var dx = 0.0;
    var dy = 0.0;
    for (final entry in _starts.entries) {
      final position = _positions[entry.key];
      if (position == null) continue;
      dx += position.x - entry.value.x;
      dy += position.y - entry.value.y;
    }
    dx /= _starts.length;
    dy /= _starts.length;
    if (dx.abs() < threshold && dy.abs() < threshold) return null;
    _hasFired = true;
    if (dx.abs() >= dy.abs()) {
      return dx >= 0 ? SwipeDirection.right : SwipeDirection.left;
    }
    return dy >= 0 ? SwipeDirection.down : SwipeDirection.up;
  }

  /// Forgets the gesture, as all fingers lifting does.
  void reset() {
    _starts.clear();
    _positions.clear();
    _hasFired = false;
  }
}
