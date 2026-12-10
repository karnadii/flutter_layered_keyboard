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
  `HostKeyboardLayout`, with US QWERTY built in.
- A suggestion strip with a host-provided `SuggestionProvider`.
- Panels, with an emoji panel and its search built in.
- Built-in keymaps, themes and popups that follow Gboard.

## Next

The 0.4.0 dev releases from here on only fix bugs. Once one has held up in real
apps it becomes 0.4.0, the first stable version. New features and breaking
changes wait for 0.5.0.

**0.5.0**, in this order. The spec with its exit gates is in
[doc/design/0.5.0.md](doc/design/0.5.0.md):

1. **Feedback events and the system click.** It changes `KeyboardFeedback`, so it
   comes first, before more code depends on the old one. Plan:
   [doc/design/feedback.md](doc/design/feedback.md).
2. **A vibration switch of the keyboard's own.** Flutter's haptics stay silent
   while the phone's touch vibration is off, and other keyboards do not. A
   companion package drives the motor itself, with a strength, when the user
   turns it on. Following the phone stays the default.
3. **Letters on a phone keypad.** Multi-tap, as on an old Nokia: 2 pressed twice
   types `b`. It is a keymap and a step of the composer for text fields, and the
   dial pad for phone numbers stays. Plan:
   [doc/design/keypad_input.md](doc/design/keypad_input.md).
4. **A store for recents.** One interface the app implements, for recent emoji and
   clipboard entries. Undo and redo stay Flutter's own.
5. **Private mode.** One switch, and a field's own wish, that stops suggestions
   from learning and recent emoji, words and clipboard entries from being kept.
   The keyboard shows that it is on.
6. **Clipboard panel.** Recent and pinned entries, built on panels, with cut,
   copy and paste as actions of their own. It needs private mode, to know what
   it must not keep.

**0.6.0**:

- **Compact one-handed mode.** The keyboard narrows to one side, with a button
  to change sides and one to return.
- **Voice input.** A panel or toolbar state for listening, with the level of the
  microphone, partial text as it is heard, pause, retry and clear errors.

**Companion packages** have versions of their own. The haptics one starts with
0.5.0 and later gets gamepad rumble and richer patterns. Custom key sounds
follow.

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
| **0.5**         | Feedback event object and system click             | M      | Feel differs between phones            | a few real phones          |
|                 | Multi-tap keypad                                   | M      | Composing in every kind of field       | composer                   |
|                 | Data store for recents                             | S      | Loading while the user types           |                            |
|                 | Private mode                                       | S      | Every store has to obey it             | history                    |
|                 | Clipboard panel with cut, copy and paste           | M      | Clipboard prompts on iOS and Android   | panels, private mode       |
| **0.6**         | Compact one-handed mode                            | M      | Popups and sensors at the new edges    | layout resolver            |
|                 | Voice input interface and UI                       | M      | Permissions, platform gaps             | text target, composing     |
|                 | Voice input companion package                      | M      | Permissions, platform gaps             | text target, composing     |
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
- Multi-tap, as a stage that also works in passwords.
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
- GIF and sticker panels, and the clipboard panel above. Media goes out through an
  `insertContent` callback the host handles.

## Haptics and sound

`KeyboardFeedback` hears every interaction and haptics are its default. The
plan, with a table of what each control should do and what each platform can
answer, is in [doc/design/feedback.md](doc/design/feedback.md). In short:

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
