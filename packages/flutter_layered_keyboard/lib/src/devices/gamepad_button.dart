import 'package:meta/meta.dart' show experimental;

/// A button of an emulated gamepad, named by position.
///
/// The names follow SDL and the W3C standard gamepad, not brand letters:
/// [south] is the bottom button, [east] is the right one, and so on.
///
/// A minor release may add values: end a `switch` with a default case.
@experimental
enum GamepadButton {
  /// The bottom face button (A on an Xbox pad, cross on a PlayStation pad).
  south,

  /// The right face button (B, circle).
  east,

  /// The left face button (X, square).
  west,

  /// The top face button (Y, triangle).
  north,

  /// The shoulder bumper above the left trigger.
  leftShoulder,

  /// The shoulder bumper above the right trigger.
  rightShoulder,

  /// The left stick pressed in.
  leftStickPress,

  /// The right stick pressed in.
  rightStickPress,

  /// Select, back or share.
  select,

  /// Start, forward or options.
  start,

  /// The guide or home button.
  home,

  /// The first extra button.
  misc1,

  /// The second extra button.
  misc2,

  /// The third extra button.
  misc3,

  /// The fourth extra button.
  misc4,
}

/// One of the six fixed analog axes of a gamepad.
///
/// Closed: a `switch` over every value needs no default case.
@experimental
enum GamepadAxis {
  /// The horizontal axis of the left stick.
  leftStickX,

  /// The vertical axis of the left stick, positive down.
  leftStickY,

  /// The horizontal axis of the right stick.
  rightStickX,

  /// The vertical axis of the right stick, positive down.
  rightStickY,

  /// The left trigger, from 0 to 1.
  leftTrigger,

  /// The right trigger, from 0 to 1.
  rightTrigger,
}

/// An analog axis of a gamepad beyond the two sticks and triggers.
///
/// A minor release may add values: end a `switch` with a default case.
@experimental
enum AuxiliaryAxis {
  /// Throttle, usually unipolar.
  throttle,

  /// Rudder, usually bipolar.
  rudder,

  /// Twist of the stick, usually bipolar.
  twist,

  /// A slider, usually unipolar.
  slider,

  /// A dial, usually bipolar.
  dial,
}
