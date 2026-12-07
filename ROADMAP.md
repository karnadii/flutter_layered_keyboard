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

For the next release:

- `TextTarget` and its adapters for a `TextEditingController` and the focused
  field of `LayeredKeyboardInput`.
- `InputComposer`, the pipeline from key events to a `TextTarget`: macro
  expansion, composing words, the double-space period and the
  auto-capitalization hint, batched into one field update.
- Key ids, with transparent keys able to fall through by id instead of
  position.
- Key rectangle tests for every built-in keymap at three widths, recorded in
  `test/goldens/key_rectangles.json`.
- Built-in layouts chosen from the field type, with a replaceable resolver slot
  for each one. The number row is a layout variant, not an overlay; the layout
  tree work below is where it becomes a decoration any layer can opt into.
- Touch ownership at the keyboard level: a pointer stays bound to the key it
  pressed, across layer, keymap and layout changes, and produces exactly one
  release.
- The key area is rendered from the layout tree with `CustomMultiChildLayout`,
  reproducing every recorded key rectangle.
- The layout tree is the public model: a layer holds bindings by slot id, a
  keymap holds its layouts and their default, and `bodyUnits` sizes the keyboard
  to the tallest one. `KeyboardLayer.rows` still writes plain rows with
  `RowSpan` and `RowGap` widths.

## Wanted

- Suggestions and autocorrect, from the host app or built in.
- Voice to text.
- Key press sounds, plain and mechanical-keyboard styles.
- Background images: stretched, fitted or tiled.
- Irregular layouts: nested rows and columns, scrolling keys (like the symbol
  column of Gboard's number pad), D-pad, joystick, mouse, ISO.
- Later: emoji, GIFs and stickers.

## Where the design stands

- **The tree is the public model.** A layer holds `bindings` by slot id and a
  keymap holds its layouts; rows are one way to write a layout. Grid cells
  span, columns nest and transparent keys fall through by id. Scrolling,
  regions and custom shapes are still to come.
- **No key matrix.** A matrix describes wiring. ZMK describes geometry
  separately, as a physical layout with `w h x y r rx ry` per key, and keymap
  bindings follow the same key order. The plan copies that split: **geometry**,
  and **bindings by key id**.
- **A tree is the model, not flat rectangles.** Phone keyboards are flex-sized
  and change geometry between layers (letters, symbols, number pad). A tree of
  rows, columns and grids is resolved into flat rectangles for each size.
- **The hard part is not drawing the layout.** It is keeping touches correct
  when the geometry changes under a finger.

## Priority and size

S is days, M about a week or two, L several weeks, XL open-ended. These are
relative estimates.

| Phase           | Item                                               | Size   | Main risk                              | Needs                      |
| --------------- | -------------------------------------------------- | ------ | -------------------------------------- | -------------------------- |
| **0.2**         | Layout tree, resolver, unit-based height           | L      | Popups, focus, keymap porting          | ownership, rectangle tests |
| **0.3**         | Background image                                   | S      | Contrast, blur cost                    |                            |
|                 | Key sounds companion package                       | S–M    | Latency, sample licences               |                            |
|                 | Scrolling key column                               | M      | Tap vs scroll vs hold                  | layout tree                |
|                 | ISO Enter and spanning keys                        | M      | Hit testing, popup anchor              | layout tree                |
|                 | Suggestion strip with provider interface           | M      | Async races                            | composer                   |
|                 | Panel stack (host for emoji and others)            | M      | Focus and text hand-off                | layout tree                |
| **0.4+**        | Emoji panel and data package                       | L      | Data size, search, rendering           | panels                     |
|                 | Voice input companion package                      | M      | Permissions, platform gaps             | text target, composing     |
|                 | Autocorrect policy with undo                       | M      | Bad corrections are worse than none    | composer, strip            |
|                 | D-pad region                                       | S      |                                        | layout tree                |
|                 | Joystick and mouse, as examples only               | M      | No real user yet                       | regions                    |
| **Later**       | A correction engine and dictionaries               | XL     | Quality, size, licences, each language | autocorrect                |
|                 | GIF and sticker panels (host supplies the service) | M      | Third-party terms                      | panels                     |
|                 | Kaomoji and clipboard panels                       | S each |                                        | panels                     |
| **Deferred**    | Glide typing                                       | XL     | Needs a decoder                        | engine, ownership          |
| **Not planned** | Firmware key matrix                                |        | Solves nothing here                    |                            |

## Layout model

In place:

```dart
extension type const KeyId(String value) {}

sealed class LayoutNode { const LayoutNode(); }

// RowNode, ColumnNode: children with flex or fixed units.
// KeySlot(id), Gap: leaves.
// GridNode: columns, rows, cells with columnSpan and rowSpan.

class KeyboardLayout {
  const KeyboardLayout(this.id, this.root);
  final String id;
  final LayoutNode root;
}

class KeyGeometry {
  final Rect hitBounds; // keycap plus its share of the gaps
  final Rect keycap;
  final Path? shape; // only for non-rectangular keys
  final Rect anchor; // where popups attach
  final int focusOrder;
}

class KeyboardLayer {
  const KeyboardLayer({
    required this.name,
    this.layoutId, // null: the keymap's default layout
    required this.bindings,
  });

  /// Builds the layout and the slot ids from rows.
  factory KeyboardLayer.rows(String name, List<List<RowItem>> rows);

  final String name;
  final String? layoutId;
  final Map<KeyId, KeyBinding> bindings;
}
```

- `KeyBinding` replaces `KeyDefinition`. `flex`, the spacer constructor and
  `SpacerAction` are gone: size and gaps belong to the layout. A plain
  `KeyBinding` is a row item of one unit, `RowSpan` sets another width and
  `RowGap` leaves space.
- A transparent key falls through only to the same id lower in the stack.
  Shared ids (`space`, `enter`, `backspace`, `shift`) carry across layouts. A
  missing id does nothing. Rows name their slots by position, so a transparent
  key without an id keeps the old positional fall-through.
- Layouts stay `const`, and the renderer places keys with
  `CustomMultiChildLayout` and `LayoutId(keyId)`.

Still to come:

- User remapping is an overlay, `{layer: {keyId: binding}}`. A saved overlay
  needs a schema version from the first release, and must not contain widgets,
  so serialisable fields are kept apart from builders, icons and style
  overrides.
- One-handed, floating and split modes are transforms of the resolved geometry,
  not extra models. Split needs a split point on rows.
- An L-shaped slot of two rectangles, for ISO Enter only.
- `RegionSlot(id, region)`: a non-key area.

### Height

- One unit is `keyHeight * scale`. A row is 1 unit, a column sums its children,
  a grid uses its row count, a scrolling region counts what is visible.
- An explicit `height` sets the unit to `height / units`.
- A keymap-wide `bodyUnits` replaces `rowCount`, defaulting to the tallest
  layout, so switching layers never resizes the keyboard.
- Panels get the same body height. Toolbar and modifier bar are outside it.

### Touch ownership

> A pointer is bound at pointer-down to one key id and binding. It produces
> exactly one release for that binding, whatever layer, layout or panel changes
> happen afterwards. New geometry never retargets a held pointer. A pointer
> whose key disappears gets no tap, repeat or popup, but still gets `keyUp` or
> hold release.

This is in place. The same place later gives slide-to-retarget, nearest-key hit
testing in gaps, and the pointer path for glide typing.

### Regions

- **Key region** (scrolling column): a list of bindings with ids such as
  `strip:0`, so layers and remaps still apply.
- **Widget region** (D-pad, trackpad, joystick, custom): a builder that reports
  through the controller. The core ships the slot, the scrolling column and a
  D-pad that sends the existing arrow actions. A joystick or mouse stays an
  example, because a text field cannot consume their events.

### Order of work

1. Tests that record every built-in key rectangle at three widths. Done.
2. Key ids and transparency by id. Done.
3. Move touch ownership to the keyboard. Done.
4. Tree, resolver and `CustomMultiChildLayout`, reproducing today's rectangles.
   Done.
5. Spans, ISO and regions. Grid spans are in; ISO and regions are not.

## Text input (0.2)

Suggestions, autocorrect, voice and emoji search all need to read and edit the
text around the cursor. `TextTarget` is that interface, with adapters for a
plain `TextEditingController` and for the focused field of
`LayeredKeyboardInput`. A host that is not a text field, such as a custom
editor, implements `TextTarget` itself.

```dart
abstract interface class TextTarget {
  TextEditingValue get value;
  TextTargetHints get hints; // input type, obscured, learning allowed
  Stream<TextEditingValue> get externalChanges;
  void commitText(String text);
  void setComposing(String text);
  void finishComposing();
  void deleteSurrounding(int before, int after);
  void replaceRange(TextRange range, String text);
  void performAction(TextInputAction action);
  void batch(void Function() edits);
}
```

Adapters cover `LayeredKeyboardInput` and a plain `TextEditingController`. A
host that is not a text field, such as a custom editor, implements `TextTarget`
itself.

### Input composer

The pipeline between the controller and the target is in place:
`macro expansion → word and autocorrect → punctuation → auto-capital hint`.

- Auto-capitalization and the double-space period run in it. The Shift hint is
  its keyboard-state output, and it hears outside edits through
  `TextTarget.externalChanges`.
- A composing word is extended by typing and shortened by Backspace, instead
  of every edit clearing the composing range.
- A `WordComposer` can replace the word stage, for a dictionary, an input
  method or an autocorrect policy. The pipeline decides when it may run (no
  obscured or non-prose fields) and when to reset it.
- A test-only dictionary word composer proves the contract: it composes the
  current word, commits a correction on space and reverts it on an immediate
  backspace, using only the public `TextTarget` members.

Still to come here: dead keys, transliteration and CJK input; a suggestion
provider; and a real autocorrect policy with undo.

## Suggestions and autocorrect

```dart
abstract interface class SuggestionProvider {
  Future<List<Suggestion>> suggest(SuggestionQuery query, Cancellation cancel);
  void learn(String committed);
}
```

- The query carries the composing word, text before the cursor and locale.
  Touch positions can be added once the keyboard owns pointers.
- The strip shares the toolbar slot, as Gboard does.
- Autocorrect is a separate policy: threshold, separators, backspace reverts.
- **Never suggest, learn or correct in obscured fields**, and no correction for
  URL, email or number input.
- Hosts can plug in their own provider first. A built-in engine comes later:
  SymSpell-style candidates ranked by edit distance, key proximity (from the new
  geometry) and word frequency, as a pure Dart companion package, starting with
  English and Indonesian.

## Panels: emoji, GIF, stickers

Panels are **not** layers. Layer rules (momentary, transparent) mean nothing for
them, and searching shows the letter keys and the panel at the same time.

- The controller keeps a panel stack with `openPanel(id)` and `closePanel()`.
- A panel says whether it keeps the toolbar and which key layer sits under it.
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
- **Testing:** assertions on resolved rectangles, goldens
  per layout mode, and the dependency boundary test extended to companions.
