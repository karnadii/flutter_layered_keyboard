// The core's device types are marked experimental, and this package follows them.
// ignore_for_file: experimental_member_use

import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart'
    show DPadDirection, HatSwitchPosition;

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
