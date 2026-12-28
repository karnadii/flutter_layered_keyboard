/// The kind of a key, which decides how a theme styles it.
///
/// A minor release may add values: end a `switch` with a default case.
enum KeyRole {
  /// Standard character or snippet key.
  character,

  /// Spacebar key.
  space,

  /// Modifier key (Shift, Caps Lock, Ctrl, Alt, Meta).
  modifier,

  /// Layer switching key (`&to`, `&mo`, `&tog`, `&sl`, `&lt`).
  layer,

  /// Utility or editing command key (Backspace, Tab, arrows, Dismiss).
  action,

  /// The accented key: Enter, Done, Search, Send, Go or Next.
  primary,
}
