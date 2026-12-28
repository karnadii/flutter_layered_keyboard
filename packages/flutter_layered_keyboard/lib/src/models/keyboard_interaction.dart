/// How the keys of a keyboard respond to touches.
///
/// Pass one as `LayeredKeyboard(interaction: …)`, or to
/// `LayeredKeyboardInput(interaction: …)` for the app-wide keyboard.
///
/// A minor release may add values: end a `switch` with a default case.
enum KeyboardInteraction {
  /// Keys press as usual: taps type, hold-taps decide, and every other
  /// gesture works as it does on a typing keyboard. This is the default.
  typing,

  /// Touches select keys instead of pressing them, for a keymap editor.
  ///
  /// A tap on a key slot, an empty slot or a sensor slot calls
  /// `LayeredKeyboard.onKeySelected` with that slot. No action runs and
  /// no `LayeredKeyboardEvent` is sent. There are no press popups,
  /// alternates, slides, swipes, repeat or sensor engines; the key
  /// shows its pressed look while the finger is down. D-pad focus
  /// works, and Enter or Space on the focused key selects it.
  select,

  /// Touch input is ignored completely, for a keyboard tester or an
  /// overlay.
  ///
  /// Keys show only what the host sets with
  /// `LayeredKeyboardController.showPressed` and with key marks.
  /// Pointer events pass through to the widgets behind the keyboard,
  /// as with `IgnorePointer`, and semantics show the keys as
  /// read-only.
  display,
}
