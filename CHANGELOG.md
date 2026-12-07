## 0.1.0-dev.1

First pre-release. The API may still change.

- `LayeredKeyboardInput` replaces the device keyboard for the app's text
  fields, with per-field options and a switch back to the device keyboard.
- `LayeredKeyboard` and `LayeredKeyboardController` with ZMK-style layers:
  `&to`, `&mo`, `&tog`, `&sl`, `&trans`, `&none`, hold-tap, macros and
  conditional layers.
- Press previews, long-press alternates, key repeat, word delete by swiping on
  Backspace and cursor control on the spacebar.
- `TextInputHandler` with auto-capitalization, double-space period and undo.
- Built-in themes, `KeyboardTheme.fromSeed` and `KeyboardTheme.fromPalette`.
- `KeyboardToolbar` with layout tabs and buttons, and `ModifierIndicatorBar`.
- Custom key widgets, captions, `keyBuilder` and `LayeredKeyboardHost` for your
  own layouts.
- `KeyboardFeedback` for haptics and sound.
- Screen reader labels and D-pad focus navigation.
- US English, programmer, numeric, calculator and navigation keymaps.
