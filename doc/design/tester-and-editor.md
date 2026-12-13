# Keyboard testers and keymap editors

What a host needs to build two kinds of app:
- a **keyboard tester**, where physical key presses light up the on-screen
  keys and keys that have been tested stay marked
- a **keymap editor** for its own firmware, where tapping a key selects it
  instead of typing, and the host assigns it a new binding

Both draw the keyboard the way it really looks: square 1u keys, with
1.25u, 1.5u and 2.25u keys at their true proportions, not stretched to
fill the screen.

This starts after the eight phases of `api-1.0.md` and before
`free-form-geometry.md`. It uses the final names from `api-1.0.md`
(`Keymap`, string ids, `KeyStyle`, `KeyboardSizing`, `KeyboardRuntime`).
**The names here are fixed**, and the "Rules for every phase" of
`api-1.0.md` and its PR process apply.

## Goals

1. **Small primitives, many apps.** The same few pieces serve testers,
   editors, typing tutors, heatmaps and stream overlays:
   - an interaction mode
   - pressing keys from code
   - marks on keys
   - true-unit sizing
2. **No new invariants broken.** A key pressed from code goes through the
   normal press path and gets exactly one release. Marks are paint only.
   In the select and display modes no action ever runs.
3. **The host owns the app.** Which keys count as tested, what a selection
   means, how firmware keycodes map to bindings, and how a keymap is saved
   or flashed to a board all belong to the host.

---

## Phase E1: interaction modes, pressing keys from code, key marks

### Interaction modes

- **`enum KeyboardInteraction { typing, select, display }`**, exported:
  - **`typing`:** today's behaviour. It is the default.
  - **`select`:** touches select keys instead of pressing them.
    - A tap on a key slot, or a sensor slot, calls `onKeySelected` with
      the slot. That includes **empty slots**, so an editor can assign to
      them.
    - No action runs and no `LayeredKeyboardEvent` is sent.
    - There are no press popups, alternates, slides, swipes, repeat or
      sensor engines.
    - The key shows its pressed look while the finger is down.
    - D-pad focus works, and Enter or Space on the focused key selects it.
    - Screen readers announce "Select" as the tap action.
  - **`display`:** touch input is ignored completely. Keys show only what
    the host sets with `showPressed` and marks. Pointer events pass through
    to the widgets behind, as with `IgnorePointer`. Semantics show the
    keys as read-only.
- **`LayeredKeyboard`** gains `interaction` and
  `onKeySelected: ValueChanged<KeySelection>?`.
  `LayeredKeyboardInput` passes `interaction` through to its keyboard.
- **`KeySelection`** is exported and `@immutable`, with:
  - `String slotId`
  - `String layerName`
  - `KeyBinding? binding`: null for an empty slot or a sensor
  - `bool isSensor`
  - `SensorBinding? sensorBinding`
  - `Rect bounds`: the slot's bounds in the keyboard's coordinates, so a
    popover can be placed next to it
- **Changing modes** while a key is held releases it the normal way first.

### Pressing keys from code

These replace the internal press entry points that phase 3 of
`api-1.0.md` moves into `KeyboardRuntime`. They are public on
`LayeredKeyboardController`.

- **`void pressKey(String keyId)`** and **`void releaseKey(String keyId)`:**
  - The binding is resolved on the current layer at press time, as a touch
    is.
  - The press goes through the normal path: layers, hold-tap, behaviours,
    one-shot modifiers and device output all apply, and events are sent.
  - A key already held from code is ignored if pressed again.
  - `releaseKey` without a matching press does nothing.
  - Releasing uses the binding that was pressed, even if the layer changed
    in between.
- **`Future<void> tapKey(String keyId, {Duration hold = const Duration(milliseconds: 40)})`**
  presses, waits `hold` on the controller's clock and timers, then
  releases.
- **`void releaseAllKeys()`** releases every key pressed from code.
  `dispose` calls it.
- **`void showPressed(String keyId, {required bool isPressed})`** changes
  only how the key looks. Nothing resolves, no event is sent and no action
  runs, in any interaction mode. It's for testers and overlays.
  `clearShownPressed()` clears all of them.
- **`ValueListenable<Set<String>> pressedKeyIds`:** the ids that look
  pressed, from touch, `pressKey` or `showPressed`. It sits next to the
  existing `pressedKeys`.
- Unknown ids throw an `ArgumentError` that names the id and the current
  layer.

### Key marks

- **`class KeyMarks extends ChangeNotifier`**, exported, holds marks by
  slot id:
  - `KeyMark? operator [](String slotId)`
  - `operator []=(String slotId, KeyMark? mark)`, where null removes the
    mark
  - `void setAll(Map<String, KeyMark> marks)`
  - `void clear()`
  - `Map<String, KeyMark> get all`, unmodifiable

  One notification goes out per call.
- **`@immutable class KeyMark`**, exported:
  - `const KeyMark({KeyStyle? style, Widget? badge, Alignment badgeAlignment = Alignment.topRight, String? semanticLabel, KeyMarkKind? kind})`
  - presets `const KeyMark.selected()`, `.success()`, `.warning()` and
    `.muted()`, which set `kind` and leave `style` null

  `enum KeyMarkKind { selected, success, warning, muted }`.
- **Theme.** `KeyboardTheme` gains a `mark` field of type
  `KeyboardMarkTheme`, with one `KeyStyle` per kind (`selected`,
  `success`, `warning`, `muted`), plus `copyWith`, `lerp` and defaults in
  every preset and in `fromSeed`:
  - `selected`: the accent colour, as a border and a tint
  - `success`: green, `warning`: amber, `muted`: half opacity

  A mark's own `style` is applied on top of its kind's style.
- **`LayeredKeyboard(marks: KeyMarks?)`.** Marks work on keys and sensors,
  in every interaction mode.
  - **Paint only.** A mark never changes layout, the label's position or
    the touch area.
  - **Layering, bottom to top:** base style, the binding's `style`, the
    mark, the pressed look, the focus ring.
  - **Badge:** laid out in a square a quarter of the keycap's shorter side,
    at `badgeAlignment` inside the keycap, and never resized by the
    package.
  - **Semantics:** a mark's `semanticLabel` is appended to the key's label,
    for example "A, tested".

### Exit gate

- **Select mode:** widget tests for:
  - a tap on a key, an empty slot and a sensor
  - no events and no actions
  - D-pad focus with Enter
  - switching modes while a key is held
- **Display mode:** pointers pass through, and `showPressed` paints.
- **Pressing from code:**
  - `pressKey` and `releaseKey` across a layer change
  - hold-tap through `tapKey` in `fake_async`
  - one release per press under `dispose`
  - unknown ids
- **Marks:** paint and semantics, and stacking with pressed and focus.
- **New goldens:** `layered_keyboard_marks.png` and
  `layered_keyboard_select_mode.png`. Existing goldens don't change.

---

## Phase E2: true-unit sizing, `KeymapView`, hardware mirroring, edit helpers

### True-unit sizing

Today a keyboard fills the width it is given, and its height comes from
`bodyUnits` or the host. Keys stretch, so a 1u key is rarely square.
Physical keyboards are drawn in units instead: 1u is a square, and wider
keys are exact multiples of it.

- **New constructor `KeyboardSizing.units(...)`** on the
  `KeyboardSizing` from phase 4 of `api-1.0.md`:

  ```dart
  const KeyboardSizing.units({
    double? unitSize,
    double minUnitSize = 24,
    double maxUnitSize = 64,
    double unitAspectRatio = 1,
    double spacing = 0.05,
    KeyboardUnitOverflow overflow = KeyboardUnitOverflow.scale,
  })
  ```

  - **`unitSize`**, in logical pixels, fixes the size of 1u. Null means
    "fit the width": `unit = availableWidth / layout.widthUnits`, clamped
    to `minUnitSize..maxUnitSize`.
  - **`unitAspectRatio`** is height divided by width for 1u: 1 for
    square, about 0.95 for an MX keycap drawn at 19.05 by 18 mm. Use 1
    unless the host asks otherwise.
  - **Size.** The keyboard's width is `widthUnits × unit` and its height
    is `heightUnits × unit × unitAspectRatio`. The keyboard is centred in
    the space it gets, so it is never stretched to fill that space.
  - **`spacing`** is the gap between keys as a fraction of 1u, so gaps grow
    and shrink with the keys. 0.05 of 19.05 mm is close to the gap on real
    keycaps. It replaces the theme's pixel spacing in this mode. Polygon
    outline spacing from free-form geometry phase G2 uses the same value.
  - **When the keyboard doesn't fit:**
    `enum KeyboardUnitOverflow { scale, scroll }`. With `scale`, the unit
    shrinks below `minUnitSize` to fit, and `minUnitSize` only limits fit
    to width. With `scroll`, the unit stays at `minUnitSize` or more and
    the keyboard scrolls horizontally inside its own scroll view, which
    sends no touches to keys while it scrolls.
  - **Labels** scale with the unit, through the existing scale factor.
- **`KeyboardLayout`** gains `double get widthUnits` and
  `double get heightUnits`. They come from the same intrinsic sizes that
  `bodyUnits` already uses, cached per layout:
  - **rows layouts:** the widest row and the row count
  - **canvases:** their own width and height
  - **flex containers:** flex factors read as units

  `Keymap` gains `widthUnits` and `heightUnits`, the largest over its
  layouts, so switching layers doesn't resize the keyboard.
- **`LayeredKeyboardInput`** keeps today's sizing unless `sizing` is
  `KeyboardSizing.units`.

### `KeymapView`

A widget that shows one layer of a `Keymap` without the host managing a
controller: the editor's and tester's main widget.

```dart
KeymapView({
  required Keymap keymap,
  String? layerName,
  KeyboardInteraction interaction = KeyboardInteraction.display,
  ValueChanged<KeySelection>? onKeySelected,
  KeyMarks? marks,
  KeyboardSizing sizing = const KeyboardSizing.units(),
  KeyboardTheme? theme,
  LayeredKeyboardController? controller,
})
```

- **Its controller.** `KeymapView` owns a controller unless the host
  passes one. It shows `layerName`, the keymap's default layer if null.
  It switches when `layerName` or `keymap` changes.
- **Interaction.** `interaction` is limited to `select` and `display`,
  which an assert checks. Typing needs `LayeredKeyboard`.
- **No extras.** There's no toolbar, footer, suggestion strip, panel or
  feedback.
- **Many layers at once.** Several `KeymapView`s of the same keymap, one
  per layer, show every layer side by side, as firmware editors do.

### `HardwareKeyMirror`

A widget that mirrors physical key events onto a keyboard. It is built
only on Flutter's `HardwareKeyboard`, with no plugin.

```dart
HardwareKeyMirror({
  required LayeredKeyboardController controller,
  String? Function(KeyEvent event, Keymap keymap)? keyIdFor,
  bool runActions = false,
  bool consumeEvents = false,
  void Function(String keyId, {required bool isDown})? onKey,
  required Widget child,
})
```

- **Listening.** It registers a handler with
  `HardwareKeyboard.instance.addHandler` while mounted, so it needs no
  focus.
- **Which key.** The default `keyIdFor` is
  `keymap.keyIdForPhysical(event.physicalKey)` on the current layer.
- **What a press does.** On a key down it calls
  `controller.showPressed(id, isPressed: true)`, or `pressKey(id)` when
  `runActions` is true. A key up does the matching release. Repeat events
  only call `onKey` with `isDown: true` again.
- **Clean-up.** On unmount, and when the app loses focus
  (`AppLifecycleState.inactive`), it releases everything it pressed, so no
  key stays lit.
- **Consuming events.** The handler returns `consumeEvents`, so by default
  the app still receives the key events.

### Lookups and edit helpers

- **`Iterable<String> Keymap.keyIdsWhere(bool Function(KeyBinding binding) test, {String? layerName})`**
  searches the default layer when `layerName` is null.
- **`String? Keymap.keyIdForPhysical(PhysicalKeyboardKey key, {String? layerName})`:**
  1. first a binding whose action is `DeviceKeyAction(key)`, or a chord
     that contains it as its only non-modifier key
  2. then a binding whose character or label matches the key's logical
     key label
  3. then the built-in roles: Enter, Backspace, Space, Shift, Tab, Caps
     Lock and Escape mapped to their keys

  When several match, the first in reading order wins.
- **`KeyboardLayer withBinding(String slotId, KeyBinding? binding)`**,
  where null removes the binding, and
  **`KeyboardLayer withSensorBinding(String sensorId, SensorBinding? binding)`.**
- **`Keymap replaceLayer(KeyboardLayer layer)`**, which throws if no layer
  has that name, and **`Keymap addLayer(KeyboardLayer layer)`**, which
  throws on a duplicate name. Both validate.

### Worked examples

- **Tester:** `example/lib/tester/keyboard_tester_page.dart`.
  - A KLE-style US ANSI layout, written as rows with true widths.
  - Shown in a `KeymapView` with `display` and `KeyboardSizing.units()`.
  - A `HardwareKeyMirror` marks every key that went down as `success`, and
    the key held now shows pressed. There's a reset button and a count of
    keys tested.
  - On a phone with no physical keyboard, the page says so.
- **Editor:** `example/lib/editor/keymap_editor_page.dart`.
  - A `KeymapView` for each layer of a small 3×10 keymap, in `select`.
  - Tapping a key marks it `selected` and opens a picker: letters, layer
    keys, hold-tap, transparent, none.
  - Choosing an option calls `withBinding` and `replaceLayer`, and marks
    the key as changed with `warning`.
  - It exports the keymap as text.

  The page states that firmware keycodes and flashing belong to the host.

### Exit gate

- **True-unit sizing:**
  - unit tests for `widthUnits` and `heightUnits` on rows, grid, canvas and
    nested flex layouts
  - widget tests where 1u stays square and 1.25u, 1.5u and 2.25u keys are
    exact multiples, within 0.5 logical pixels
  - fit to width, the min and max clamps, `scale` and `scroll`
  - spacing that scales with the unit
- **`KeymapView`:** layer switching, and several views of one keymap.
- **`HardwareKeyMirror`:** tests with `simulateKeyDownEvent` and
  `simulateKeyUpEvent`, `runActions` both ways, release on unmount and on
  the app going inactive, and `consumeEvents`.
- **Lookups:** `keyIdForPhysical` priority and its ties.
- **Examples:** the tester and editor pages have widget tests.
- **New goldens:** `layered_keyboard_ansi_units.png`, a 60% ANSI layout at
  true units.
- Existing goldens don't change.
- All the checks under `api-1.0.md`'s "Rules for every phase" pass.

## Out of scope

- Firmware formats such as ZMK `.keymap`, QMK `keymap.c` or VIA and Vial
  JSON, and talking to a board over USB, HID or Bluetooth. These belong to
  the host or a companion package.
- Key chatter or ghosting analysis, and N-key rollover reports. A host
  builds them from `HardwareKeyMirror.onKey` timestamps.
- Undo and redo for edits. The keymap is immutable, so a host keeps a
  history of keymaps.
