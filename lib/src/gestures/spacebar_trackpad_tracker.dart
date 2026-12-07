import 'package:flutter/foundation.dart';

/// The cursor-move decision produced by
/// [SpacebarTrackpadTracker.decideMove].
///
/// A decision with [shouldEmit] equal to `false` has [jumpCount] `0` and
/// [direction] `0`; otherwise [direction] is `1` for right, `-1` for left and
/// [jumpCount] is the number of arrow taps to emit (`1`, `2`, or `3`).
@immutable
class SpacebarMoveDecision {
  /// Creates a move decision.
  const SpacebarMoveDecision({
    required this.jumpCount,
    required this.direction,
    required this.shouldEmit,
  });

  /// Number of arrow taps to emit; `0` when [shouldEmit] is `false`.
  final int jumpCount;

  /// `1` for a rightward move, `-1` for leftward, `0` for no move.
  final int direction;

  /// Whether the caller should emit [jumpCount] moves in [direction].
  final bool shouldEmit;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is SpacebarMoveDecision &&
            other.jumpCount == jumpCount &&
            other.direction == direction &&
            other.shouldEmit == shouldEmit;
  }

  @override
  int get hashCode => Object.hash(jumpCount, direction, shouldEmit);
}

/// Converts a horizontal delta measured over [sinceLastMove] into the
/// equivalent delta for one 60 Hz frame.
///
/// The tracker's acceleration tiers are calibrated for 60 Hz input. Dividing
/// the delta by the elapsed time gives logical pixels per second; multiplying
/// by one 60 Hz frame normalises any device refresh rate back to that scale.
/// A missing or non-positive interval falls back to the slow tier (zero
/// velocity) so a malformed first timestamp cannot turn a large delta into a
/// three-jump event; distance thresholds still use the raw pointer position.
double normalizeTrackpadDeltaTo60Hz({
  required double deltaX,
  required Duration? sinceLastMove,
  Duration frame = const Duration(microseconds: 16667),
}) {
  if (sinceLastMove == null || sinceLastMove.inMicroseconds <= 0) {
    return 0;
  }
  final seconds = sinceLastMove.inMicroseconds / 1000000.0;
  final pixelsPerSecond = deltaX / seconds;
  return pixelsPerSecond * (frame.inMicroseconds / 1000000.0);
}

/// The threshold and velocity state of the spacebar trackpad gesture.
///
/// It maps pointer movement to cursor steps and has no side effects; the
/// caller acts on the result.
class SpacebarTrackpadTracker {
  /// Creates a tracker with the given thresholds.
  SpacebarTrackpadTracker({
    this.threshold = defaultThreshold,
    this.fastVelocity = fastVelocityThreshold,
    this.mediumVelocity = mediumVelocityThreshold,
  });

  /// Default horizontal movement threshold, in logical pixels.
  static const double defaultThreshold = 15.0;

  /// Velocity above which three characters are skipped per emitted step.
  static const double fastVelocityThreshold = 15.0;

  /// Velocity above which two characters are skipped per emitted step.
  static const double mediumVelocityThreshold = 8.0;

  /// Horizontal threshold used for activation and for normal step emission.
  final double threshold;

  /// Velocity above which the fast (three-character) tier applies.
  final double fastVelocity;

  /// Velocity above which the medium (two-character) tier applies.
  final double mediumVelocity;

  double _startX = 0;
  bool _activated = false;

  /// The x position that the next delta is measured from.
  double get startX => _startX;

  /// Whether trackpad mode has been activated.
  bool get isActivated => _activated;

  /// Begins tracking from [x] and clears the activation flag.
  void start(double x) {
    _startX = x;
    _activated = false;
  }

  /// Whether a move to [x] crosses the activation threshold.
  ///
  /// The comparison is absolute, so both left and right movement can activate
  /// the trackpad.
  bool shouldActivate(double x) => (x - _startX).abs() > threshold;

  /// Latches the activation flag.
  ///
  /// The caller invokes this after [shouldActivate] returns `true`, alongside
  /// its own visual and controller side effects.
  void activate() {
    _activated = true;
  }

  /// Computes the cursor-move decision for a pointer at [x] with horizontal
  /// velocity [velocityX].
  ///
  /// [velocityX] is an absolute, 60 Hz-normalised movement per event (always
  /// non-negative). Callers should convert raw deltas with
  /// [normalizeTrackpadDeltaTo60Hz] so the tiers are frame-rate independent.
  /// Velocities above
  /// [fastVelocity] produce three jumps and raise the effective threshold to
  /// `threshold * 1.5`; velocities above [mediumVelocity] produce two jumps;
  /// everything else produces one.
  SpacebarMoveDecision decideMove({
    required double x,
    required double velocityX,
  }) {
    final deltaX = x - _startX;

    final int jumpCount;
    final double effectiveThreshold;
    if (velocityX > fastVelocity) {
      jumpCount = 3;
      effectiveThreshold = threshold * 1.5;
    } else if (velocityX > mediumVelocity) {
      jumpCount = 2;
      effectiveThreshold = threshold;
    } else {
      jumpCount = 1;
      effectiveThreshold = threshold;
    }

    if (deltaX.abs() <= effectiveThreshold) {
      return const SpacebarMoveDecision(
        jumpCount: 0,
        direction: 0,
        shouldEmit: false,
      );
    }

    return SpacebarMoveDecision(
      jumpCount: jumpCount,
      direction: deltaX > 0 ? 1 : -1,
      shouldEmit: true,
    );
  }

  /// Re-bases the delta anchor to [x] after an emitted move.
  void resetAnchor(double x) {
    _startX = x;
  }

  /// Clears the anchor and activation flag.
  void reset() {
    _startX = 0;
    _activated = false;
  }
}
