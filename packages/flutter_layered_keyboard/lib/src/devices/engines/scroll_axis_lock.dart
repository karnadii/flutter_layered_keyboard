// The engines are pure Dart: they may import only dart:core, dart:math,
// dart:async, package:collection and package:meta, and never Flutter. The
// test test/devices/engine_boundary_test.dart enforces the imports.

/// The axis a scroll gesture drives.
///
/// Closed: a `switch` over every value needs no default case.
enum ScrollAxis {
  /// Left and right.
  horizontal,

  /// Up and down.
  vertical,
}

/// Keeps a scrolling gesture on one axis, switching only when the motion
/// clearly changes.
///
/// A finger that scrolls mostly vertically still drifts sideways, so the first
/// axis that moves is locked and the other is dropped. The lock has hysteresis:
/// the other axis must pass the locked one by [lockRatio] plus [reversal]
/// pixels before it takes over, so a wobble never flips the direction. A
/// reversal of the locked axis past [reversal] unlocks it so the next motion
/// picks again.
///
/// Inputs are plain doubles in logical pixels: X is positive to the right and
/// Y is positive down, as in HID.
final class ScrollAxisLock {
  /// Creates an axis lock.
  ///
  /// [activation] is the travel that picks the first axis, [lockRatio] how much
  /// the other axis must dominate to switch, and [reversal] the travel that
  /// counts as a clear change of mind.
  ScrollAxisLock({this.activation = 1, this.lockRatio = 2, this.reversal = 4});

  /// The travel that picks the first axis.
  final double activation;

  /// How much the other axis must dominate to switch.
  final double lockRatio;

  /// The travel that counts as a clear change of mind.
  final double reversal;

  ScrollAxis? _axis;
  double _lockedTravel = 0;
  double _otherTravel = 0;
  double _pendingX = 0;
  double _pendingY = 0;

  /// The locked axis, or null before the first motion.
  ScrollAxis? get axis => _axis;

  /// Filters one delta through the lock.
  ///
  /// It returns the part of the motion that the locked axis keeps, with the
  /// other axis dropped.
  ({double x, double y}) filter(double dx, double dy) {
    final axis = _axis;
    if (axis == null) {
      _pendingX += dx;
      _pendingY += dy;
      if (_pendingX.abs() < activation && _pendingY.abs() < activation) {
        return (x: 0, y: 0);
      }
      _axis = _pendingX.abs() >= _pendingY.abs()
          ? ScrollAxis.horizontal
          : ScrollAxis.vertical;
      _lockedTravel = _axis == ScrollAxis.horizontal ? _pendingX : _pendingY;
      _otherTravel = _axis == ScrollAxis.horizontal ? _pendingY : _pendingX;
      _pendingX = 0;
      _pendingY = 0;
      return _axis == ScrollAxis.horizontal ? (x: dx, y: 0) : (x: 0, y: dy);
    }

    final lockedDelta = axis == ScrollAxis.horizontal ? dx : dy;
    final otherDelta = axis == ScrollAxis.horizontal ? dy : dx;
    final previous = _lockedTravel;
    _lockedTravel += lockedDelta;
    _otherTravel += otherDelta;

    // A reversal of the locked axis past the hysteresis unlocks and re-picks.
    if (lockedDelta != 0 &&
        previous.sign != 0 &&
        lockedDelta.sign != previous.sign &&
        _lockedTravel.abs() < reversal) {
      _axis = null;
      _lockedTravel = 0;
      _otherTravel = 0;
      _pendingX = 0;
      _pendingY = 0;
      return (x: 0, y: 0);
    }

    if (_otherTravel.abs() > _lockedTravel.abs() * lockRatio + reversal) {
      final switched = axis == ScrollAxis.horizontal
          ? ScrollAxis.vertical
          : ScrollAxis.horizontal;
      _axis = switched;
      _lockedTravel = _otherTravel;
      _otherTravel = 0;
      return switched == ScrollAxis.horizontal ? (x: dx, y: 0) : (x: 0, y: dy);
    }

    return axis == ScrollAxis.horizontal ? (x: dx, y: 0) : (x: 0, y: dy);
  }

  /// Forgets the lock, as a new touch does.
  void reset() {
    _axis = null;
    _lockedTravel = 0;
    _otherTravel = 0;
    _pendingX = 0;
    _pendingY = 0;
  }
}
