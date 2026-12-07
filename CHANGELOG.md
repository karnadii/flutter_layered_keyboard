## Unreleased

- `InputComposer`, the pipeline between a keyboard and a `TextTarget`. It
  expands macros, keeps composing words together, turns a double space into a
  period and hints when Shift should be on. `TextInputHandler` and
  `LayeredKeyboardInput` run the same pipeline, and each key reaches the field
  as one batched update, so formatters and callbacks run once.
- `WordComposer`, a pluggable word stage for `InputComposer` and
  `TextInputHandler` (`wordComposer:`). The pipeline only calls it for fields
  that allow word work and resets it when a word ends, so a host can add a
  dictionary, an input method or an autocorrect policy.
- Text edits no longer clear the composing range. They shift it, or clear it
  only when the edit overlaps it.
- `TextTargetHints.isAutocorrectEnabled` says whether a field wants its words
  corrected. The double-space period is still suppressed in obscured and
  non-prose fields.
- `TextTarget`, a text editing interface for keyboards and composers, with
  `TextEditingControllerTarget` for a plain controller and
  `TextInputClientTarget` for the focused field of `LayeredKeyboardInput`,
  reached with `LayeredKeyboardInput.textTargetOf`. `TextTargetHints` describes
  the field.
- Built-in layouts chosen from the field type: US English letters, email, URL,
  password, phone, numeric, date/time and a compact digit pad.
  `DefaultKeymapResolver` exposes one replaceable slot per layout.
- `TextInputType.none` fields no longer show the keyboard, so custom editors can
  share a controller with an inline keyboard.
- Showing a password no longer changes the keymap, layer or keyboard height.
- Enter keys follow all `TextInputAction` values, and a custom `actionLabel` is
  shown as text.
- Double-space period is suppressed in obscured and non-prose fields.
- `KeyId` names a logical key across layers. A transparent key falls through to
  the same id lower in the stack; keys without an explicit id still fall through
  by position because rows-built layers name their slots by position. `space`,
  `enter`, `backspace` and `shift` carry ids already.
- Switching back from the device keyboard waits for its viewport inset to
  clear, so the app keyboard is laid out against the restored viewport instead
  of the shrunken one.
- On web, the browser's visual viewport is reset when the app keyboard takes
  over, so a mobile browser's focus scroll cannot leave the keyboard near the
  top of the screen.
- Touch ownership moved to the keyboard: a pointer stays bound to the key it
  pressed, across layer, keymap and layout changes, and gets exactly one
  release. A relayout under a held finger no longer cancels the press.
- A key that disappears while held is released when the finger lifts, not when
  it disappears, so a held modifier stays held until then.
- The key area is laid out from the layout tree with `CustomMultiChildLayout`,
  placing each key by its resolved geometry. The layout tree is now the public
  model; `KeyboardLayer.rows` still writes rows.
- The layout tree is public: `LayoutNode`, `RowNode`, `ColumnNode`, `GridNode`,
  `GridCell`, `LayoutChild`, `KeySlot`, `Gap`, `KeyboardLayout` and
  `KeyGeometry` are exported.

Breaking changes:

- `KeyDefinition` is now `KeyBinding`, and key size moved from the binding to
  the layout. `KeyBinding` has no `flex`, no `spacer` constructor, and there is
  no `SpacerAction` or `KeyRole.spacer`.

  Before:

  ```dart
  KeyboardLayer(
    name: 'letters',
    rows: [
      [
        KeyDefinition(action: KeyboardAction.character('q'), label: 'q'),
        KeyDefinition.spacer(flex: 0.5),
        KeyDefinition.space(flex: 3),
      ],
    ],
  )
  ```

  After:

  ```dart
  KeyboardLayer.rows('letters', [
    [
      KeyBinding.char('q'),
      const RowGap(flex: 0.5),
      RowSpan(const KeyBinding.space(), 3),
    ],
  ])
  ```

  A plain `KeyBinding` is one unit wide; `RowSpan` and `RowGap` set other
  widths. The named function keys no longer carry a default width, so give
  `shift`, `backspace` and `enter` 1.5 units and `space` 5 where the rows used
  to assume it.

- Rows are built at run time, so `KeyboardLayer.rows` and the built-in keymaps
  such as `UsEnKeymap.defaultKeymap` are `final`, not `const`. Remove `const`
  from expressions that use them.

- `KeyboardLayer` holds `bindings` and a `layoutId` instead of `rows`, and
  `KeyboardKeymap` holds the layouts. `KeyboardLayer.rows` builds both from
  rows. A keymap written by hand passes its layouts:

  ```dart
  final keymap = KeyboardKeymap(
    name: 'grid',
    defaultLayerName: 'default',
    layouts: {'grid': gridLayout},
    layers: {
      'default': KeyboardLayer(
        name: 'default',
        layoutId: 'grid',
        bindings: {KeyId('a'): KeyBinding.char('a')},
      ),
    },
  );
  ```

- Transparent keys fall through only by id. A rows-built layer names its slots
  by position (`auto:<row>:<column>`), so a transparent key without an id still
  falls through to the same position. A missing id does nothing. Shared ids
  carry across layers with different layouts.

- `LayeredKeyboard.rowCount` is now `bodyUnits`, a `double`. `KeyboardKeymap`
  has `bodyUnits`, the tallest layout, and `LayeredKeyboardInput` sizes its
  keyboard to it. `LayeredKeyboard` still pins the height only when you pass it.

- `KeyboardKeymap.mapKeys` is now `mapBindings`, and `KeyboardLayer.mapKeys` is
  `mapBindings` too. The callback gets the layer name, slot id and binding.
  `KeyboardLayer.withRow` is gone.

- Number and phone fields get new built-in layouts instead of the old numeric
  keymap. Use `resolveKeymap` or `LayeredKeyboardInputOptions` to keep the old
  one.
- `TextInputType.none` fields now show no keyboard. To drive `LayeredKeyboard`
  directly, use a field with that type as before; to show the app keyboard on
  such a field, supply a keymap in `LayeredKeyboardInputOptions`.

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
