import 'package:meta/meta.dart' show experimental;

/// Where text-capable key actions go.
///
/// Explicit device actions, such as `KeyboardAction.deviceKey` or
/// `KeyboardAction.mouseButton`, always go to the emulated devices, whatever
/// this is. It only decides the structural actions: enter, backspace, the
/// arrows, Shift, modifiers and the rest of the fixed table.
///
/// A minor release may add values: end a `switch` with a default case.
@experimental
enum KeyboardOutput {
  /// To the text path: `onKeyEvent` and `attachTarget`, as without devices.
  textInput,

  /// To the emulated devices, as physical keys.
  ///
  /// Select all, undo and redo become Ctrl chords, which assumes a Windows or
  /// Linux host.
  emulatedDevices,

  /// To both: text on taps and repeats, devices on presses and releases.
  both,
}
