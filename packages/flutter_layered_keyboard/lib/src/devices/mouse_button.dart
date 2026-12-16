/// A button of an emulated mouse, in HID button-bit order.
enum MouseButton {
  /// The primary button, the left one on a right-handed mouse.
  left,

  /// The secondary button, the right one on a right-handed mouse.
  right,

  /// The middle button, usually the wheel click.
  middle,

  /// The back button.
  back,

  /// The forward button.
  forward,
}
