## Unreleased

### Breaking

- `TrackpadRegion` is replaced by `TouchpadRegion`, and the region event
  channel is gone: `KeyboardRegionEvent` with its subclasses
  (`RegionTouchStartEvent`, `RegionTouchEndEvent`, the `Trackpad*Event`s and
  `JoystickMoveEvent`), and `LayeredKeyboardController.addRegionEventListener`,
  `removeRegionEventListener` and `emitRegionEvent`. Regions act through the
  emulated devices; listen to those instead.
- `JoystickRegion` and `DPadRegion` options. `JoystickRegion(deadZone:)` is
  now `JoystickRegion(response: StickResponse(deadZone: ...))`, with
  `output`, `origin` and `isSelfCentering` besides. `DPadRegion` takes
  `directions`, `diagonalAngle` and `output` for its hat or arrow behaviour.
- `KeyboardFeedback.perform` takes its key as a named argument:
  `perform(type, {KeyBinding? key})`. The key is null for an interaction with
  no key, such as the new `KeyboardFeedbackType.wheelDetent`. Implementations
  and callers must update.
- `PointingStickRegion` options moved into its `output`. The old `deadZone`,
  `slowInterval`, `fastInterval`, `slowDistance` and `fastDistance` fields are
  now `PointingStickOutput.arrows(...)`, which stays the default, and
  `PointingStickOutput.mouse(...)` is new. Its distances are unscaled logical
  pixels now, no longer multiplied by the keyboard's scale factor.

### Added

- Pointing stick mouse output. `PointingStickRegion(output:
  PointingStickOutput.mouse())` moves the emulated mouse with a TrackPoint-like
  `PointingStickCurve` (with `.standard`, `.precise` and `.fast` presets),
  optional negative inertia, press-to-select and middle-button scrolling. With
  `MiddleButtonScrolling.onDevice` the middle button is intercepted: stick
  motion becomes wheel and pan detents while it is held, and a release without
  motion sends a middle click. `.byHost` leaves the button to the host. The
  arrows output gains 4- and 8-way directions, `ArrowRepeat.hold` or `.pulsed`
  through the shared arrow output, and an unscaled dead zone and repeat
  distances.

- Touchpad regions. `TouchpadRegion` drives the emulated mouse or touchpad
  through `TouchpadMode.mouse`, `.scroll` or `.multiTouch`. Mouse mode moves
  the pointer, taps left, right and middle with one, two and three fingers,
  scrolls with two fingers with an axis lock, natural scrolling and optional
  coasting, supports edge scrolling, tap-and-drag with drag lock, a clickpad
  soft zone for right clicks, and three and four finger swipes with
  `SwipeShortcuts.windows`, `.macos` and `.gnome` presets. Scroll mode scrolls
  with any finger count, and multi-touch mode feeds the emulated touchpad's
  digitizer contacts. `EmulatedMouseConfig.countsPerPixel` now applies to
  mouse motion.
- Gamepad and wheel regions. `JoystickRegion` shapes its vector with
  `StickResponse` and drives a gamepad stick, auxiliary axes, the hat or the
  arrows through `StickOutput`, with a floating origin and a non-centering
  mode. `DPadRegion` resolves 4 or 8 sectors and drives the hat or arrows
  through `DPadOutput`. The new `TriggerRegion` turns travel or pressure into
  a trigger or axis value with an optional digital button and hysteresis, and
  `WheelRegion` turns travel into wheel detents that scroll, pan or tap an
  action. Regions are validated against the controller's devices, expose
  their value to screen readers, and draw fills, ridges and diagonal
  highlights.
- Device keys. `LayeredKeyboardController` drives `EmulatedDevices` directly:
  pass `devices` and optionally `output` (`KeyboardOutput.textInput`,
  `.emulatedDevices` or `.both`). New `KeyboardAction`s press real inputs:
  `key`, `keyChord`, `mouseButton`, `gamepadButton`, `gamepadDPad` and
  `touchpadClick`. A fixed table maps enter, backspace, tab, space, the
  arrows, home, end, page up and down, Caps Lock, Shift and modifiers to
  device keys, and select all, undo and redo to Ctrl chords (assuming a
  Windows or Linux host). Device keys press on pointer down and release on
  pointer up, with no drag-off cancel, repeat, long press or press preview;
  each press records what it sent so the release is exact across layer,
  Shift and output changes. Hold-tap, macros, chords and semantics taps hold
  for `minimumTapDuration`. Host Caps Lock LEDs drive the indicators through
  `isCapsLockShown`, and the keyboard releases everything held when the app
  goes inactive, hidden or paused.
- Emulated devices (core). `EmulatedDevices` models a keyboard, mouse, gamepad
  and multi-touch touchpad as real hardware, fed by attached
  `EmulatedInputSource`s with per-source press reference counting and analog
  axis ownership, so detaching one source leaves the others untouched.
  Snapshots are `ValueListenable`s and edges arrive synchronously and in order
  through `addEventListener`. `releaseAll` never leaves anything held.
  `ConsumerKeys` and `SystemKeys` carry the real HID usages, and
  `emulatedKeyLabel` labels them without `debugName`. A monotonic
  `EmulationClock` and an injectable `EmulationScheduler` keep time
  deterministic, with `FakeEmulationScheduler` for tests.
- Suggestion strip with a provider interface. `SuggestionProvider` supplies
  candidates for the word being typed, as a `SuggestionQuery` with the word,
  the text before the cursor and the locale, and learns the words the user
  picks. `LayeredKeyboard.suggestionProvider` and `LayeredKeyboard.suggestionTarget`,
  or `LayeredKeyboardInput.suggestionProvider` for the app-wide keyboard, show a
  `SuggestionStrip` in the toolbar slot while suggestions exist; picking one
  replaces the word through the `TextTarget` and adds a space. Superseded
  queries are cancelled and stale results dropped, and provider errors never
  break typing. Nothing is queried, shown or learned for obscured fields, when
  the field forbids learning, or for email, URL, number, phone, date and
  password input. `KeyboardSuggestionTheme` styles the strip.
- Panels, the host for emoji, GIF, symbol and other non-layer widgets.
  `LayeredKeyboard.panels` declares them by id and the controller keeps the
  open stack: `openPanel`, `closePanel` pops one and `closeAllPanels` clears it,
  with `panelStack` and `topPanelId` to read it. Keys and toolbar items use
  `KeyboardAction.openPanel(id)` and `KeyboardAction.closePanel()`. A panel
  takes the key area below the toolbar and the keyboard keeps its height; it
  may keep the toolbar (`KeyboardPanel.keepsToolbar`) or share the area with a
  key layer (`KeyboardPanel.keyLayerName`). `KeyboardPanelContext` redirects
  key events to a panel's own `TextTarget`, such as a search box, while the
  focused field keeps focus, and back closes the top panel before the keyboard.
  Assigning another keymap closes every panel.
- Touch regions. `RegionSlot` places a non-key touch area in a layout, with an
  optional shape, and `KeyboardLayer.regions` binds behaviour to it by id.
  `TrackpadRegion` reports movement, taps, two-finger taps and two-finger
  scrolling through `LayeredKeyboardController.addRegionEventListener`, as a
  sealed `KeyboardRegionEvent` hierarchy. A pointer that lands on a region never
  types a key; a region takes no focus and a region slot without a binding is
  inert. Region ids are unique, must not equal a key id, and a region cannot sit
  inside a scroll strip. Region surfaces are styled by the new
  `KeyboardRegionTheme`.
- More region kinds. `JoystickRegion` reports a vector from its centre,
  normalised to the inscribed circle, clamped to length 1 and zeroed inside a
  dead zone, as `JoystickMoveEvent`; it springs back to zero on release.
  `PointingStickRegion` dims the keys and shows a round arrow pad while held,
  typing repeating arrows that get faster the further the finger moves.
  `DPadRegion` has four arrow sectors and an optional centre action, repeating
  with the keyboard's key repeat timing and switching direction at once. All
  region kinds keep one start and one end per touch sequence, survive widget
  removal mid-touch, and take no focus; screen readers operate the directional
  ones with custom actions.
- Radial menu region. `RadialMenuRegion` opens an arc of `RadialMenuItem`s on a
  flick, drag or hold, and lifting on the highlighted item runs its action
  through the controller like a key tap, so character, layer, panel and custom
  actions need no host code. The arc spans a configurable angle, flips and
  clamps to stay on screen, and highlights by angle once the finger is past a
  dead zone. The keys dim while it is open and the dim is released when the
  region is removed or the keyboard is disposed. It respects reduced motion and
  text scaling, and every item is a screen-reader custom action; the region
  takes no focus.
- Regions: transparency and layer-change behaviour. `KeyboardRegion.transparent()`
  falls through to the same region id of the next lower active layer, so a
  momentary layer that only changes keys keeps a touch area underneath. Every
  region kind takes `layerChange`: `RegionLayerChange.keepUntilLift` (the
  default) keeps a held touch's engine and binding until the last finger lifts,
  even across a layer change or a layout without the slot, while
  `RegionLayerChange.handOver` ends the old engine cleanly and gives the held
  fingers to the new binding, or ends the touch when the new layer binds none.
  Region behaviour lives in long-lived engines owned by the controller and
  created as soon as a layer binds the region, so it survives touch sequences
  and widget rebuilds; a surface paints its region's engine state and shows it
  again when re-mounted.
- Region touches forward every finger. Individual lifts and cancels of a
  multi-finger region touch are no longer dropped while another finger stays
  down, so the engine always knows which contacts remain. Each forwarded event
  carries the position local to the region, the region bounds, its timestamp,
  pressure with its minimum and maximum, and the contact radius.

## 0.3.0-dev.1

### Added

- `CanvasNode`: free placement on a canvas of units. `PlacedChild` puts any
  node at x, y, width and height, for gamepad-style layouts and anything else
  that does not sit on a grid. The canvas fills its slot, keeping its aspect
  ratio and centring by default (`CanvasFit.contain`) or stretching
  (`CanvasFit.stretch`). Children may overlap and stack in list order while
  focus and semantics follow reading order. `KeyGeometry.paintOrder` and
  `ScrollStripGeometry.paintOrder` record the stacking.
- Split keys in rows. `RowSplit.vertical` stacks keys in one cell and
  `RowSplit.horizontal` places them side by side, with `units` setting the cell
  width. Each part gets its own slot id, `auto:<row>:<column>:<part>`, so
  transparent keys fall through by part and the ids of the other keys do not
  move.
- Vertical alternates popups. `AlternatePopupOrientation.vertical` stacks the
  long-press choices in one column that opens above the key, or below it at the
  top edge. Set it with `LayeredKeyboard.alternatePopupOrientation` or per key
  with `KeyBinding.alternatePopupOrientation`.
- Slide down for the first alternate. On a key with alternates, sliding down
  previews the first alternate on the key and in the press preview; lifting
  types it and sliding back up cancels. It is on by default, so keys with
  alternates in existing keymaps gain it; `LayeredKeyboard.enableAlternateSlide`
  turns it off.
- Shaped keys. `KeySlot` takes an optional `shape` (`KeyShape.ellipse`,
  `stadium`, `roundedRectangle` or `custom`), which is painted, hit tested and
  anchors the popups. A plain rectangle keeps its whole cell tappable; for other
  shapes `LayeredKeyboard.shapeHitPolicy` decides whether a touch outside the
  outline goes to the nearest key (the default) or does nothing. Shapes are set
  through the layout tree. `KeyGeometry.shape` is now a `KeyShape?` instead of
  an unused `Path?`.
- `ScrollNode`: a strip of keys in a layout tree that scrolls inside its own
  slot, on either axis, anywhere in the tree. `visibleUnits` sets the scale of
  the axis, so a horizontal strip of ten units matches a plain ten-key row and a
  vertical one scales to the height it gets. Its keys keep normal key ids, its
  position is kept by strip id across rebuilds and layer switches, and
  `snapToPages` settles a drag on whole pages. A drag along the strip scrolls it
  and releases only that finger's press; taps, long presses, key repeat, other
  fingers and focus navigation keep working. `KeyboardLayer.rows` has no strip
  item; write the layout tree for one.

## 0.2.0-dev.1

This release moves keys onto a layout tree and adds a text pipeline between the
keyboard and the field. Upgrading from 0.1.0-dev.1? Start with the breaking
changes.

### Breaking changes

**`LayeredKeyboardKey.theme` is scaled by the keyboard.** A per-key theme now has its spacing and elevation scaled by the scope's scale factor, exactly like `KeyBinding.themeOverride`, instead of being used as given. A host that pre-scaled it would scale it twice: pass the theme as written at scale 1. The scope's own theme is left as is, since it already carries the scale. `KeyBinding.themeOverride` still wins when both are set.

**`KeyDefinition` is now `KeyBinding`, and key size moved to the layout.**
`KeyBinding` has no `flex`, no `spacer` constructor, and there is no
`SpacerAction` or `KeyRole.spacer`. A plain `KeyBinding` is one unit wide;
`RowSpan(binding, units)` sets another width and `RowGap(flex: units)` leaves
space.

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

The named function keys no longer carry a default width: give `shift`,
`backspace` and `enter` 1.5 units and `space` 5 where the old rows assumed it.

**`KeyboardLayer` holds `bindings` on a `layoutId`, and `KeyboardKeymap` holds
the layouts.** `KeyboardLayer.rows` builds both from rows. A keymap written by
hand passes its layouts:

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

Rows are built at run time, so `KeyboardLayer.rows` cannot be `const`, and
built-in keymaps such as `UsEnKeymap.defaultKeymap` are `final`, not `const`.
Remove `const` from expressions that use them. The layout a rows layer builds
stays internal: `KeyboardLayer` takes only `layoutId` and `bindings`, and
`KeyboardKeymap` collects the built layout.

**Transparent keys fall through by id.** A transparent key finds the key at
the same slot id in the layer below, or the key named by its `KeyBinding.id`
when it has one. Rows name their slots by position (`auto:<row>:<column>`), so
a rows-built keymap behaves as before. In a hand-written layout the slots are
the layout's key ids, so the same slot id is found wherever the layers put it,
and shared ids carry across layers with different layouts. A transparent key
that finds nothing becomes a no-op.

**`LayeredKeyboard.rowCount` is now `bodyUnits`, a `double`.** `KeyboardKeymap`
has `bodyUnits` too: the height of its tallest layout. `LayeredKeyboardInput`
sizes its keyboard to it, so switching layers never resizes. `LayeredKeyboard`
still pins the height only when you pass it.

**`KeyboardKeymap.mapKeys` and `KeyboardLayer.mapKeys` are now `mapBindings`.**
`KeyboardKeymap.mapBindings` gets the layer name, slot id and binding;
`KeyboardLayer.mapBindings` gets the slot id and binding.
`KeyboardLayer.withRow` is gone.

**Number and phone layouts changed.** Number and phone fields get the new
built-in layouts instead of the old numeric keymap. Use `resolveKeymap` or
`LayeredKeyboardInputOptions` to keep the old one.

**`TextInputType.none` fields show no keyboard.** To drive `LayeredKeyboard`
directly, use a field with that type as before; to show the app keyboard on such
a field, supply a keymap in `LayeredKeyboardInputOptions`.

### Features

- `TextTarget`, the text side of an editor, with `TextTargetHints` for its
  input type, obscurity, learning and autocorrect flags. `TextEditingControllerTarget`
  edits a plain `TextEditingController`; `TextInputClientTarget` edits the
  focused field of `LayeredKeyboardInput` through its `TextInputClient`, so the
  field's formatters and callbacks run. The input's handle exposes the focused
  target with `textTarget`, a `ValueListenable<TextTarget?>` that follows
  focus; `LayeredKeyboardInput.maybeOf(context)?.textTarget` reads it, and
  `maybeOf` is null when there is no input above the context. The package owns
  the focused-field target, so hosts get it from there instead of constructing
  it. Learning is reported as allowed only when the field is not obscured and
  the platform may personalize the IME.
- Text edits adjust the composing range instead of always clearing it: they
  shift it, or clear it only when the edit overlaps it. Ranges are UTF-16
  offsets, and text-counting operations such as `deleteSurrounding` count
  grapheme clusters.
- `InputComposer`, the pipeline between a keyboard and a `TextTarget`. It
  expands macros, keeps composing words together, turns a double space into a
  period and hints when Shift should be on. `TextInputHandler` and
  `LayeredKeyboardInput` run the same pipeline, and text edits from one key
  reach the field as one batched update, so formatters and callbacks run once.
  `dispose()` stops its listener on the target; switching target does that on
  its own.
- `WordComposer`, a pluggable word stage for `InputComposer` and
  `TextInputHandler` (`wordComposer:`). The pipeline only calls it for fields
  that allow word work and resets it when a word ends, so a host can add a
  dictionary, an input method or an autocorrect policy.
- The double-space period is suppressed in obscured fields, fields with
  autocorrect off and non-prose input types such as email or number.
- Built-in layouts chosen from the field type: US English letters, email, URL,
  password, phone, numeric, date/time and a compact digit pad.
  `DefaultKeymapResolver` exposes one replaceable slot per layout.
- `KeyId` names a logical key across layers. Rows may repeat an id, such as
  Shift on each side; the first real key in reading order wins.
- The layout tree is public: `LayoutNode`, `RowNode`, `ColumnNode`, `GridNode`,
  `GridCell`, `LayoutChild`, `KeySlot`, `Gap`, `KeyboardLayout` and
  `KeyGeometry` are exported. The key area is laid out from it with
  `CustomMultiChildLayout`, placing each key by its resolved geometry.
- Touch ownership moved to the keyboard: a pointer stays bound to the key it
  pressed, across layer, keymap and layout changes, and gets exactly one
  release. A relayout under a held finger no longer cancels the press, and a
  key that disappears while held is released when the finger lifts, so a held
  modifier stays held until then. A drag that takes over the pointer as a
  scroll releases its press at once instead, so the key and a held layer do not
  wait for the lift.
- `LayeredKeyboardController.pressedKeys` is a read-only
  `ValueListenable<Set<KeyBinding>>` of the keys that are down. It follows
  touches, focus activation, semantics and direct calls, and standalone
  `LayeredKeyboardKey`s under `LayeredKeyboardHost` share it with the keyboard.
- Pinned rows: `KeyboardLayer.rows(..., pinnedRowCount: n)`, or
  `pinnedRoot` on a `KeyboardLayout`, keeps rows fixed below a key grid that
  scrolls when the keyboard is too short. Pinned rows share the controller,
  theme scaling, feedback, focus navigation, press previews and alternates
  popups with the grid; a drag that scrolls types nothing, while taps, long
  presses, key repeat and the spacebar trackpad still work. A held key in the
  grid keeps working when the layer gains or loses pinned rows, or the grid
  starts or stops scrolling. A key that moves between the grid and the pinned
  rows stops repeating and does not tap, and is released when the finger lifts.
- Enter keys follow all `TextInputAction` values, and a custom `actionLabel` is
  shown as text.

### Fixes

- A select key (Enter, Space or Select) pressed with focus navigation taps and
  releases the key it was pressed on. Moving focus or unfocusing before the key
  is lifted no longer types the newly focused key or leaves the old one pressed;
  a key whose widget is removed or replaced is released without a tap.
- Scrolling inside the keyboard no longer reaches a host scroll view, so it
  cannot dismiss the text field or trigger other host scroll behaviour.
- Showing a password no longer changes the keymap, layer or keyboard height.
- Switching back from the device keyboard waits for its viewport inset to
  clear, so the app keyboard is laid out against the restored viewport instead
  of the shrunken one.
- On web, the browser's visual viewport is reset when the app keyboard takes
  over, so a mobile browser's focus scroll cannot leave the keyboard near the
  top of the screen.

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
