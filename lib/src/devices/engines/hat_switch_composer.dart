// The engines are pure Dart: they may import only dart:core, dart:math,
// dart:async and package:collection, and never Flutter. The test
// test/devices/engine_boundary_test.dart enforces the imports.

/// One of the four D-pad buttons that feed the hat switch.
///
/// The hat is composed from these cardinals, not from a diagonal button: a
/// diagonal is two cardinals held together.
enum DPadDirection {
  /// Up.
  up,

  /// Down.
  down,

  /// Left.
  left,

  /// Right.
  right,
}

/// The position of a hat switch: eight directions clockwise from up, or
/// neutral.
///
/// This is the HID hat switch value order, with [neutral] for "no direction".
enum HatSwitchPosition {
  /// No direction is held.
  neutral,

  /// Up.
  up,

  /// Up and right.
  upRight,

  /// Right.
  right,

  /// Down and right.
  downRight,

  /// Down.
  down,

  /// Down and left.
  downLeft,

  /// Left.
  left,

  /// Up and left.
  upLeft,
}

/// Composes held D-pad cardinals into a hat switch position.
///
/// Opposites cancel per axis (SOCD cleaning): up with down is vertically
/// neutral and left with right is horizontally neutral, so a held diagonal
/// stays a clean diagonal.
class HatSwitchComposer {
  /// Creates a composer.
  const HatSwitchComposer();

  /// The position for the [held] cardinals.
  HatSwitchPosition compose(Set<DPadDirection> held) {
    final horizontal =
        (held.contains(DPadDirection.right) ? 1 : 0) -
        (held.contains(DPadDirection.left) ? 1 : 0);
    final vertical =
        (held.contains(DPadDirection.down) ? 1 : 0) -
        (held.contains(DPadDirection.up) ? 1 : 0);
    return switch ((horizontal, vertical)) {
      (0, 0) => HatSwitchPosition.neutral,
      (0, -1) => HatSwitchPosition.up,
      (1, -1) => HatSwitchPosition.upRight,
      (1, 0) => HatSwitchPosition.right,
      (1, 1) => HatSwitchPosition.downRight,
      (0, 1) => HatSwitchPosition.down,
      (-1, 1) => HatSwitchPosition.downLeft,
      (-1, 0) => HatSwitchPosition.left,
      (-1, -1) => HatSwitchPosition.upLeft,
      _ => HatSwitchPosition.neutral,
    };
  }
}
