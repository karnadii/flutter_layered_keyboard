# Roadmap

What may come next. Apart from the "Done" list, **nothing here is
implemented**, and none of it is a promise: order, names and signatures can
change. Before 1.0, minor releases may make breaking changes.

## Done

In 0.1.0-dev.1:

- Layers, hold-tap, macros and conditional layers.
- Press previews, alternates, key repeat, word delete and spacebar cursor
  control.
- `LayeredKeyboardInput`, which replaces the device keyboard for the app's text
  fields through Flutter's `TextInputControl`.
- The `KeyboardFeedback` interface for haptics and sounds.

In 0.2.0:

- The layout tree as the public keymap model, rendered with
  `CustomMultiChildLayout`: rows, columns and grids with spanning cells,
  `RowSpan`/`RowGap` widths and a keymap-wide `bodyUnits`.
- Key ids, with transparent keys falling through by id.
- Touch ownership at the keyboard level: one release per pointer, across
  layer, keymap and layout changes.
- A read-only pressed-key set on the controller, shared by the keyboard and
  hosted standalone keys.
- Pinned action rows below a vertically scrolling key grid.
- `TextTarget` and its adapters, `InputComposer` and `WordComposer`.
- Built-in layouts chosen from the field type, with a replaceable resolver slot
  for each one.
- Key rectangle tests for every built-in keymap at three widths, recorded in
  `test/goldens/key_rectangles.json`.

In 0.3.0-dev.1:

- Shaped keys: `KeySlot.shape` with rectangle, rounded, ellipse, stadium and
  custom outlines, painted and hit tested by outline, with a policy for touches
  between keys.
- `ScrollNode`: strips of keys that scroll on either axis anywhere in the tree,
  optionally snapping by pages.
- Split keys in the rows shorthand: `RowSplit.vertical` and
  `RowSplit.horizontal`.
- `CanvasNode`: children placed freely by x, y, width and height in units,
  with overlap and reading-order focus.
- Vertical alternates popups and sliding down on a key to type its first
  alternate.

In 0.4.0-dev.1:

- One style for the toolbar, panel headers and suggestion strip, a footer to
  close and change the keyboard, and motion for presses and slides.
- Emulated keyboard, mouse, gamepad and touchpad devices, with `KeyboardOutput`
  routing and the device key actions.
- Sensors as hardware with a binding per layer, as ZMK does with encoders:
  joystick, D-pad, trigger, wheel, touchpad, pointing stick, radial menu,
  rotary encoder, knob and slider. They can press keys and report events.
- Touchpad gestures: swipes, pinch, turn and taps of up to four fingers, with
  Windows, macOS and GNOME presets.
- Regions in a layout, in a row like a key, or floating between keys.
- Typing characters and macros on the emulated keyboard's host through a
  `TargetKeyboardLayout`, with US QWERTY built in.
- A suggestion strip with a host-provided `SuggestionProvider`.
- Panels, with an emoji panel and its search built in.
- Built-in keymaps, themes and popups that follow Gboard.

In 0.5.0-dev.1:

- Feedback as events that name the sensor and count detents, the system click,
  and settings for a page of the app.
- `flutter_layered_keyboard_haptics`, a package with a vibration switch and a
  strength of the keyboard's own.
- Multi-tap typing on a phone keypad.
- A store of the app's own for recent emoji and clipboard entries.
- Private mode.
- Cut, copy and paste as actions, with a clipboard panel.
- Suggestions as a nested bar with a back button that dismisses the
  current word, every candidate scrolling sideways, and toolbar buttons
  spread evenly when there are no tabs.
- Typing into an unfocused field focuses it when the host passes its
  `FocusNode`, so the cursor shows where the text lands.
- The modifier indicator bar is removed: active layers and latched
  modifiers are shown by the keys that set them.

## Next

0.5.0-dev.1 is published; it may still stabilize as 0.5.0, the first
stable version. New features target 0.6.0 and land on the `dev` branch
first.

**0.6.0**, for reaching more people:

1. **Older Flutter versions.** Done in 0.6.0-dev.1: the floor is Flutter
   3.44.0 (Dart 3.12.0), down from the declared 3.47.0, and CI tests it on
   3.44.0. (The 3.47 declaration was not true — two APIs used only exist
   from Flutter 3.50; those uses are replaced.)
2. **Languages.** Done in 0.6.0-dev.1: a `KeyboardLanguage` with a name, a
   direction, letters and accents, a registry apps can add to, built-in
   letters keymaps for Indonesian, Spanish, French (AZERTY), German
   (QWERTZ), Portuguese and Arabic, a language picker on a long press
   of the spacebar, automatic selection from the system locale with a
   fallback beside manual choice, and per-language keymaps for the
   other input types. See `doc/design/languages.md`.
3. **Text of the keyboard itself in other languages.** Done in 0.6.0-dev.1:
   "Search emoji", "Clipboard" and the spoken labels come from the selected
   language's `KeyboardStrings` (English by default, full sets for the
   built-in languages). Emoji category names are catalog data and stay as
   authored.
4. **Number row** above the letters, as an option. Done in 0.6.0-dev.1:
   `UsEnKeymap.withNumberRow()` (usable through the resolver's `text:`
   slot), demonstrated by a switch on the example's Typing page.
5. **Theme picker.** Done in 0.6.0-dev.1: the built-in themes as a choice
   in the menu, instead of only a theme in code. The appearance panel
   groups Themes, Icons, Emoji and Fonts in one place (opened from the
   menu's Appearance item), each previewed in its own look; the Material
   theme (formerly the Gboard presets) can also be built from the host
   app's `ColorScheme` roles or from a seed color, and hosts can offer
   those in the picker too.
6. **A README that starts with the task.** Which widget for which job, then short
   recipes: every field of the app, one field, a PIN, a kiosk, a TV, a PC remote.

**0.7.0**, for other shapes of keyboard. All are one setting, `KeyboardPlacement`:

| Placement | Phone | Tablet and desktop |
| --------- | ----- | ------------------ |
| Docked | Full width, as now | Full width |
| One-handed, left or right | Narrow at one side, with buttons to change sides and to return | Same |
| Floating | A small panel that can be dragged and resized, and docks at the bottom | Same |
| Split | No | Half of the keys at each side, for the thumbs |

The user changes it from the toolbar, and the app can save the choice.

Also in 0.7.0, after polygon keys: **key groups**, specified in
`doc/design/key-groups.md`. Several ordinary keys that look and feel
like one control, such as an ABXY cluster, a D-pad, an inverted-T of
arrows or a media cluster.

- **Members stay keys,** with their own shapes and bindings on every
  layer, so behaviours, marks and editor selection all work.
- **Three outlines:** a plate of the group's own shape, an outline taken
  from the members (hull or union), or one shape cut into member slices.
- **Touch rules:** `roll` slides from member to member without lifting,
  and `chord` presses two neighbours at once, giving a 4-key D-pad its
  diagonals.
- **One look with `DPadSensor`,** and a rule for which to use: a group
  when the directions are keys, the sensor for one gamepad hat value.

Also in 0.7.0, first: **keyboard testers and keymap editors**, specified in
`doc/design/tester-and-editor.md`.

- **Interaction modes:** `typing`, `select` (a tap selects a key and runs
  nothing) and `display`.
- **Pressing keys from code** by id, and key marks for selected, tested or
  changed keys.
- **True-unit sizing:** square 1u keys, with 1.25u, 1.5u and 2.25u keys at
  their true widths.
- **`KeymapView`, `HardwareKeyMirror`** and helpers for editing bindings.

Then **free-form geometry**, specified in
`doc/design/free-form-geometry.md`. It starts after the 1.0 API cleanup
(`doc/design/api-1.0.md`).

- **Rotated keys:** keys and sensors on a canvas turn about a pivot.
  Labels and gestures turn with the key; popups stay upright.
- **Polygon keys:** triangles, hexagons and rhombi whose spacing follows
  the outline, so they tessellate with an even gap.
- **`flutter_layered_keyboard_kle`:** imports keyboard-layout-editor.com
  JSON, including rotated clusters and ISO Enter.
- **`flutter_layered_keyboard_ergo`:** Ergogen-style placement (stagger,
  spread, splay, mirrored split halves, anchors) from Dart or Ergogen YAML,
  plus keys placed along a curve.

**Combos**, several keys pressed together for one action as in ZMK, come
later as a keymap feature, after the key behaviours of 0.6.0-dev.1. A combo
resolves before key behaviours.

**Also planned:** voice input, with the level of the microphone, partial text as it
is heard, pause, retry and clear errors.

**Companion packages** have versions of their own. The haptics one gets gamepad
rumble and richer patterns, and one for custom key sounds follows.

## Wanted

- A pure Dart HID package and transports (Bluetooth, USB gadget, network
  bridge) that send device output to a real computer as HID reports.
- Autocorrect with undo, and a built-in source of suggestions.
- Background images.
- Host keyboard layouts other than US QWERTY, with AltGr and dead keys.
- Later: GIF and sticker panels.

## Where the design stands

- **No key matrix.** A matrix describes wiring. ZMK describes geometry
  separately, as a physical layout with `w h x y r rx ry` per key, and keymap
  bindings follow the same key order. The plan copies that split: **geometry**,
  and **bindings by key id**.
- **A tree is the model, not flat rectangles.** Phone keyboards are flex-sized
  and change geometry between layers (letters, symbols, number pad). A tree of
  rows, columns and grids is resolved into flat rectangles for each size.
- **Keeping touches correct is the hard part.** A pointer is bound to one key
  for its whole press. Hit testing in gaps and regions build on that, and
  sliding to another key will.

## Priority and size

S is days, M about a week or two, L several weeks, XL open-ended. These are
relative estimates.

| Phase           | Item                                               | Size   | Main risk                              | Needs                      |
| --------------- | -------------------------------------------------- | ------ | -------------------------------------- | -------------------------- |
| **0.6**         | Lower the Flutter version it needs                 | S      | New syntax and widgets in use          |                            |
|                 | Languages, registry and picker                     | L      | Each needs someone who types in it     |                            |
|                 | Translated text and spoken labels                  | S      | Many small strings                     | languages                  |
|                 | Number row option                                  | S      | Height on small phones                 |                            |
|                 | Theme picker in the menu                           | S      | Saved choice per app                   |                            |
|                 | README by task                                     | S      |                                        |                            |
| **0.7**         | One-handed, floating (with resize) and split       | L      | Popups and sensors at the new edges    | layout resolver            |
|                 | D-pad typing through LayeredKeyboardInput          | M      | The field has to keep its focus        |                            |
|                 | Key groups with a shared custom outline (ABXY, hat) | M      | Group hit area vs child keys; paint order | polygon keys (G2)      |
|                 | Shuffled digits for PIN pads                       | S      | Screen readers and muscle memory       |                            |
|                 | Emoji and key text styles (Font in the menu)       | S      | Font size on the web                   |                            |
|                 | Voice input interface and UI                       | M      | Permissions, platform gaps             | text target, composing     |
|                 | Voice input companion package                      | M      | Permissions, platform gaps             | voice interface            |
| **Companions**  | Key sounds companion package                       | M      | Latency, sample licences               | feedback event object      |
|                 | Haptics companion package with gamepad rumble      | M      | Motors and platforms differ            | feedback event object      |
| **0.7+**        | Background image                                   | S      | Contrast, blur cost                    |                            |
|                 | Autocorrect policy with undo                       | M      | Bad corrections are worse than none    | composer, strip            |
| **Later**       | HID package (pure Dart, sibling package)           | L      | Descriptors on real OS HID stacks      | device emulation           |
|                 | Android Bluetooth HID transport                    | M–L    | OEM stacks, macOS pairing              | HID package                |
|                 | Linux USB gadget transport                         | M      | `f_hid` Get_Report limits              | HID package                |
|                 | Network bridge and reference receiver              | L      | Security, virtual gamepads per OS      | HID package                |
|                 | BLE-to-USB-HID dongle firmware (for iOS)           | M      | Hardware support burden                | HID package                |
|                 | Precision Touchpad descriptors, rumble (PID)       | M each | OS acceptance                          | HID package, a transport   |
|                 | Predictive keypad                                  | L      | Word lists for each language           | multi-tap, correction engine |
|                 | A correction engine and dictionaries               | XL     | Quality, size, licences, each language | autocorrect                |
|                 | GIF and sticker panels (host supplies the service) | M      | Third-party terms                      | panels                     |
| **Deferred**    | Glide typing                                       | XL     | Needs a decoder                        | engine                     |
|                 | ISO Enter as a built-in layout                     | S      | Only copies physical keyboards         | shaped keys                |
| **Not planned** | Firmware key matrix                                |        | Solves nothing here                    |                            |

## Layout model

The tree, its resolver, spans and key ids are in 0.2.0; shaped keys, scroll
strips, split keys and free placement are in 0.3.0-dev.1. Nodes nest freely,
like Flutter's `Row` and `Column`; `KeyboardLayer.rows` is shorthand. Still to
come:

- **Scroll strip pages.** A listenable for the current page of a paged strip,
  so a page indicator such as dots on the spacebar can follow it.
- **Rotation** of freely placed children.
- **Key groups** (0.7.0, `doc/design/key-groups.md`): ordinary keys
  under one outline, as a plate, a hull of the members or one shape cut
  into slices, with roll and chord touch rules.
- User remapping is an overlay, `{layer: {keyId: binding}}`. A saved overlay
  needs a schema version from the first release, and must not contain widgets,
  so serialisable fields are kept apart from builders, icons and style
  overrides.
- One-handed, floating and split modes are transforms of the resolved geometry,
  not extra models.

### Device emulation

Keys and sensors drive emulated devices: a keyboard, a mouse, a gamepad and a
multi-touch touchpad, modelled as real hardware with snapshots and synchronous
events. `EmulatedDevices` is in the core, `KeyboardOutput` routes structural
actions to text, devices or both, and each layer binds the keymap's sensors to
what they drive. The README's "Emulated devices and sensors" section has the
API.

What comes next is the wire: a pure Dart HID package and the transports that
carry its reports to another computer over Bluetooth, USB or the network, plus
Precision Touchpad descriptors and rumble. Several devices of one kind come with
that work too, as a breaking change. Until a transport exists, device output
stays inside the app.

The agreed design, its phases and the HID and transport notes are in
[doc/design/device_emulation.md](doc/design/device_emulation.md).

### Alternates

The vertical popup and sliding down for the first alternate are in
0.3.0-dev.1. Still to come: a key can show up to three alternates as corner
hints.

## Text input

`TextTarget`, `InputComposer` and `WordComposer` are in 0.2.0. Still to come:

- Dead keys, transliteration and CJK input, as a word stage.
- A real autocorrect policy with undo.

## Suggestions and autocorrect

The strip and the `SuggestionProvider` interface for a host's own suggestions
are in 0.4.0-dev.1. Still to come:

- Touch positions in the query, from the keyboard's pointer owner.
- Autocorrect as a separate policy: threshold, separators, backspace reverts.
- **No correction in obscured fields**, nor for URL, email or number input.
  Suggestions and learning are off there already.
- A built-in engine: SymSpell-style candidates ranked by edit distance, key
  proximity (from the resolved geometry) and word frequency, as a pure Dart
  companion package, starting with English and Indonesian.

## Panels: GIF, stickers and more

Panels are in 0.4.0-dev.1, with `EmojiPanel` as the one built in. They are
**not** layers: layer rules (momentary, transparent) mean nothing for them, and
searching shows the letter keys and the panel at the same time. Still to come:

- Skin tones for emoji.
- GIF and sticker panels. Media goes out through an
  `insertContent` callback the host handles.

## Haptics and sound

`KeyboardFeedback` hears every interaction and haptics are its default. In
short:

- Encoders, wheels and steps tick on every detent, with a limit for fast turns.
  Touchpads answer clicks, gestures and scroll steps. Pointer motion is silent.
- A gamepad's own rumble is kept apart from the feedback for the thumb.
- Android and iOS get everything, the web vibrates in Chromium on Android, and
  desktops only have sound.
- System effects stay in the core. Samples and patterns need plugins, so they go
  to companion packages.

## Voice

- Core: a `SpeechInput` interface streaming partial and final text, written as
  composing text. The microphone key and waveform live in the toolbar slot.
- Companion package on a platform recogniser. The host owns microphone
  permission and the usage strings.
- Offline recognition (Whisper) is an alternative implementation, not the
  default.

## Background

```dart
class KeyboardBackground {
  final ImageProvider? image;
  final BoxFit fit;
  final ImageRepeat repeat; // tiled patterns
  final Alignment alignment;
  final double opacity;
  final Color? scrim; // keeps labels readable
  final double keyFillOpacity;
}
```

Part of the theme. Paint one image (and any blur) behind the whole key area,
never one filter per key. Theme transitions cross-fade the images.

## Dependencies

The core keeps `flutter` and `collection` as its only runtime dependencies.
Anything needing a plugin or large data goes in a companion package behind a
core interface. Companion packages share one repository.

Candidates, as of December 2026. Platform behaviour and latency have not been
tested.

| Need              | Candidate                                                                  |
| ----------------- | -------------------------------------------------------------------------- |
| Low-latency sound | `flutter_soloud` (MIT)                                                     |
| Rich haptics      | `gaimon`, `vibration`; licences and feel still to be checked               |
| Voice             | `speech_to_text` (BSD-3)                                                   |
| Offline voice     | `whisper_cpp_flutter_plus` (MIT), `flutter_whisper_kit` (MIT), both young  |
| GIFs              | Host-supplied provider with its own key                                    |
| Spelling          | Own engine; Flutter's `DefaultSpellCheckService` as an optional adapter    |

- **Tenor is not an option**: Google shut its third-party API down on
  [30 June 2026](https://9to5google.com/2026/06/30/google-tenor-api-gif-updates/).
- GIPHY needs a key, and a production key is a
  [paid, case-by-case plan](https://support.giphy.com/hc/en-us/articles/10389869671322-Is-there-a-fee-for-using-GIPHY-s-API).
- **Check dictionary licences before bundling.** AOSP LatinIME dictionaries and
  SymSpell frequency lists look usable; many Hunspell dictionaries are GPL or
  LGPL. This still needs checking per file.

## Needed alongside

- **Accessibility:** announcements for suggestions.
- **Persistence:** an interface the host implements for remaps, recent emoji,
  learned words and the chosen sound pack.
- **Testing:** assertions on resolved rectangles, goldens per layout mode, and
  the dependency boundary test extended to companions.
