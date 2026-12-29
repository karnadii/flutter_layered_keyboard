// The engines are pure Dart: they may import only dart:core, dart:math,
// dart:async, package:collection and package:meta, and never Flutter. The
// test test/devices/engine_boundary_test.dart enforces the imports.

/// A speed-dependent pointer gain, off below a threshold.
///
/// A host already accelerates a real pointer, so a touchpad leaves this off by
/// default. When it is on, the gain stays 1 up to [threshold] and then rises
/// linearly to [maxGain] at twice the threshold, so a slow drag is precise and
/// a fast flick crosses the screen.
final class PointerAccelerationCurve {
  /// Creates a curve with [threshold] in logical pixels per second.
  ///
  /// [threshold] must not be negative and [maxGain] must be at least 1.
  const PointerAccelerationCurve({
    required this.threshold,
    required this.maxGain,
  });

  /// The speed, in logical pixels per second, below which the gain is 1.
  final double threshold;

  /// The gain at twice [threshold] and beyond.
  final double maxGain;

  /// The multiplier for a pointer moving at [speed] logical pixels per second.
  double gainFor(double speed) {
    if (speed.isNaN || speed <= 0 || speed <= threshold) return 1;
    if (!speed.isFinite) return maxGain;
    if (!(threshold > 0)) return maxGain;
    final t = ((speed - threshold) / threshold).clamp(0.0, 1.0);
    return 1 + (maxGain - 1) * t;
  }

  /// Throws an [ArgumentError] when an option is out of range.
  void validate() {
    if (threshold < 0 || !threshold.isFinite) {
      throw ArgumentError.value(
        threshold,
        'PointerAcceleration.threshold',
        'must be finite and not negative',
      );
    }
    if (!(maxGain >= 1) || !maxGain.isFinite) {
      throw ArgumentError.value(
        maxGain,
        'PointerAcceleration.maxGain',
        'must be finite and at least 1',
      );
    }
  }
}
