// The engines are pure Dart: they may import only dart:core, dart:math,
// dart:async, package:collection and package:meta, and never Flutter. The
// test test/devices/engine_boundary_test.dart enforces the imports.

import 'dart:math' as math;

/// Measures how a group of fingers moved, spread and turned together.
///
/// Everything is relative to where the fingers were at [start], so a caller
/// restarts it when a finger lands or lifts. Positions are plain doubles in
/// logical pixels: X is positive to the right and Y is positive down, so a
/// positive [rotation] is clockwise.
final class FingerTransform {
  final Map<int, ({double x, double y})> _starts = {};
  final Map<int, ({double x, double y})> _positions = {};
  final Map<int, int> _moves = {};
  double _rotation = 0;

  /// How many fingers are measured.
  int get fingerCount => _starts.length;

  /// Starts measuring [fingers] from their positions now.
  void start(Map<int, ({double x, double y})> fingers) {
    _starts
      ..clear()
      ..addAll(fingers);
    _positions
      ..clear()
      ..addAll(fingers);
    _moves.clear();
    _rotation = 0;
  }

  /// Corrects where [pointer] started, before it moves.
  void place(int pointer, double x, double y) {
    if (!_starts.containsKey(pointer)) return;
    _starts[pointer] = (x: x, y: y);
    _positions[pointer] = (x: x, y: y);
  }

  /// Moves [pointer] to ([x], [y]).
  void move(int pointer, double x, double y) {
    final previous = _positions[pointer];
    if (previous == null) return;
    final before = _center(_positions);
    final beforeAngle = math.atan2(
      previous.y - before.y,
      previous.x - before.x,
    );
    final isOffCenter =
        _distance(previous, before) > 1e-6 && _positions.length > 1;
    _positions[pointer] = (x: x, y: y);
    _moves.update(pointer, (count) => count + 1, ifAbsent: () => 1);
    if (!isOffCenter) return;
    // The others turn too, because the centre they are measured from moves.
    // Adding up the small turns lets the rotation pass a half turn.
    final after = _center(_positions);
    var turned = 0.0;
    for (final entry in _positions.entries) {
      final old = entry.key == pointer ? previous : entry.value;
      final oldAngle = entry.key == pointer
          ? beforeAngle
          : math.atan2(old.y - before.y, old.x - before.x);
      final newAngle = math.atan2(
        entry.value.y - after.y,
        entry.value.x - after.x,
      );
      turned += _wrap(newAngle - oldAngle);
    }
    _rotation += turned / _positions.length;
  }

  /// The mean travel of the fingers.
  ({double x, double y}) get travel {
    if (_starts.isEmpty) return (x: 0, y: 0);
    final from = _center(_starts);
    final to = _center(_positions);
    return (x: to.x - from.x, y: to.y - from.y);
  }

  /// The distance of the fingers from their centre, compared to the start.
  ///
  /// It is 1 with a single finger, or with fingers that started in one spot.
  double get scale {
    final before = _radius(_starts);
    return before < 1e-6 ? 1 : _radius(_positions) / before;
  }

  /// How much farther the fingers are from each other, in pixels.
  ///
  /// Two fingers give the change of the distance between them.
  double get spread => 2 * (_radius(_positions) - _radius(_starts));

  /// The turn of the fingers around their centre, in radians.
  double get rotation => _rotation;

  /// The length of the arc the fingers turned by, in the same measure as
  /// [spread].
  double get arc => 2 * _radius(_positions) * _rotation;

  /// Whether every finger has moved.
  bool get hasEveryFingerMoved => _moves.length == _starts.length;

  /// The most moves that one finger made.
  int get mostMoves => _moves.values.fold(0, math.max);

  /// Forgets the fingers.
  void reset() {
    _starts.clear();
    _positions.clear();
    _moves.clear();
    _rotation = 0;
  }

  static ({double x, double y}) _center(
    Map<int, ({double x, double y})> points,
  ) {
    var x = 0.0;
    var y = 0.0;
    for (final point in points.values) {
      x += point.x;
      y += point.y;
    }
    return (x: x / points.length, y: y / points.length);
  }

  static double _radius(Map<int, ({double x, double y})> points) {
    if (points.isEmpty) return 0;
    final center = _center(points);
    var sum = 0.0;
    for (final point in points.values) {
      sum += _distance(point, center);
    }
    return sum / points.length;
  }

  static double _distance(({double x, double y}) a, ({double x, double y}) b) =>
      math.sqrt(math.pow(a.x - b.x, 2) + math.pow(a.y - b.y, 2));

  static double _wrap(double angle) {
    if (!angle.isFinite) return 0;
    var wrapped = angle.remainder(2 * math.pi);
    if (wrapped > math.pi) {
      wrapped -= 2 * math.pi;
    } else if (wrapped < -math.pi) {
      wrapped += 2 * math.pi;
    }
    return wrapped;
  }
}

/// What two fingers on a touchpad do together.
///
/// A minor release may add values: end a `switch` with a default case.
enum TwoFingerMotion {
  /// The fingers travel the same way.
  scroll,

  /// The fingers move apart or together.
  pinch,

  /// The fingers turn around each other.
  rotate,
}

/// Tells what two fingers do, or null while it is too early to say.
///
/// [slop] is the motion that counts as intended. Fingers report their moves
/// one after the other, so a scroll looks like a pinch until the second
/// finger follows. A finger that moves alone is therefore believed only after
/// several moves, as when the thumb rests and the index finger pinches.
TwoFingerMotion? classifyTwoFingers(
  FingerTransform fingers, {
  required double slop,
}) {
  final travel = fingers.travel;
  final travelled = math.sqrt(travel.x * travel.x + travel.y * travel.y);
  final spread = fingers.spread.abs();
  final arc = fingers.arc.abs();
  final relative = math.max(spread, arc);
  if (relative > slop && relative > 1.5 * travelled) {
    if (!fingers.hasEveryFingerMoved && fingers.mostMoves < 4) return null;
    // A pinch is never quite straight, so a turn has to stand out.
    return arc > 1.5 * spread ? TwoFingerMotion.rotate : TwoFingerMotion.pinch;
  }
  return travelled > slop ? TwoFingerMotion.scroll : null;
}
