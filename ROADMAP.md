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

## Wanted

- Flexible layouts: keys of any shape, strips of keys that scroll on either
  axis, keys split into smaller keys, and keys placed freely.
- Touch regions: trackpad, joystick, pointing stick and D-pad, for remote
  controls, mouse input, arrow navigation and gamepad-style keyboards.
- Vertical alternates popups and sliding down on a key to type its default
  alternate.
- Suggestions and autocorrect, from the host app or built in.
- Voice to text.
- Key press sounds and background images.
- Later: emoji, GIFs and stickers.

## Where the design stands

- **No key matrix.** A matrix describes wiring. ZMK describes geometry
  separately, as a physical layout with `w h x y r rx ry` per key, and keymap
  bindings follow the same key order. The plan copies that split: **geometry**,
  and **bindings by key id**.
- **A tree is the model, not flat rectangles.** Phone keyboards are flex-sized
  and change geometry between layers (letters, symbols, number pad). A tree of
  rows, columns and grids is resolved into flat rectangles for each size.
- **Keeping touches correct is the hard part.** A pointer is bound to one key
  for its whole press. Sliding to another key, hit testing in gaps and regions
  will build on that.

## Priority and size

S is days, M about a week or two, L several weeks, XL open-ended. These are
relative estimates.

| Phase           | Item                                               | Size   | Main risk                              | Needs                      |
| --------------- | -------------------------------------------------- | ------ | -------------------------------------- | -------------------------- |
| **0.3**         | Shaped keys with outline hit testing               | S–M    | Gaps between round keys                | layout tree                |
|                 | Scroll node on either axis                         | M      | Tap vs scroll vs hold, nested scrolls  | layout tree, ownership     |
|                 | Split keys in rows shorthand                       | S      |                                        | layout tree                |
|                 | Free-position node                                 | M      | Overlap, focus order                   | layout tree                |
|                 | Vertical alternates popup and layout-key popup     | S      | Popup placement at screen edges        |                            |
|                 | Slide down for the default alternate               | S–M    | Conflicts with other key gestures      | ownership                  |
| **0.4**         | Touch regions and the region event channel         | L      | API shape, event rates                 | free-position node         |
|                 | Trackpad, joystick, pointing stick, D-pad regions  | M      | Feel on real devices                   | regions                    |
|                 | Radial action menu                                 | S–M    | Discoverability                        | regions                    |
|                 | Gamepad-style demo layouts in the example          | M      |                                        | regions, shaped keys       |
|                 | Suggestion strip with provider interface           | M      | Async races                            | composer                   |
|                 | Panel stack (host for emoji and others)            | M      | Focus and text hand-off                | layout tree                |
| **0.5+**        | Background image                                   | S      | Contrast, blur cost                    |                            |
|                 | Key sounds companion package                       | S–M    | Latency, sample licences               |                            |
|                 | Emoji panel and data package                       | L      | Data size, search, rendering           | panels                     |
|                 | Voice input companion package                      | M      | Permissions, platform gaps             | text target, composing     |
|                 | Autocorrect policy with undo                       | M      | Bad corrections are worse than none    | composer, strip            |
| **Later**       | A correction engine and dictionaries               | XL     | Quality, size, licences, each language | autocorrect                |
|                 | GIF and sticker panels (host supplies the service) | M      | Third-party terms                      | panels                     |
|                 | Kaomoji and clipboard panels                       | S each |                                        | panels                     |
| **Deferred**    | Glide typing                                       | XL     | Needs a decoder                        | engine                     |
|                 | ISO Enter as a built-in layout                     | S      | Only copies physical keyboards         | shaped keys                |
| **Not planned** | Firmware key matrix                                |        | Solves nothing here                    |                            |

## Layout model

The tree, its resolver, spans and key ids are in 0.2.0. Nodes nest freely, like
Flutter's `Row` and `Column`; `KeyboardLayer.rows` is shorthand. Still to come:

- **Shaped keys.** A key slot can carry an outline: rounded, circle or any
  path. Painting and hit testing follow the outline, so face buttons in a
  diamond and an L-shaped Enter are possible. A setting decides whether a touch
  between shaped keys goes to the nearest key or to nothing.
- **Scroll node.** A strip of key slots on either axis, showing a given number
  of units and scrolling the rest, like the operator column on Gboard's number
  pad. It can also snap by pages, so a row of symbols pages sideways, with a
  page indicator such as dots on the spacebar. Its keys have ids, so layers, transparent keys and remaps apply. A drag
  that scrolls types nothing for that finger only, as in the pinned grid. Inside
  a grid that scrolls on the same axis, the inner strip wins.
- **Split keys.** A key cell that holds smaller keys, such as the up and down
  arrows of a Mac keyboard sharing one key's height. The tree does this already
  with a column inside a row; the rows shorthand needs a way to write it.
- **Free-position node.** Children placed by x, y, width and height in key
  units, like ZMK's physical layouts, for layouts that do not sit on a grid.
  Rotation can come later.
- User remapping is an overlay, `{layer: {keyId: binding}}`. A saved overlay
  needs a schema version from the first release, and must not contain widgets,
  so serialisable fields are kept apart from builders, icons and style
  overrides.
- One-handed, floating and split modes are transforms of the resolved geometry,
  not extra models.

### Touch regions

A region slot is a non-key area placed by the layout, which may sit over keys
(a pointing stick between G, H and B). It reports through the controller:

- **Trackpad:** relative movement, taps and clicks, two-finger scrolling. For
  remote control and mouse input.
- **Joystick:** a vector from the centre, with a dead zone and spring back. A
  small one between keys is a pointing stick, like a ThinkPad's: holding it
  dims the keys and shows a round arrow pad around the finger, and nudging
  sends arrows.
- **Radial menu:** a flick from a region or key opens an arc of actions (for
  example reload, files, settings) chosen by sliding to one.
- **Arrow navigation and D-pad:** sends the existing arrow actions, repeating by
  distance, so text fields and focus traversal work without host code.
- **Custom:** a builder for anything else.

Trackpad and joystick output goes to the host as typed region events, since a
text field cannot use it. A gamepad-style demo (Xbox, PlayStation, handheld
and Steam-style layouts) shows shaped keys, free positions and regions
together.

### Alternates

- An option for a vertical alternates popup, beside the horizontal one. It
  opens above the key, or below it when there is no room.
- A key can show up to three alternates as corner hints.
- Sliding down on a key picks its default alternate without waiting for the
  long press: the key face shows the alternate, a small strip of choices
  appears below it, and lifting types it. Keys with their own swipe, such as
  Backspace and the spacebar, keep it.
- A layout key whose popup lists keymaps (math, emoji, a language) and whose
  label shows the current one.

## Text input

`TextTarget`, `InputComposer` and `WordComposer` are in 0.2.0. Still to come:

- Dead keys, transliteration and CJK input, as a word stage.
- A suggestion provider.
- A real autocorrect policy with undo.

## Suggestions and autocorrect

```dart
abstract interface class SuggestionProvider {
  Future<List<Suggestion>> suggest(SuggestionQuery query, Cancellation cancel);
  void learn(String committed);
}
```

- The query carries the composing word, text before the cursor and locale.
  Touch positions can be added from the keyboard's pointer owner.
- The strip shares the toolbar slot, as Gboard does.
- Autocorrect is a separate policy: threshold, separators, backspace reverts.
- **Never suggest, learn or correct in obscured fields**, and no correction for
  URL, email or number input.
- Hosts can plug in their own provider first. A built-in engine comes later:
  SymSpell-style candidates ranked by edit distance, key proximity (from the
  resolved geometry) and word frequency, as a pure Dart companion package,
  starting with English and Indonesian.

## Panels: emoji, GIF, stickers

Panels are **not** layers. Layer rules (momentary, transparent) mean nothing for
them, and searching shows the letter keys and the panel at the same time.

- The controller keeps a panel stack with `openPanel(id)` and `closePanel()`.
- A panel says whether it keeps the toolbar and which key layer sits under it.
- A panel gets the keyboard's body height; the toolbar and modifier bar stay
  outside it.
- While searching, the text target is redirected to the panel's search box, then
  restored.
- The Gboard layout to match: back, search and category tabs on top; a sectioned
  grid; a bottom bar with ABC, emoji, GIF, sticker, kaomoji and backspace.
- Emoji need recents, skin tones and search names. Media goes out through an
  `insertContent` callback the host handles.

## Sounds

The core has the interface already:

```dart
abstract interface class KeyboardFeedback {
  void perform(KeyboardFeedbackType type, KeyBinding key);
}
```

- The default is haptic only. A host adds `SystemSound` clicks by implementing
  the interface. How audible they are on each platform still needs checking.
- A companion package plays samples with low latency. Mechanical styles need
  several variants per key and a little random pitch, or they sound robotic.
- Ship only samples recorded for the project or released as CC0. Let users load
  community packs, but do not bundle them.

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
| Voice             | `speech_to_text` (BSD-3)                                                   |
| Offline voice     | `whisper_cpp_flutter_plus` (MIT), `flutter_whisper_kit` (MIT), both young  |
| Emoji data        | Generate from Unicode `emoji-test.txt` and CLDR, or `unicode_emojis` (MIT) |
| Emoji widget      | `emoji_picker_flutter` (MIT) exists; the core will not depend on it        |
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

- **Accessibility:** semantics for strip, panels and regions; emoji names for
  screen readers; announcements for suggestions; reduced motion.
- **Persistence:** an interface the host implements for remaps, recent emoji,
  learned words and the chosen sound pack.
- **Testing:** assertions on resolved rectangles, goldens per layout mode, and
  the dependency boundary test extended to companions.
