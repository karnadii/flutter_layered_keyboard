// The engines are pure Dart: they may import only dart:core, dart:math,
// dart:async, package:collection and package:meta, and never Flutter. The
// test test/devices/engine_boundary_test.dart enforces the imports.

/// A digital trigger threshold with hysteresis.
///
/// A trigger value from 0 to 1 presses its digital button at [threshold] and
/// releases it only below [threshold] minus [hysteresis]. The band between the
/// two stops a button from chattering while the value rests near the
/// threshold.
final class TriggerThreshold {
  /// Creates a threshold.
  ///
  /// [threshold] is from 0 to 1 and [hysteresis] is from 0 to 1.
  const TriggerThreshold({this.threshold = 0.5, this.hysteresis = 0.05});

  /// The value where the digital button presses.
  final double threshold;

  /// How far below [threshold] the button releases.
  final double hysteresis;

  /// Whether the button is pressed at [value], given its previous state.
  ///
  /// Pass [wasPressed] from the last result so the hysteresis band holds.
  bool resolve(double value, {required bool wasPressed}) =>
      wasPressed ? value >= threshold - hysteresis : value >= threshold;

  /// Throws an [ArgumentError] when an option is out of range.
  void validate() {
    if (!(threshold >= 0 && threshold <= 1)) {
      throw ArgumentError.value(
        threshold,
        'TriggerThreshold.threshold',
        'must be from 0 to 1',
      );
    }
    if (!(hysteresis >= 0 && hysteresis <= 1)) {
      throw ArgumentError.value(
        hysteresis,
        'TriggerThreshold.hysteresis',
        'must be from 0 to 1',
      );
    }
  }
}
