# flutter_layered_keyboard

[![pub package](https://img.shields.io/pub/v/flutter_layered_keyboard.svg?include_prereleases)](https://pub.dev/packages/flutter_layered_keyboard)
[![CI](https://github.com/karnadii/flutter_layered_keyboard/actions/workflows/ci.yml/badge.svg)](https://github.com/karnadii/flutter_layered_keyboard/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

[Web demo](https://karnadii.github.io/flutter_layered_keyboard/)

An on-screen keyboard widget for Flutter. A layout is a set of layers, in the
way [ZMK](https://zmk.dev) keyboard firmware describes them.

Put it around your app and every text field uses it instead of the device
keyboard. It works inside your app only: it is not a system keyboard that other
apps can use.

> **Pre-1.0 — expect breaking changes.** This package began as a virtual
> keyboard for a math editor and a code editor, designed to make layouts
> easy to build following keyboard-firmware principles (ZMK, QMK and the
> like): layers, hold-tap keys, macros and so on. But the ideas kept
> pouring in — panels, suggestions, and emulated keyboards, mice,
> gamepads and touchpads driven by sensors — and the goal has stretched
> well beyond that. Until it reaches 1.0, expect APIs to change in
> breaking ways between releases. Pin an exact version if stability
> matters to you.

## Screenshots

Everything below is built with this package, from the example app.
Build something like this — or better: your own layout, your own
sensors, your own panels.

|                                                                                              |                                                                               |
| -------------------------------------------------------------------------------------------- | ----------------------------------------------------------------------------- |
| ![Pointing stick between the letters](screenshots/pointing-stick-keyboard.jpg)<br>**Pointing stick** — push it to move the pointer, hold Fn for numbers and symbols, with the three mouse buttons under the spacebar. | ![Pointing stick pushed](screenshots/pointing-stick-open.jpg)<br>**Stick pushed** — the arrow pad opens around the nub. |
| ![Knob and slider scene](screenshots/knob-and-slider.jpg)<br>**Knob and slider** — knobs, sliders and a rotary encoder lighting a firefly swarm. | ![Typing keyboard with stick and edit menu](screenshots/typing-keyboard.jpg)<br>**Typing keyboard** — a pointing stick on G H V B and a radial edit menu on F G C V. |
| ![Radial menu button](screenshots/radial-menu-keyboard.jpg)<br>**Radial menu** — the three-dot button between G and V opens the actions. | ![Radial edit menu open](screenshots/typing-keyboard-radial-open.jpg)<br>**Radial open** — drag from the button to an action. |
| ![ThinkPad-style touchpad](screenshots/touchpad_thinkpad.png)<br>**Touchpad** — the ThinkPad-style pad: three trapezoid buttons over a matte pad, driving a real map. | ![Gamepad with symmetric sticks](screenshots/gamepad-symmetric-sticks.jpg)<br>**Gamepad** — symmetric sticks: two thumbs at once, sticks, triggers and buttons together. |

## What it does

- Replaces the device keyboard for your app's text fields, with an option to
  switch back.
- Layers: switch, hold, toggle, one-shot, transparent and conditional.
- Layouts as a tree of rows, columns and grids with spanning cells, or written
  as plain rows of keys.
- Hold-tap keys, macros and separate shifted symbols.
- Press previews, long-press alternates, key repeat, swipe on Backspace to
  delete words, slide on the spacebar to move the cursor.
- Typing into a `TextEditingController` or any `TextTarget`, with
  auto-capitalization and a pluggable typing stage.
- Themes in the Material (Gboard colors), iOS and Windows shapes,
  generatable from a seed or your app's colors, with themed motion
  and popup geometry.
- Toolbar with layout tabs and buttons.
- Panels in place of the keys — your own (a GIF, sticker or symbol picker)
  behind a simple registration, with text hand-off to a panel's search box;
  the built-in emoji, clipboard, text-editing, menu, language and appearance
  panels come from the companion `flutter_layered_keyboard_panels`.
- Emulated keyboard, mouse, gamepad and touchpad output, driven by device keys
  and by sensors: joystick, D-pad, trigger, wheel, touchpad, pointing stick,
  radial menu, rotary encoder, knob and slider.
- A suggestion strip for your own suggestions, and cut, copy and paste
  actions whose history a clipboard panel (in the panels package) shows.
- Any widget as a key label.
- Screen reader labels and D-pad focus navigation.
- Built-in layouts chosen from the field type: US English letters, email, URL,
  password, phone, numeric, date/time and a compact digit pad.
- Keyboard testers and keymap editors: interaction modes, key
  marks, true-unit sizing, `KeymapView` and `HardwareKeyMirror`.
- Languages: eight built-in letters layouts — Arabic right-to-left,
  Korean composed from jamo into syllables — with automatic selection
  from the system locale and translated keyboard text.
- An appearance panel (themes, icon packs, emoji fonts, key fonts) in the
  companion panels package, applying the tapped choice through your
  callbacks.

What you can build with it: a phone that stands in for a gamepad, keyboard or
touchpad; an emergency keyboard or touchpad when the real one breaks; a remote
control for a media centre or an RC car. Inside the app, keys and sensors drive
emulated devices that the host reads. Sending HID to another computer needs the
planned sibling packages and does not exist yet.

## What you wire yourself

This package is the keyboard engine — the widgets, models and seams — not a
finished keyboard app. It gives you the keyboard and the plugs; your app
wires the text, the data and the platform services behind them. Anything
that needs a plugin, a large font or dictionary, a permission, or your
users' accounts stays out of the core by design, so the package stays lean:
its only runtime dependencies are Flutter, `collection` and
`material_symbols_icons`, and features that would bloat it land in companion
packages behind the same interfaces (`flutter_layered_keyboard_haptics`,
`flutter_layered_keyboard_panels` and
`flutter_layered_keyboard_devices`).
What the package does ship — built-in keymaps and themes — are defaults
behind seams, not commitments: every one sits behind a resolver slot, a
registry entry, a panels-map registration, or a callback, ready to be
replaced wholesale by the host's own. The built-in panels and their emoji
catalog live in `flutter_layered_keyboard_panels`.

|                        | Package provides                                                                                                                                                                        | Host wires                                                                                                       |
| ---------------------- | ------------------------------------------------------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------- |
| Text                   | Key events, `attachTarget`, the composer pipeline, and `LayeredKeyboardInput`, which edits only through the focused text client | The text itself: a `TextEditingController` or `TextTarget` (and its `FocusNode`). The controller holds no text |
| Layouts                | Built-in keymaps by field type, a resolver with one replaceable slot per kind, and keymaps, layouts and sensors you write yourself | Which keymap each field gets, and special-purpose layouts (PIN, kiosk, TV)                                      |
| Suggestions            | The strip UI, its session, and the `SuggestionProvider` interface                                                       | The suggestions: the engine, dictionaries and any learning, or your service                                      |
| Panels                 | Panel hosting (the stack, text redirect, back handling), panel ids in `KeyboardPanelIds`, and the `panel_kit.dart` building blocks | Which panels to register — the built-in emoji, clipboard, text-editing, menu, language and appearance panels come from `flutter_layered_keyboard_panels`; GIF/sticker services and what inserted media does |
| Fonts and icons        | `keyTextStyle`/`hintTextStyle` seams, font and icon-pack pickers, `KeyboardIcons` and the `Symbols` sets, icon remapping | The font families on offer — bundled or loaded by the app. The package ships no text or emoji fonts            |
| Persistence            | The `KeyboardDataStore` interface small lists sync through                                                              | Storage itself: files, preferences or your sync backend, for recents, choices and remaps                         |
| Feedback               | Feedback events, the system click, and haptics by default                                                              | Custom sounds and haptic patterns: a companion package (see `flutter_layered_keyboard_haptics`) or your own `KeyboardFeedback` |
| Devices                | The `DeviceOutput` seam with output routing to text, the output or both, and the device vocabulary (actions, buttons, sensors) | The emulated device models — keyboard, mouse, gamepad and touchpad — from `flutter_layered_keyboard_devices`; getting output to a real computer. Nothing leaves the app today; HID transports are separate future packages |
| Choice                 | Pickers for theme, font, emoji font and icons, reporting the choice                                                     | Saving it, and applying it: the theme, the text style, the emoji panel, the keymap                              |

Not in the core, by design: a system-wide keyboard for other apps (this one
works inside your app only), OS-level input injection, speech recognition
(a future companion behind a core interface; microphone permission and
usage strings are the host's), and anything account-backed.

## Install

Add the package:

```sh
flutter pub add flutter_layered_keyboard:^0.6.0-dev.1
```

Requires Flutter 3.44.0 or later (Dart `^3.12.0`). The built-in icons are
Material Symbols in the rounded style, from the `material_symbols_icons` package this package
depends on; its fonts bundle with the package, so there is nothing extra
to declare. `Symbols` is re-exported for the outlined and sharp styles
and the fill, weight, grade and optical-size axes. An icon pack whose
glyphs differ per key — another font, another codepoint for the same
job — resolves at render time: pass a `KeyboardIconResolver` (a pack's
`resolveIcon`, or your own mapping) as the keyboard's `iconResolver`,
or the input options' for fields. It is asked for every key icon
drawn — the Enter key's action icons included — and so do the
built-in panels' and toolbar's chrome icons, so switching packs
needs no keymap rebuild. (Swapping the keymap's font family with
`Keymap.withIconFontFamily` still works for the Material
Symbols styles.) The key font reaches the same places: merge a
`KeyboardFontOption`'s style (from `flutter_layered_keyboard_panels`)
into the theme's key text style and
the press popup, alternates popup, suggestion strip and bar labels
inherit its family where their own styles set none, while panel
body text stays in your app's font.

## Quick start

```dart
MaterialApp(
  builder: (context, child) => LayeredKeyboardInput(child: child!),
  home: const HomePage(),
);
```

That is all. Ordinary `TextField`s now open this keyboard:

- It slides up, and `Scaffold` makes room, because its height is reported in
  `MediaQuery.viewInsets`.
- Typed text goes through the field's `inputFormatters`, `onChanged` and
  `onSubmitted`.
- The layout follows the field: email and URL fields get the keys they need,
  number and phone fields get a numeric pad, and obscured fields get a number
  row. Enter shows the field's action, passwords have no press previews, and
  capitalization follows the field.
- The system back button and Escape close the keyboard first.
- A field with `keyboardType: TextInputType.none` shows no keyboard, so a custom
  editor can drive its own `LayeredKeyboard`.

### Layouts by field type

| Field                                                    | Layout                              |
| -------------------------------------------------------- | ----------------------------------- |
| `text`, `name`, `streetAddress`, `multiline`             | Letters in the selected language (US English by default) |
| `emailAddress`, `twitter`                                | Letters with `@` and domain endings |
| `url`, `webSearch`                                       | Letters with `/` and domain endings |
| Obscured fields, `visiblePassword`                       | Letters with a number row           |
| `number` with `decimal` or `signed`                      | Decimal or signed pad               |
| Other `number` fields, numeric passwords, one-time codes | Digit pad                           |
| `phone`                                                  | Phone pad                           |
| `datetime`                                               | Date and time pad                   |

`DefaultKeymapResolver` has one slot per layout, so you can replace just the
letters layout and keep the rest. Pass your resolver as `resolveKeymap`, or set a
keymap on a subtree with `LayeredKeyboardInputOptions`. For a number row above
the letters of ordinary fields, as Gboard offers as a setting, pass
`UsEnKeymap.build(hasNumberRow: true)` as the `text:` slot.

**Autofill:** the keyboard cannot read saved passwords, SMS codes or the device's
suggestion bar. If a field needs platform autofill, wrap it in
`LayeredKeyboardInputOptions.system(child: field)`. A one-time code field with
`keyboardType: TextInputType.number` gets the digit pad; a text code field
keeps the letters layout.

Mount only one `LayeredKeyboardInput`, because Flutter has one text input
control for the whole app.

## Recipes

The quick start and the layouts table above cover an ordinary app. These are
the other setups hosts reach for; each assumes the quick start unless it
says otherwise, and links to the section that goes deeper.

### One field, or one kind of field

Wrap just that subtree. The nearest options to a field win over the app-wide
setup, and `LayeredKeyboardInputOptions.system` gives that field the device
keyboard instead — handy for the one field that needs platform autofill:

```dart
LayeredKeyboardInputOptions(
  keymap: UsEnKeymap.build(hasNumberRow: true),
  child: const TextField(),
)
```

See [Options per field](#options-per-field).

### A PIN or digits-only entry

Number, one-time-code and obscured numeric fields get the digit pad from the
table above. To force digits on any field, give it the pad explicitly; an
obscured field also gets no press previews and no word work:

```dart
LayeredKeyboardInputOptions(
  keymap: DigitPadKeymap.standard,
  child: TextField(
    obscureText: true,
    keyboardType: TextInputType.number,
  ),
)
```

### A kiosk: your keyboard, with no way back

Leave `enabled` at its default and pass no `onEnabledChanged`, so no switch
to the device keyboard is offered, resolve every field to one fixed keymap,
and wrap nothing in `LayeredKeyboardInputOptions.system`:

```dart
LayeredKeyboardInput(
  resolveKeymap: (_) => myKeymap,
  theme: myTheme,
  child: child,
)
```

See [Customizing the app keyboard](#customizing-the-app-keyboard).

### An editor that is not a text field

Place a `LayeredKeyboard` yourself and attach a target — a calculator
display, a code editor, a math surface. `attachTarget` routes the keys
through an `InputComposer` into the target and keeps automatic Shift in
sync with it, or implement `TextTarget` for your own editor:

```dart
final keyboard = LayeredKeyboardController(keymap: myKeymap);
keyboard.attachTarget(
  TextEditingControllerTarget(textController, focusNode: focusNode),
  capitalization: TextCapitalization.sentences,
);

LayeredKeyboard(controller: keyboard)
```

See [Driving a keyboard yourself](#driving-a-keyboard-yourself) and
[Text targets](#text-targets).

### TV and remotes: D-pad focus

`LayeredKeyboard` keys can take focus for a remote or D-pad. This needs a
keyboard you place yourself; keys reached through `LayeredKeyboardInput`
cannot be focused that way yet (see [Limitations](#limitations)):

```dart
LayeredKeyboard(
  controller: keyboard,
  behavior: const KeyboardBehavior(enableFocusNavigation: true),
)
```

### A PC remote: emulated devices

Give the controller an attached source from `EmulatedDevices` (in
`flutter_layered_keyboard_devices`) and route output to it, or to both the
output and your text. Keys and sensors then drive the modeled keyboard, mouse,
gamepad and touchpad, and you read their state — or listen to every edge —
from the host side:

```dart
final devices = EmulatedDevices(
  keyboard: const EmulatedKeyboardConfig(
    targetLayout: TargetKeyboardLayout.us,
  ),
  mouse: const EmulatedMouseConfig(buttons: 5),
  gamepad: const EmulatedGamepadConfig(),
);
final keyboard = LayeredKeyboardController(
  keymap: myKeymap,
  deviceOutput: devices.attach(),
  output: KeyboardOutput.both,
);
```

Be clear-eyed about the boundary: the devices are modeled in-app today, and
nothing leaves the app until the planned HID sibling packages land. See
[Emulated devices and sensors](#emulated-devices-and-sensors) and
[What you wire yourself](#what-you-wire-yourself).

## Languages

A language is a `KeyboardLanguage`: an id, a name (and its native name), a
direction, an alphabet, accented variants by letter, and its letters
keymap. The package ships US English, Indonesian, Spanish, French
(AZERTY), German (QWERTZ), Portuguese, Arabic and Korean in a
`KeyboardLanguageRegistry` you start from and can add to — `register`
replaces by id, so your own layout can override a built-in, and a
language you register there is how other languages (and regional
variants) are offered: the built-ins are the reviewed defaults, not
the catalogue. Korean types Hangul jamo, which its `HangulStage`
composes into syllables in the composing range — no dictionary
needed. A language carries its typing stages in `createInputStages`;
`LayeredKeyboardInput` and `attachTarget` append them after the
composer's own stages:

```dart
final languages = KeyboardLanguageRegistry();

final options = LayeredKeyboardInputOptions(
  language: languages.byId('fr'),
  child: const TextField(),
);
```

Ordinary text fields then use the language's letters, with accented
variants a long press away on each letter; an explicit `text:` slot
wins over the language.

To start from the system locale instead of a fixed choice, give
`LayeredKeyboardInput` the registry with `useSystemLanguage: true`
(or pass both to a `DefaultKeymapResolver` as `resolveKeymap`): each
field follows the device locale (exact tag, then language and script,
then language), falling back to `fallbackLanguageId`, then English.
An explicit `language:` (on the input, or on a field's options) always
wins over the system language, which is how a manual pick from the
panel overrides the system default. A language can also
carry its own keymaps for the other slots (`emailKeymap`,
`digitPadKeymap`, `phoneKeymap`, …); each slot falls back slot →
language → built-in, so overriding any built-in layout — the digit
pad included — is a resolver slot or a registry entry away. Register the
`LanguagePanel` from `flutter_layered_keyboard_panels` like the other
panels and a long press of the spacebar opens it: tapping a
language reports it to your callback and closes, and keeping the
selected id (and saving it) is yours to wire. Layouts stay physical
for every language, Arabic included — its keymap is authored in
visual order. A language's `direction` is for your field, not the
keys: pass it as the field's `textDirection` (Arabic puts the text
and cursor at the right) and the keyboard follows the selection.

The keyboard's own words follow the same selection. Under
`LayeredKeyboardInput` the selected language's `strings` are used for
you (an options' `strings` still wins for its fields); when you place
a `LayeredKeyboard` yourself, pass the language's `strings` as its
`strings`. Panel titles, button labels and spoken
labels — "Search emoji", "Clipboard", the menu and appearance tabs —
speak that language, English by default. Every field defaults to its
English word, so hosts override only what they want to change. Emoji
category names are catalog data and stay in the language the catalog
was written in; pass your own categories to translate them.

## Options per field

The options nearest to a field apply to it.

```dart
// Another layout.
LayeredKeyboardInputOptions(
  keymap: UsEnKeymap.build(hasNumberRow: true),
  child: const TextField(),
);

// The device keyboard.
LayeredKeyboardInputOptions.system(child: const TextField());
```

## Letting users choose their keyboard

Your app owns the setting. With `isEnabled: false` fields open the device
keyboard.

```dart
MaterialApp(
  builder: (context, child) => ValueListenableBuilder<bool>(
    valueListenable: useAppKeyboard,
    child: child,
    builder: (context, enabled, child) => LayeredKeyboardInput(
      isEnabled: enabled,
      onEnabledChanged: (value) => useAppKeyboard.value = value,
      child: child!,
    ),
  ),
  home: const HomePage(),
);
```

Setting `onEnabledChanged` adds a button for the device keyboard to the default
keyboard, and a strip above the device keyboard that leads back. Hardware and
floating keyboards show no strip, so offer the setting in your app too.

Changing `isEnabled` while a field is focused unfocuses and refocuses it, so
code
that runs when a field loses focus will run.

## Customizing the app keyboard

Pass `theme`, `toolbar`, `footer`, `panels`, `sizing` and `behavior`
to `LayeredKeyboardInput` and its default builder uses them, with the
field's Enter action, its obscured press previews and the input's
feedback filled in for you:

```dart
LayeredKeyboardInput(
  theme: KeyboardTheme.materialDark,
  sizing: const KeyboardSizing.stretched(bodyUnits: 4),
  behavior: const KeyboardBehavior(showKeyHints: false),
  // The layout of fields that give none in their options.
  resolveKeymap: LayeredKeyboardInput.standard,
  // Handle your own actions. True means nothing is typed.
  onKey: (event, details) {
    if (event.effectiveAction case NamedCustomAction(id: 'emoji')) {
      if (event.type == LayeredKeyboardEventType.keyTap) openEmojiPicker();
      return true;
    }
    return false;
  },
  composer: InputComposer(enableDoubleSpacePeriod: true),
  child: child,
);
```

`keyboardBuilder` replaces the keyboard for full control. Build a
`LayeredKeyboard` with `details.controller`; whatever you leave unset
(its feedback, the field's Enter action and words, suggestions, the
least key-area height, press previews for obscured fields) is taken
from the field and the input for you:

```dart
keyboardBuilder: (context, details) => LayeredKeyboard(
  controller: details.controller,
  theme: KeyboardTheme.materialDark,
),
```

`LayeredKeyboardInput.of(context)` gives `show`, `hide`, `isVisible`, `height`
and `textTarget`.

## Driving a keyboard yourself

For an editor that is not a text field, such as a calculator display or a math
editor, place a `LayeredKeyboard` where you want it and handle its events.

```dart
final keyboard = LayeredKeyboardController(keymap: myKeymap);
keyboard.attachTarget(
  TextEditingControllerTarget(textController, focusNode: focusNode),
  capitalization: TextCapitalization.sentences,
);

LayeredKeyboard(controller: keyboard)
```

Attaching writes to the `TextEditingController` through its target, so a
field's formatters and `onChanged` do not run. If the controller belongs to a
`TextField`, give the field `keyboardType: TextInputType.none` so that the
device keyboard stays closed. Typing edits the controller whether or not the
field is focused; the target's `focusNode:` is requested first, so the cursor
shows where the text lands. Give the target the field's
`UndoHistoryController` as `undoController:` and undo and redo keys go
through it.

## Testers and keymap editors

Two kinds of app draw the keyboard without typing on it: a **tester**,
where physical key presses light up the on-screen keys and tested
keys stay marked, and a **keymap editor**, where tapping a key
selects it instead of pressing it. Both rest on three pieces:
an interaction mode, pressing keys from code, and marks on keys.

`LayeredKeyboard(interaction: …)` — or the same parameter on
`LayeredKeyboardInput` and `LayeredKeyboardOverlay` — chooses how
keys answer touches:

- `KeyboardInteraction.typing` (the default) is today's behaviour.
- `KeyboardInteraction.select` selects instead of pressing. A tap
  on a key slot, an empty slot or a sensor slot calls
  `onKeySelected` with a `KeySelection` (slot id, layer name,
  binding, sensor binding and bounds, so a popover can sit beside
  the slot). No action runs and no `LayeredKeyboardEvent` is sent;
  there are no popups, alternates, slides or sensor engines. The
  key shows its pressed look while the finger is down, D-pad focus
  works, and Enter or Space on the focused key selects it.
- `KeyboardInteraction.display` ignores touch completely: pointer
  events pass through to the widgets behind the keyboard, as with
  `IgnorePointer`, and semantics show the keys as read-only.

Keys can also be pressed from code, through the same path a touch
takes — layers, hold-tap, behaviours, one-shot modifiers and device
output all apply, and events are sent. `tapBinding` taps a binding
you hold and `tapAction` taps a bare action; by slot id there are
`pressKey` and `releaseKey` (the binding is resolved on the current
layer at press time and released as pressed, even across a layer
change; unknown ids throw an `ArgumentError` naming the id and the
layer), `tapKey` to press, wait and release, and `releaseAllKeys`
for every key pressed from code — `dispose` calls it, so every
press gets its one release. For a tester that only mirrors a
physical keyboard, `showPressed(id, isPressed: …)` and
`clearShownPressed()` change only how a key looks: nothing
resolves and no event is sent. `pressedKeyIds` sits next to
`pressedBindings` and names the slots that look pressed, from
touch, `pressKey` or `showPressed`.

Marks are paint only — they never change layout, the label's
position or the touch area. A `KeyMarks` holds one `KeyMark` per
slot id (keys and sensors, in every mode):

```dart
final marks = KeyMarks({'auto:0:0': const KeyMark.success()});
LayeredKeyboard(
  controller: keyboard,
  interaction: KeyboardInteraction.display,
  marks: marks,
);
```

A mark has a style, an optional badge and a semantic label, and
presets `KeyMark.selected()`, `.success()`, `.warning()` and
`.muted()` that take their look from `KeyboardTheme.mark` (one
`KeyStyle` per kind: the accent for selected, green, amber, half
opacity). A mark's own style merges over its kind's. Layering,
bottom to top: the base style, the binding's `style`, the mark,
the pressed look, the focus ring. The badge sits in a square a
quarter of the keycap's shorter side and is never resized; the
semantic label is appended to the key's spoken label, such as
"A, tested". Which keys count as tested and what a selection
means belong to the host: the package only draws them.

A tester or editor draws the keyboard at its real proportions
with a sizing in true units. `KeyboardSizing.units()` makes 1u a
square — wider keys are exact multiples of it — centred in the
space it gets and never stretched to fill it, with the gap
between keys a fraction of 1u (`spacing:`) and labels scaling
with the unit:

```dart
final sizing = KeyboardSizing.units(
  unitSize: 48, // null fits the width, clamped to 24..64
  unitAspectRatio: 0.95,
  overflow: KeyboardUnitOverflow.scale, // or .scroll
);
```

`KeyboardLayout.widthUnits`/`heightUnits` give a layout's size in
units, and `Keymap.widthUnits`/`heightUnits` are the largest over
its layouts, so switching layers does not resize the keyboard.
`LayeredKeyboardInput` keeps its ordinary sizing unless a units
sizing is passed to it.

For one layer without managing a controller, use `KeymapView`: it
owns a controller unless you pass one, shows `layerName` (the
default layer when null), switches when the layer or keymap
changes, and has no toolbar, footer, suggestion strip, panel or
feedback. Its `interaction` is limited to `select` and `display`.
Several views of one keymap, one per layer, show every layer side
by side, as firmware editors do.

A tester mirrors a physical keyboard with `HardwareKeyMirror`,
built only on Flutter's `HardwareKeyboard` (no plugin, no focus
needed). It lights the matching key with `showPressed`, or
presses it for real with `runActions: true`, reports every press
through `onKey`, releases everything it pressed on unmount and on
losing focus, and returns `consumeEvents` from its handler:

```dart
HardwareKeyMirror(
  controller: controller,
  onKey: (keyId, {required bool isDown}) {
    if (isDown) marks[keyId] = const KeyMark.success();
  },
  child: KeymapView(keymap: ansiKeymap, controller: controller, marks: marks),
)
```

Which physical key belongs to which slot is `keyIdFor` when you
give one, else `Keymap.keyIdForPhysical` on the current layer: a
device key or a chord whose only non-modifier key it is, then a
character or label match, then the built-in roles (Enter,
Backspace, Space, Shift, Tab, Caps Lock, Escape), reading order
breaking ties.

An editor edits a keymap with `KeyboardLayer.withBinding` and
`withSensorBinding` (null removes) and puts the layer back with
`Keymap.replaceLayer`, which throws when the layer is not there
and validates the result; `Keymap.addLayer` throws on a duplicate
name. `Keymap.keyIdsWhere` finds the keys of a layer whose
binding passes a test. What a selection means, firmware formats
and flashing belong to the host. Worked pages are in the example
app (`example/lib/tester/keyboard_tester_page.dart` and
`example/lib/editor/keymap_editor_page.dart`).

## Text targets

`TextTarget` is the text side of an editor. A keyboard, a composer or a
suggestion engine reads and edits it without knowing what is behind it. Two
adapters ship:

- `TextEditingControllerTarget` edits a plain `TextEditingController`.
- `TextInputClientTarget` edits the focused field of `LayeredKeyboardInput`
  through its `TextInputClient`, so the field's `inputFormatters`, `onChanged`
  and other callbacks run and its controller is never written directly. The
  package owns it; get it from the input's handle instead of constructing it.

```dart
final target = LayeredKeyboardInput.maybeOf(context)?.textTarget.value;
target?.setComposing('hello');
target?.commitText('hello ');
```

The handle's `textTarget` is a `ValueListenable<TextTarget?>` that follows
focus changes. `maybeOf` returns null when there is no `LayeredKeyboardInput`
above the context.

`TextTargetHints` describes the field: its input type, whether it is obscured,
whether suggestions may learn from it and whether it wants autocorrect. An
editor that is not a text field implements `TextTarget` itself.

Ranges use UTF-16 code unit offsets, like `TextEditingValue`. Text-counting
operations such as `deleteSurrounding` count grapheme clusters, so emoji and
combining marks are never split. An invalid selection edits at the end of the
text; composing text is replaced by `commitText` and adjusted or cleared by
other edits.

## Input composer

`InputComposer` is the pipeline between a keyboard and a `TextTarget`. It
expands macros, keeps a composing word together, turns a double space into a
period and asks for Shift when the next character starts a sentence.

```dart
final composer = InputComposer(
  enableDoubleSpacePeriod: true,
  stages: [MyStage()],
);
final shift = composer.applyEventToTarget(
  target,
  event,
  textCapitalization: TextCapitalization.sentences,
);
if (shift != null) keyboardController.setShift(shift, isAutomatic: true);
```

`applyEventToTarget` is the whole pipeline: text edits, cursor
movement, select all, cut, copy, paste and undo/redo. The lower-level
`composer.handle(event, target)` underneath it only edits text, so use
it only when driving the stages yourself.

Call `composer.dispose()` when you are done with it: it stops listening to the
target, and a new target ends the old listener on its own.

`attachTarget` and `LayeredKeyboardInput` run the same composer: pass
`stages:` to the `InputComposer` and they apply to both a plain
controller and the focused field, with the active language's stages
appended after them. Text edits from one key reach the field as one update, so its
formatters and callbacks run once. `TextTargetHints` tells the composer what
the field accepts: obscured fields, fields with autocorrect off and non-prose
input types such as email or number get no stage work and no double-space
period.

An `InputStage` rewrites what a key types, in order, first to consume
the event winning:

```dart
abstract interface class InputStage {
  bool handle(LayeredKeyboardEvent event, TextTarget target);
  void reset();
  void dispose();
}
```

`handle` runs inside the pipeline's batch, after multi-tap and before the
double-space period, and returns true when it consumed the event. The
pipeline calls `reset()` on every stage when the word ends: another field
or an outside edit, a moved cursor, select all, undo, redo or another
action that leaves the word. Shift, Caps Lock and layer changes keep it,
so the user can still reach an apostrophe on the symbols layer. While the
host gave the composer no stages, a default stage extends the composing
range by typing and shortens it by Backspace, after any stages the
language brought. A dictionary stage that
corrects on space and reverts on an immediate backspace needs nothing
beyond `TextTarget.setComposing`, `commitText` and `replaceRange`; the
example's Telex stage (`example/lib/extensions/telex_stage.dart`) is a
worked example carried by a custom `KeyboardLanguage`.

## Handling events

This applies when you drive a keyboard yourself. The controller holds no text. Every interaction arrives as a
`LayeredKeyboardEvent`, and `effectiveAction` is what it means after Shift,
alternates and hold-taps are taken into account. Handle your own actions and
pass the rest on:

```dart
void onKeyEvent(LayeredKeyboardEvent event) {
  if (event.type != LayeredKeyboardEventType.keyTap &&
      event.type != LayeredKeyboardEventType.keyRepeat) {
    return;
  }
  switch (event.effectiveAction) {
    case NamedCustomAction(id: 'emoji'):
      openEmojiPicker();
    case DismissKeyboardAction():
      closeKeyboard();
    default:
      composer.applyEventToTarget(target, event);
  }
}
```

## Layers

A base layer is always active. Other layers stack on top of it, and the keyboard
shows the top one.

| ZMK         | Key                         | Effect                               |
| ----------- | --------------------------- | ------------------------------------ |
| `&to`       | `KeyBinding.layerTo`        | Change the base layer                |
| `&mo`       | `KeyBinding.layerMomentary` | Layer on while held                  |
| `&tog`      | `KeyBinding.layerToggle`    | Layer on or off                      |
| `&sl`       | `KeyBinding.layerSticky`    | Layer on for the next key            |
| `&trans`    | `KeyBinding.transparent`    | Show the key of the layer below      |
| `&none`     | `KeyBinding.noop`           | Blank key                            |
| `&lt` `&mt` | `KeyBinding.holdTap`        | One action on tap, another on hold   |
| `&td`       | `TapDanceBehavior`          | Repeated taps pick the action        |
| `&mm`       | `ModMorphBehavior`          | One action, another under Shift/modifiers |
| macro       | `KeyBinding.macroSequence`  | Several actions from one tap         |
| tri-layer   | `ConditionalLayer`          | A layer on while other layers are on |

A transparent key falls through to the same slot id in the layer below, or to
the key named by its `KeyBinding.fallThroughId` when it has one. `space`,
`enter`, `backspace` and `shift` carry an id already, and
`copyWith(fallThroughId: ...)` gives any
key one. A rows-built layer names its slots by position, so a transparent key
without an id falls through to the same position. A transparent key that finds
nothing becomes a no-op.

Hold-tap keys decide on time alone by default
(`HoldTapFlavor.tapPreferred`): a second finger inside the tapping term still
taps the base layer. With `flavor: HoldTapFlavor.holdPreferred` that second
press settles the hold-tap first — the layer or modifier applies, and the new
press re-resolves by slot — which is what makes a fast two-finger layer-tap
chord land. `requirePriorIdle` goes the other way: a dual-function key pressed
right after another key always taps, so rolling typing cannot strand a layer.
`KeyboardAction.oneShotModifier` arms a modifier on tap for the next content
key (held, it is a plain modifier; tapped repeatedly it latches), and
`KeyboardAction.delay` paces macro steps on the emulated-device path, where
text macros stay one atomic edit.

`TapDanceBehavior` (`&td`) counts taps inside the tapping term and taps the
counted action when the term runs out; a hold past the term presses its
`hold` action until the key is released. `ModMorphBehavior` (`&mm`) emits
its `morphed` action while Shift or one of its `modifiers` is on, releasing
the triggering modifiers for it unless `shouldKeepModifiers` is set, and the key
shows the morphed label while the morph applies. Both are behaviours, like
a host's own `KeyBehavior` (see [Your own key
behaviours](#your-own-key-behaviours)).

## Writing a keymap

```dart
final keymap = Keymap(
  name: 'editor',
  defaultLayerName: 'base',
  conditionalLayers: const [
    ConditionalLayer(ifLayerNames: {'lower', 'raise'}, thenLayerName: 'adjust'),
  ],
  layers: [
    KeyboardLayer.rows('base', [
      [
        KeyBinding.character(
          'q',
          legends: const {KeyLegendPosition.topRight: KeyLegend('1')},
        ),
        KeyBinding.character(
          'e',
          alternates: [KeyAlternate.character('é'), KeyAlternate.character('è')],
        ),
        KeyBinding.character(',', shifted: ';'),
      ],
      [
        RowSpan(KeyBinding.shift(), 1.5),
        RowSpan(
          KeyBinding.holdTap(
            label: 'space',
            tap: const KeyboardAction.space(),
            hold: const KeyboardAction.layerMomentary('lower'),
            role: KeyRole.space,
          ),
          4,
        ),
        RowSpan(KeyBinding.layerSticky('raise', label: 'SYM'), 1.5),
        RowSpan(KeyBinding.backspace(), 1.5),
      ],
    ]),
    KeyboardLayer.rows('lower', [
      [
        KeyBinding.character('1'),
        KeyBinding.character('2'),
        KeyBinding.macroSequence(const [
          KeyboardAction.character('()'),
          KeyboardAction.arrowLeft(),
        ], label: '()'),
      ],
      [
        RowSpan(KeyBinding.transparent(), 1.5),
        RowSpan(KeyBinding.transparent(), 4),
        RowSpan(KeyBinding.transparent(), 1.5),
      ],
    ]),
    KeyboardLayer.rows('raise', [
      [KeyBinding.character('!'), KeyBinding.character('@')],
      [KeyBinding.enter()],
    ]),
    KeyboardLayer.rows('adjust', [
      [KeyBinding.noop(), KeyBinding.backspace()],
    ]),
  ],
);
```

Widths and gaps live in the rows. A plain `KeyBinding` is one unit wide;
`RowSpan(binding, units)` gives a key another width and `RowGap(flex: units)`
leaves empty space. `RowSensor(id)` puts a [sensor](#sensor-slots) in a key's
place, as large as the keys around it. `KeyboardLayer` and `Keymap` have `copyWith` and
`mapBindings` to derive one keymap from another.

### Split keys

A row cell can hold several smaller keys. `RowSplit.vertical` stacks them top
to bottom and `RowSplit.horizontal` places them side by side. `units` sets the
width of the cell, and the parts share it equally:

```dart
[
  KeyBinding(action: KeyboardAction.arrowLeft(), label: '←'),
  RowSplit.vertical([
    KeyBinding(action: KeyboardAction.arrowUp(), label: '↑'),
    KeyBinding(action: KeyboardAction.arrowDown(), label: '↓'),
  ]),
  KeyBinding(action: KeyboardAction.arrowRight(), label: '→'),
]
```

The parts keep the normal gap between them, so a stacked pair looks like two
half-height keys in one cell. They get their own slot ids in reading order,
`auto:<row>:<column>:<part>`, so a transparent part falls through to the same
part of the layer below and the ids of the other keys do not move.

## Alternates

A key offers alternates with `alternates`. A long press opens them in a popup,
and the finger slides to one and lifts to choose it:

```dart
KeyBinding.character(
  'e',
  alternates: [KeyAlternate.character('é'), KeyAlternate.character('è')],
)
```

An alternate can run any `KeyboardAction`, not only a character, so a host can
build a layout-switch key from the same popup.

The popup is a row grid above the key by default.
`KeyboardBehavior(alternatePopupOrientation: …)` turns it into a single
column, and
`KeyBinding.alternatePopupOrientation` overrides that for one key:

```dart
LayeredKeyboard(
  controller: keyboard,
  behavior: const KeyboardBehavior(
    alternatePopupOrientation: AlternatePopupOrientation.vertical,
  ),
);
```

A vertical popup opens above the key with the first alternate nearest it, and
flips below when there is no room above. It stays inside the screen and keeps
selecting by physical position in right-to-left apps, like the horizontal one.

On a key with alternates, sliding down past the touch threshold previews the
first alternate on the key and in the press preview. Lifting types it, and
sliding back up cancels to the key. `KeyboardBehavior.enableAlternateSlide` is on
by default and turns it off. Backspace, spacebar, hold-tap and momentary layer
keys keep their own gestures. With Shift on, a single-character alternate is
uppercased, as in the popup.

`KeyboardLayer.showKeyHints` hides the corner hints of a whole layer, as the
symbol layers of `UsEnKeymap` do. A long press still opens the alternates there,
but a slide types nothing else, since no hint says what it would be. It hides
only generated hints: a legend the keymap prints always shows.

## Motion

Keys sink when pressed and spring back, also after a tap too short to see them
go down. During a slide down, the alternate follows the finger from the corner
to the middle of the key as the label drops away, and the press preview rolls
from one to the other. `KeyboardBehavior.enableKeyPressAnimation` turns the
motion of the keys off. With the system's reduced motion setting on, nothing
moves.

## Layouts

A layer's geometry is a `KeyboardLayout`: a tree of `RowNode`, `ColumnNode`,
`GridNode`, `ScrollNode` and `CanvasNode` containers with `KeySlot`,
`SensorSlot` and `Gap` leaves. `LayoutChild` sizes each child by `flex` or
fixed `units`.
`Keymap` holds the layouts, and a
layer shows one by `layoutId`; a layer without one uses the keymap's default
layout. `KeyboardLayer.rows` builds a layout for you. For anything rows cannot
express, write the tree:

```dart
const grid = KeyboardLayout(
  'grid',
  ColumnNode([
    LayoutChild.flex(
      RowNode([
        LayoutChild.flex(KeySlot('a'), 1),
        LayoutChild.flex(KeySlot('b'), 1),
      ]),
      1,
    ),
    LayoutChild.flex(
      GridNode(
        columns: 3,
        rows: 2,
        cells: [
          // One wide cell over two columns.
          GridCell(node: KeySlot('0'), column: 0, row: 0, columnSpan: 2),
          // A nested column down the last column.
          GridCell(
            node: ColumnNode([
              LayoutChild.flex(KeySlot('up'), 1),
              LayoutChild.flex(KeySlot('down'), 1),
            ]),
            column: 2,
            row: 0,
            rowSpan: 2,
          ),
          GridCell(node: KeySlot('1'), column: 0, row: 1),
          GridCell(node: KeySlot('.'), column: 1, row: 1),
        ],
      ),
      2,
    ),
  ]),
);

final keymap = Keymap(
  name: 'grid',
  defaultLayerName: 'default',
  layouts: [grid],
  layers: [
    KeyboardLayer(
      name: 'default',
      layoutId: 'grid',
      bindings: {
        'a': KeyBinding.character('a'),
        'b': KeyBinding.character('b'),
        '0': KeyBinding.character('0'),
        '1': KeyBinding.character('1'),
        '.': KeyBinding.character('.'),
        'up': KeyBinding(action: KeyboardAction.arrowUp(), label: '↑'),
        'down': KeyBinding(action: KeyboardAction.arrowDown(), label: '↓'),
      },
    ),
  ],
);
```

A slot without a binding is empty space. `Keymap.bodyUnits` is the
height of the tallest layout, in row units, pinned rows included.
`LayeredKeyboardInput` sizes its keyboard to it, so switching layers never
resizes. `KeyboardSizing.stretched(bodyUnits: …)` sets the least height
yourself: a layout with more rows never gets shorter keys, as the keyboard
grows for it and eases back after.

### Shaped keys

A `KeySlot` can carry an outline other than a rectangle. The shape is geometry,
so every layer that uses the layout shares it, and it decides how the key is
painted, where it is touched and where its popups anchor.

```dart
const faceButtons = KeyboardLayout(
  'gamepad',
  GridNode(
    columns: 3,
    rows: 3,
    cells: [
      GridCell(
        node: KeySlot('y', shape: KeyShape.ellipse()),
        column: 1,
        row: 0,
      ),
      GridCell(
        node: KeySlot('x', shape: KeyShape.ellipse()),
        column: 0,
        row: 1,
      ),
    ],
  ),
);
```

`KeyShape.roundedRectangle(radius: ...)` takes a fraction of the shorter side,
`KeyShape.ellipse()` fits the keycap, `KeyShape.stadium()` rounds the ends and
`KeyShape.custom(builder)` draws any path inside the keycap. Without a shape a
key is a plain rectangle.

`KeyShape.polygon(vertices)` draws any simple polygon — concave included, so
an L-shaped ISO Enter is a polygon — with each vertex a fraction of the cell
from (0, 0) to (1, 1), and `KeyShape.regularPolygon(sides: ..., rotation: ...)`
the regular polygon inscribed in the cell (a vertex at the top when the
rotation is 0). Polygon shapes space along their outline instead of insetting
a rectangle: the keycap is the whole cell, every edge moves inward by half the
key spacing (the units spacing in true-unit sizing), the corners are mitred
and rounded by the key corner radius, and two neighbours sharing an edge keep
exactly one key spacing between them. A custom shape can follow its outline
the same way with `CustomKeyShape.outline((cell, inset) => ...)` (also
`KeyShape.customOutline`), where the builder receives the cell and the inset.
`Tessellations.triangles`, `.hexagons` and `.rhombi` build canvases of
edge-to-edge polygon tiles to start from; give each tile a binding by its id
(`t:0:0` by default, or name them with `idOf`).

A plain rectangle keeps its whole cell tappable. For a shaped key,
`KeyboardBehavior.shapeHitPolicy` decides what a touch in the cell but outside
the outline does: `KeyShapeHitPolicy.nearest` (the default) gives it to the
nearest key, and `KeyShapeHitPolicy.none` drops it. `KeyboardLayer.rows` builds
rectangles only; use a layout tree for shapes.

### Pinned rows

Action rows can stay at the bottom while the key grid above them scrolls.
Pass `pinnedRowCount` to `KeyboardLayer.rows`, or `pinnedRoot` to a
`KeyboardLayout` you write yourself:

```dart
final mathLayers = Keymap(
  name: 'math',
  defaultLayerName: 'symbols',
  layers: [
    KeyboardLayer.rows('symbols', [
      [KeyBinding.character('1'), KeyBinding.character('2')],
      [KeyBinding.character('+'), KeyBinding.character('-')],
      // Stays at the bottom while the rows above scroll.
      [KeyBinding.backspace(), KeyBinding.enter()],
    ], pinnedRowCount: 1),
  ],
);
```

Give `LayeredKeyboard` a height smaller than the rows and the grid scrolls in
the space that is left, keeping its natural key height instead of shrinking.
The pinned rows share the layer's bindings, scaled theme, feedback, focus
order, press previews and alternates popups with the grid. A drag that scrolls
types nothing, and only the finger that scrolls gives up its press, at once:
its key stops looking pressed and a held layer pops without waiting for the
lift. A key held by another finger, in a pinned row or elsewhere in the grid,
keeps working. A tap, long press, key repeat and the spacebar trackpad still
work. A held key in the grid keeps working when the layer gains or loses pinned
rows, or the grid starts or stops scrolling. A key that moves between the grid
and the pinned rows stops repeating and does not tap, and is released when the finger lifts.

### Scrolling strips

A `ScrollNode` is a strip of keys that scrolls inside its own slot, on either
axis, anywhere in the tree. Two cases it is made for: the operator column of
Gboard's number pad, which scrolls vertically in a one-key-wide column, and a
row of symbols that pages sideways. Its keys are ordinary keys with `String`s,
so layers, transparent keys, `pressedBindings` and alternates work as everywhere
else.

```dart
const operators = ScrollNode(
  id: 'operators',
  axis: Axis.vertical,
  visibleUnits: 4,
  children: [
    KeySlot('plus'),
    KeySlot('minus'),
    KeySlot('times'),
    KeySlot('divide'),
    KeySlot('percent'),
  ],
);
```

The strip fills the slot the layout gives it and clips the rest. `visibleUnits`
sets the scale of the axis: exactly that many one-unit children fit the
viewport. A horizontal strip of ten in a full-width row therefore has keys as
wide as a plain ten-key row, and a vertical strip in a taller slot has taller
keys. Hidden keys do not make the keyboard taller: a vertical strip counts as
`visibleUnits` row units for intrinsic height. `shouldSnapToPages` settles a drag on
whole pages, a page being the visible length of the strip; with a fractional
`visibleUnits` a page ends in the middle of a key. Children of a strip may be
any node, including another strip.

The strip `id` keeps its scroll position across rebuilds and layer switches
while a strip with that id is shown, and forgets it when the strip goes away.

A drag along the strip's axis scrolls it and releases only that finger's press:
taps, long presses, key repeat and other fingers keep working, exactly as in
the scrolling grid. A drag across the axis is left to the key, such as the
spacebar trackpad. Inside the scrolling grid the strip wins a drag; when its
content fits, the grid takes the drag instead. Once the strip owns a drag it
keeps it to its edge, so the grid takes over on the next drag. With D-pad focus
enabled, focusing a key scrolls the strip to show it.

`KeyboardLayer.rows` has no strip item: a vertical strip cannot span rows
there. Write the tree for a strip.

### Free placement

A `CanvasNode` places its children freely on a canvas of its own units, for
layouts that do not sit on a grid: a gamepad with a D-pad cluster on one side
and face buttons on the other, a Steam-Deck-like layout, or a pointing stick
between letter keys. Each `CanvasChild` gets an x, y, width and height in
canvas units:

```dart
const gamepad = KeyboardLayout(
  'gamepad',
  CanvasNode(
    width: 8,
    height: 6,
    children: [
      CanvasChild(KeySlot('up'), x: 1, y: 1, width: 1, height: 1),
      CanvasChild(KeySlot('left'), x: 0, y: 2, width: 1, height: 1),
      CanvasChild(
        KeySlot('a', shape: KeyShape.ellipse()),
        x: 6,
        y: 2,
        width: 1,
        height: 1,
      ),
    ],
  ),
);
```

The canvas fills the slot its parent gives it. `CanvasFit.contain`, the
default, keeps the canvas aspect ratio and centres it in the slot, so circles
stay circles however the keyboard is sized; `CanvasFit.stretch` fills the slot
on both axes instead. A canvas is `height` row units tall for intrinsic height.

A child may turn: `rotation` is degrees clockwise on screen, about the
child's centre or about `pivot`, a point in canvas units, so a whole cluster
can share one pivot as KLE's `rx`/`ry` do. The child's `x`, `y`, `width` and
`height` describe it before the turn. A turned key behaves like a key turned
on the desk: it paints and presses turned, its slide, word swipe and trackpad
run along it, a sensor in a turned slot reads contacts in its own frame, and
its popups stay upright above its turned bounds. With `isLabelUpright`, the
label and hints counter-rotate so they read upright while the cap turns.
`CanvasNode.fitted(children, padding:)` sizes a canvas from its children's
turned bounds instead of taking `width` and `height` by hand.

Children may be any node, including rows, grids, scroll strips and shaped keys,
and they may overlap: later children paint on top and win a touch where they
overlap. Focus and screen reader order follow reading order, top to bottom and
then left to right, not list order. A child must lie inside the canvas, since
the canvas does not clip; `KeyboardLayout.validate` rejects one that does not,
along with non-finite sizes and a canvas without a positive size.

### Key groups

A `KeyGroupNode` puts several ordinary keys in one frame behind one plate:
an ABXY cluster on a round plate, a D-pad cut from one cross, an inverted-T
of arrows. Its members stay ordinary keys — each has its own id, shape and
binding on every layer, and works with behaviours, marks, select mode,
focus and semantics like any key. The group only adds the frame, the plate
and the touch rules; it never types anything by itself. The frame scales
uniformly to fit the group's cell and centres in it, and the group is its
frame height in row units tall, taking its share of a row or column like a
key of that size. A group placed by a `CanvasChild` turns as a whole.

```dart
final layout = KeyboardLayout(
  'gamepad',
  RowNode([
    LayoutChild.flex(KeyGroups.dPad(id: 'dpad'), 3),
    LayoutChild.flex(const Gap(), 1),
    LayoutChild.flex(
      KeyGroups.diamond(id: 'face', top: 'y', right: 'b', bottom: 'a', left: 'x'),
      3,
    ),
  ]),
);
```

The free form places members as `CanvasChild`ren in a `width` by `height`
frame. Its plate comes from `KeyGroupOutline`: `none`, a `plate(shape)`
grown by `padding`, the convex `hull` of the members' outlines, or the
`union` of their grown outlines — four arm keys make a cross. A partitioned
group instead cuts one shape into sector slices (`KeyGroupNode.partitioned`,
or the `KeyGroups.dPad` and `KeyGroups.cross` presets): each sector is a
key whose shape is the slice, inset by half the key spacing on every edge
so neighbours keep exactly one spacing, with an optional centre disc member
or dead hole. `KeyGroups.diamond` and `KeyGroups.invertedT` cover the
common clusters. A plate is paint only — it never takes a touch by itself,
never moves a key, and a floating sensor cuts it like a keycap. Plates are
themed by `KeyboardTheme.keyGroup` and can be overridden per group with
`plateStyle`. A touch on a free-form plate goes to its nearest member; a
partitioned group resolves a touch by angle and radius, centre included.

The group's `touch` rule decides what a held touch does next. With
`independent` (the free-form default) each member is touched only where it
lies. With `roll`, a touch that moves onto another member ends the first
press — as a normal release, so a key that acts on release still does —
and starts the second, resolving members by angle from the group's centre
so the gaps between them never drop the touch; leaving the plate keeps
the last member pressed until the touch lifts, and coming back rolls
again. With `chord`, a touch in a band of `chordAngle` degrees (30 by
default) centred on the boundary between two neighbours presses both, so
a four-key D-pad gives eight directions; the centre member is never part
of a chord. Inside roll and chord groups the alternates popup, the slide
down to an alternate, the spacebar trackpad and the Backspace word swipe
are off — a slide there means "move to the next member" — while long
press still repeats and behaviours still hear every press and release.
The group is one focus traversal group: directional focus enters at the
nearest member, moves between members by direction and leaves at the
edge, and tab order inside it is declaration order. In select mode a tap
selects a member (`KeySelection.groupId` names its group) and a long
press calls `onGroupSelected` with the whole group; `KeyMarks` accept a
group id and paint on the plate, under the members.

| Use | When |
|---|---|
| `KeyGroups.dPad` | The directions are **keys**: arrows, game buttons, anything bound per layer, selected in an editor or given a behaviour |
| `DPadSensor` | The output is **one hat value** for the emulated gamepad, with the sensor's exact 8-way composition and repeat |

Members bound to the emulated gamepad's D-pad buttons still give a hat
through the devices package's composition; the table says which one to
prefer, it does not forbid the other.

### Sensor slots

A `SensorSlot` is a non-key touch area placed by the layout, such as a
touchpad on a remote control. It takes a cell like a key and may carry a
`KeyShape`. The keymap's `sensors` say by id what is there, and each layer's
`sensorBindings` what it does:

```dart
const remoteLayout = KeyboardLayout(
  'remote',
  RowNode([
    LayoutChild.flex(KeySlot('back'), 1),
    LayoutChild.flex(SensorSlot('pad'), 3),
  ]),
);

final remote = Keymap(
  name: 'remote',
  defaultLayerName: 'remote',
  layouts: const [remoteLayout],
  sensors: const {'pad': TouchpadSensor(semanticLabel: 'Touch pad')},
  layers: [
    KeyboardLayer(
      name: 'remote',
      layoutId: 'remote',
      bindings: {'back': KeyBinding.backspace()},
      sensorBindings: const {'pad': TouchpadBinding()},
    ),
  ],
);
```

A pointer that lands on a sensor belongs to it: it never types a key, even
when it slides over one, and a second finger on the same sensor joins the
same sequence. A sensor slot without a sensor is inert. Sensors are
pointer-only: they take no focus, are skipped by D-pad traversal and never
take focus from the text field. Sensor ids must be unique, must not equal a
key id, and a sensor cannot sit inside a scroll strip, whose scrolling would
compete with its drag; `KeyboardLayout.validate` rejects it.

The sensors, what they can do and the devices they drive are described in
[Emulated devices and sensors](#emulated-devices-and-sensors).

Set `isKeySized` on a slot among keys: the sensor is then drawn with the keys'
gap and corners around it, and touches in the gap still reach it. In
`KeyboardLayer.rows`, `RowSensor` does this:

```dart
KeyboardLayer.rows(
  'letters',
  [
    [KeyBinding.character('g'), const RowSensor('stick'), KeyBinding.character('h')],
  ],
  sensorBindings: const {'stick': DirectionBinding.arrows()},
)
```

### Sensors between keys

A `FloatingSensor` sits on the corner or edge its keys share. The keys keep
their places and their touch areas around it; only the keycaps lose a bite:

```dart
const stick = FloatingSensor(
  'stick',
  between: ['g', 'h', 'v', 'b'],
);
```

It works for any keys of any layout, also staggered rows, keys of different
sizes and keys placed freely on a canvas. To add one to a finished keymap,
yours or a built-in one:

```dart
final keymap = myKeymap.withFloatingSensor(
  stick,
  const PointingStickSensor(),
  binding: const DirectionBinding.arrows(),
  layerName: 'letters', // the default layer when left out
);
```

It binds the sensor on every layer that shows the same layout.

A key is named by its slot id, its own id or the character it types. In a
layout of your own you can also pass it in `KeyboardLayout.floatingSensors`,
which knows slot ids only, or to `KeyboardLayer.rows`, and give its id a sensor
like a sensor slot's. `size` is its diameter as a fraction of the smallest of
those keys. A hint whose corner is cut moves to the other top corner, or to the
middle when both are cut.

`UsEnKeymap.build(pointingStick: PointingStickPlacement.ghvb)` is the US
English keymap with a [pointing stick](#pointing-stick) placed this way
between G, H, V and B, as on a ThinkPad.
`build(pointingStick: PointingStickPlacement.fgcv)` puts it one key
further left, `PointingStickPlacement.gv` on the edge between G and V,
and `pointingStickSize` goes from 0.5 to 0.9 of a key. A touch that
starts on the stick never types a letter.

`UsEnKeymap.build(pointingStick: PointingStickPlacement.key)` gives the stick a key of its own between G
and H instead, as large as the letters.

## Toolbar

`KeyboardToolbar` is one strip above the keys, with layout tabs on one side and
buttons on the other.

```dart
LayeredKeyboard(
  controller: keyboard,
  // Shorter keymaps keep this height, and taller ones grow.
  sizing: const KeyboardSizing.stretched(bodyUnits: 4),
  toolbar: ValueListenableBuilder<UndoHistoryValue>(
    valueListenable: undoController,
    builder: (context, history, _) => KeyboardToolbar(
      tabs: [
        KeyboardToolbarTab.keymap(UsEnKeymap.standard, label: 'ABC'),
        KeyboardToolbarTab.keymap(
          DigitPadKeymap.standard,
          icon: KeyboardIcons.calculator,
          semanticLabel: 'Digits',
        ),
      ],
      items: [
        KeyboardToolbarItem(
          semanticLabel: 'Undo',
          icon: KeyboardIcons.undo,
          action: const KeyboardAction.undo(),
          isEnabled: history.canUndo,
        ),
        KeyboardToolbarItem(
          semanticLabel: 'Voice input',
          icon: KeyboardIcons.mic,
          isProminent: true,
          isSelected: isListening,
          onPressed: toggleVoiceInput,
        ),
      ],
    ),
  ),
);
```

A button has either an `action`, which reaches `onKeyEvent` like a key, or an
`onPressed` callback. For undo and redo, give the same `UndoHistoryController`
to the text field and to its `TextEditingControllerTarget(undoController: ...)`.
Speech recognition is up to your app.

The fill of a button says what it is:

| Button | At rest | Selected |
| --- | --- | --- |
| Ordinary, such as undo, redo or clipboard | no fill | light tint of the accent color |
| Prominent, such as back or voice input | round fill in the color of action keys | accent color |

Icons are round and labels are pills. Give `isProminent` to one item at most: a
fill only stands out while the buttons beside it have none. Without tabs, the
leading, middle and trailing buttons share the width evenly between them.

The toolbar and the suggestion strip are both `KeyboardToolbar.defaultHeight`
tall, and the buttons of a panel's header are in the same place, so one takes
the place of another without a jump. The header adds the gap below its buttons
that the keys would have. Buttons have the same gap to the keys as to the edge
above them, and the outer ones line up with the outer keys.

## Footer

Phones have a strip below the keys to close the keyboard and to change to
another one. `KeyboardFooter` is that strip, and `forPlatform` places its
buttons as the platform does:

| Platform | Left | Right |
| --- | --- | --- |
| Android | close | change keyboard |
| iOS | change keyboard | close |
| Desktop | no footer | no footer |

```dart
LayeredKeyboard(
  controller: keyboard,
  footer: KeyboardFooter.forPlatform(
    defaultTargetPlatform,
    onSwitchKeyboard: useDeviceKeyboard,
  ),
)
```

`LayeredKeyboardInput` shows it on its default keyboard. Elsewhere, hide your
keyboard when `KeyboardAction.dismissKeyboard()` arrives in `onKeyEvent`. For other
buttons, give `KeyboardFooter` your own `leading` and `trailing` items.

The buttons sit beside the home indicator only where the app draws behind it.
Android does so from version 15 on; before that, call
`SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge)` and give the
navigation bar a transparent color, as the example app does.

## Suggestions

A `SuggestionProvider` supplies word suggestions. While a word is being typed
and there are candidates, a `SuggestionStrip` takes the toolbar's place; when
the word ends or there is nothing to suggest, the toolbar comes back. The strip
is a nested bar of its own with a back button like a panel header's: Back
dismisses the current word's suggestions until the word changes, and every
candidate is reachable by scrolling sideways. There is no centre pill by
default; set `KeyboardSuggestionTheme.emphasisBackgroundColor` to give the
current word one.

```dart
class MyProvider implements SuggestionProvider {
  @override
  Future<List<Suggestion>> suggest(
    SuggestionQuery query,
    SuggestionCancellation cancel,
  ) async {
    final words = await dictionary.lookup(query.word, locale: query.locale);
    // The text may have changed while the lookup ran.
    cancel.throwIfCancelled();
    return [for (final word in words) Suggestion(word)];
  }

  @override
  void learn(String committed) => dictionary.add(committed);
}

LayeredKeyboard(
  controller: keyboard,
  suggestionProvider: MyProvider(),
  // Under LayeredKeyboardInput this is the focused field, passed for you.
  suggestionTarget: TextEditingControllerTarget(textController),
);
```

The query carries the composing word (or the word before the cursor), the text
before the cursor, capped at `SuggestionQuery.maxTextBeforeCursorLength`, and
the locale when known. Every new word cancels the previous query, and a result
that arrives late is dropped, so a slow provider never types into the wrong
place. A provider that throws is reported to `FlutterError` and does not break
typing.

Picking a suggestion replaces the word through the `TextTarget`, so a field's
formatters and callbacks run, adds a trailing space and calls `learn`. Under
`LayeredKeyboardInput` the target is the focused field's `TextInputClient`
target, which is what the app-wide keyboard uses. A host with its own
attached target passes a target over its text controller, as above; there
the controller's listeners run, but formatters only run when the field applies
them.

Suggestions are gated by `allowsSuggestions`: never queried, shown or
learned for obscured fields, when the field forbids learning
(`enableIMEPersonalizedLearning: false`), or for non-prose input types
such as email, URL, number, phone, date/time, twitter, visible password,
name and street address — `allowsSuggestions` states the full rule.

The strip follows `KeyboardTheme`: set `KeyboardSuggestionTheme` on the theme,
or with `KeyboardTheme.effectiveSuggestion` for the resolved defaults. There is
no built-in engine or dictionary yet; that is a later companion package.

## Private mode

Private mode keeps what is typed out of learning and recents. Turn the user's
switch on with `isPrivateModeOn`; `isPrivate` also reads the focused field, and
is true when either part is on:

```dart
keyboard.isPrivateModeOn = true;

KeyboardToolbar(
  items: [KeyboardToolbarItem.privateMode(keyboard)],
);
```

A field asks for it with `LayeredKeyboardInputOptions(isPrivate: true, ...)`.
Obscured fields, fields that forbid learning
(`enableIMEPersonalizedLearning: false`) and a password field whose text the
user shows are private too, and moving to an ordinary field clears that part.

While private, suggestions still appear, but `learn` is never called for a
pick; the emoji panels still insert, but record no recent and write nothing to
a `KeyboardDataStore`; and cut or copy puts nothing in the clipboard panel,
which says so in one line while earlier entries stay usable. Recents and
stored data from before stay as they are.
The toolbar item is selected while private and disabled when the field, not
the user, asked for it. Buttons that belong at the far left of the toolbar
go in `leadingItems`, before the tabs, where a panel's close button will be
when it replaces the toolbar; `items` stay at the trailing edge.

The package does not save the switch. An app that wants it kept between runs
saves `isPrivateModeOn` itself and sets it again at startup.

## Panels

A panel is a widget shown in the key area: an emoji picker, a GIF or sticker
browser, a symbol grid. Panels are not layers, so layer rules do not apply to
them, and they do not change the active layer. Declare them by id on
`LayeredKeyboard.panels` and open one from a key or a toolbar item with
`KeyboardAction.openPanel(id)`:

```dart
LayeredKeyboard(
  controller: keyboard,
  panels: {
    'symbols': KeyboardPanel(
      semanticLabel: 'Symbols',
      builder: (context, panel) => SymbolsGrid(panel: panel),
    ),
  },
  toolbar: KeyboardToolbar(
    items: [
      KeyboardToolbarItem(
        semanticLabel: 'Symbols',
        label: '±',
        action: const KeyboardAction.openPanel('symbols'),
      ),
    ],
  ),
);
```

The controller keeps the stack (`controller.panels`). `panels.open(id)`
pushes, also from your own code, `panels.close()` pops one and
`panels.closeAll()` clears it; `panels.stack` and `panels.topPanelId`
read it. Opening the panel already on top does nothing. Assigning
another keymap closes every panel, since the new keymap may not have what the
panel was built for. `KeyboardAction.closePanel()` closes the top one, and back
closes it before the keyboard.

The panel takes the key area below the toolbar. `KeyboardPanel.showToolbar`
says whether the toolbar stays; without it the panel takes the toolbar's
room too. A panel taller than the key area grows the keyboard upwards as
it opens, and shrinks it back as it closes. `KeyboardPanel.keyLayerName`
shows a key layer below the panel, such as the letters while searching:

```dart
KeyboardPanel(
  keyLayerName: 'default',
  builder: (context, panel) => SearchGrid(panel: panel),
)
```

`KeyboardPanelHeader` is a top strip that matches the toolbar, with a back
button and a title or widgets of your own. The back button's icon is
`backIcon`, arrow back by default; a panel with a mode of its own puts a
close icon there while the mode is on. `KeyboardBarButton` is the toolbar's
button, for use in a header:

```dart
KeyboardPanel(
  showToolbar: false,
  builder: (context, panel) => Column(
    children: [
      KeyboardPanelHeader(
        onBack: panel.close,
        title: 'Clipboard',
        children: [
          KeyboardBarButton(
            icon: KeyboardIcons.close,
            semanticLabel: 'Clear clipboard',
            onPressed: clearClipboard,
          ),
        ],
      ),
      Expanded(child: ClipboardList(panel: panel)),
    ],
  ),
)
```

The built-in panels — emoji with its search, clipboard, text editing, menu,
language and appearance — live in the companion package
`flutter_layered_keyboard_panels`. Register the ones you want from there,
kept out of `build` so their controllers outlive one keyboard, and open
them with the ids in `KeyboardPanelIds`:

```dart
import 'package:flutter_layered_keyboard_panels/flutter_layered_keyboard_panels.dart';

final clipboard = ClipboardPanelController(store: myStore);
final panels = {
  ...EmojiPanel.panels(controller: EmojiPanelController(store: myStore)),
  ...ClipboardPanel.panels(controller: clipboard),
  ...TextEditingPanel.panels(),
  ...MenuPanel.panels(),
};

LayeredKeyboardInput(
  clipboardHistory: clipboard,
  panels: panels,
  child: child,
);
```

The emoji key beside the spacebar is `UsEnKeymap.build(hasEmojiKey: true)` (the
default
keymap has none); it opens `KeyboardPanelIds.emoji`. A long press of the
spacebar opens the language panel the same way, when it is registered. The
panels package's README covers each panel, its controller and its store.
A package that ships its own panels builds them from
`package:flutter_layered_keyboard/panel_kit.dart` — the bar, the key motion
and the stored-list sync — never from internal members.

### Cut, copy and paste

`KeyboardAction.cut()`, `copy()` and `paste()` work in the fields of
`LayeredKeyboardInput` and through `attachTarget` for every
`TextTarget`. Cut and copy need a selection and never work in an obscured
field, also while its text is shown; paste goes through the field's
formatters. In device output the three are Ctrl+X, Ctrl+C and Ctrl+V
chords. Cut, copy and paste still use the system clipboard on their own.

Give the input or the composer a `clipboardHistory` — the panels package's
`ClipboardPanelController` is the built-in one — and what the keyboard cuts
or copies is kept there too, unless typing is private; the core only ever
adds to the `ClipboardHistory` it is given. Only that is kept: the system
clipboard is read only when the user pastes, never on its own, because iOS
asks the user and Android shows a message on every read. An attached target
takes the same `clipboardHistory:` on its composer, and privacy comes from
the keyboard's own `isPrivate`. While private, the
clipboard panel says so in one line; entries from before stay usable.

### Typing into a panel

By default keys still type into the focused field while a panel is open. A
panel with its own text, such as a search box, takes them instead with
`KeyboardPanelContext.redirectTextTo`:

```dart
class SearchGrid extends StatefulWidget {
  const SearchGrid({super.key, required this.panel});

  final KeyboardPanelContext panel;

  @override
  State<SearchGrid> createState() => _SearchGridState();
}

class _SearchGridState extends State<SearchGrid> {
  final TextEditingController _search = TextEditingController();
  late final TextEditingControllerTarget _target =
      TextEditingControllerTarget(_search);

  @override
  void initState() {
    super.initState();
    widget.panel.redirectTextTo(_target);
  }

  @override
  void dispose() {
    widget.panel.redirectTextTo(null);
    _target.dispose();
    _search.dispose();
    super.dispose();
  }
  // Build the search display from _search, not a focusable TextField: the
  // focused field must keep focus and its text input connection.
}
```

Keys, including those of `keyLayerName`, then edit the panel's target through
the composer, while the field keeps focus and its text input connection.
Closing or replacing the panel clears the redirect. The panel owns the target
and disposes it after clearing the redirect. Enter calls the target's
`performAction` instead of typing a line break.

## Themes

```dart
final fromSeed = KeyboardTheme.fromSeed(
  seedColor: const Color(0xFF6750A4),
  brightness: Brightness.dark,
);

final adjusted = KeyboardTheme.materialLight.copyWith(
  keyHeight: 48,
  keycap: const FlatKeycap(shadow: KeyShadowStyle.none),
);
```

`KeyboardTheme` has `materialLight`, `materialDark`, `iosLight`, `iosDark`,
`windowsLight`, `windowsDark` and `forPlatform`, which a keyboard without a
theme uses: the iOS and Windows themes on their platforms and the Material
ones elsewhere. The Material themes carry Gboard's colors and spacing.

One switch gives the physical look: `KeyboardTheme.physical(brightness: ...)`
starts from the Material preset for that brightness and sets printed legends
in a stacked layout, sculpted keycaps and a case that hugs the keys. Pass
`base`, `legendLayout`, `keycap` or `caseTheme` to replace one part of it.

To match your app, build a Material theme from its colors with
`KeyboardTheme.fromMaterialColors(colors, brightness: ...)`, where `colors` is a
`KeyboardMaterialColors` filled from the host app's `ColorScheme` roles, or
generate one from a single seed with `KeyboardTheme.fromSeed(seed)`
(also available as `KeyboardTheme.fromSeed`): different seeds give different
themes. `KeyboardTheme.fromPalette` takes your own surface and accent
colors. Beyond colors, a theme carries the shapes (border radius per
key role, spacing, key height and padding), the keycap
(`keycap`, a `KeycapStyle`: `KeycapStyle.flat()` by default, which
holds the `elevation`, `shadow` and `shadowColor` of the phone
keyboard's cap, or `KeycapStyle.sculpted()` for a physical one), the
fonts (key
and legend text styles), and sub-themes for popups (colors, radius,
blur, gap, and item size/padding/margin), focus, sensors and
suggestions. Hosts add their own tokens with `KeyboardThemeExtension`
and `KeyboardTheme.extensions` (see
[Extending the keyboard](#extending-the-keyboard)). Motion is themed
too: `KeyboardMotionTheme` holds the
durations for key press and release, the slide-down label, panel
open/close, the key-area resize, popup entrances, bar color changes
and the suggestion swap, each falling back to its built-in value
when unset — so a preset keeps today’s feel until a host slows or
snappies part of it. The slide-to-alternate distance is a keyboard
parameter (`alternateSlideThreshold`, before scaling), like
`longPressDuration`.

The cap is a style: `KeycapStyle.flat()` keeps the phone keyboard's look,
and `KeycapStyle.sculpted()` draws a physical keycap — a rim lit from one
side, a top face set into it towards the back, and a face that sinks as the
key is pressed. Set it on the theme or on one key with `KeyStyle.keycap`;
`KeyStyle.isHoming` adds a homing bump to any style, and `CustomKeycap` is
the escape hatch for a cap of your own.

The appearance panel — in `flutter_layered_keyboard_panels`, opened by the
menu's **Appearance** item — offers themes, icon packs, emoji fonts and key
fonts as tabs, applying the tapped choice through your callback; a tab
with no callback is disabled. One key can differ from the rest with
`KeyBinding.style`, or
with `LayeredKeyboardKey.theme` when you build the key yourself; both are
scaled to the keyboard width the way the keyboard theme is.

### The board and its case

Everything behind the keys is `KeyboardTheme.board`, a
`KeyboardBoardTheme`:

```dart
final themed = KeyboardTheme.materialLight.copyWith(
  board: KeyboardBoardTheme(
    backgroundColor: const Color(0xFF0D0F12),
    padding: const EdgeInsets.all(8),
    caseTheme: KeyboardCaseTheme.physical(
      brightness: Brightness.dark,
    ),
  ),
);
```

`backgroundColor` is what shows outside the case (the old
`KeyboardTheme.backgroundColor`), `outerBackgroundColor` fills the strip
past a stretched keyboard's `maxWidth`, and `padding` is the inset around
the rows (the old `keyboardPadding`).

`caseTheme`, a `KeyboardCaseTheme`, draws a case around the key area
only: the toolbar, suggestion strip, panels and footer stay outside it.
It takes a `decoration` (any `Decoration`: colour, gradient, image,
border, shadow), a `padding` between its edge and the keys, an optional
`plate` decoration right under the keys, and a `fit`:

- `KeyboardCaseFit.keys` hugs the keys and their padding, so the board's
  background shows beside it. It is the default of `KeymapView`.
- `KeyboardCaseFit.width` fills the available width, with the keys
  centred and at least the padding around them. It is the default of
  `LayeredKeyboard`.

A null `fit` takes the widget's default. The case sizes to the keymap's
largest layout, so switching layers does not resize it. In true units,
scale mode shrinks the unit to fit the case's padding, while scroll mode
keeps the unit and scrolls the case and keys together. `KeymapView` also
starts with a transparent board when no theme is given, so it sits on the
page; pass a theme to keep its background.

`KeyboardCaseTheme.physical()` is a ready-made case for physical
keyboards, in light or dark, that goes well with
`KeycapStyle.sculpted()`.

## Emulated devices and sensors

Device keys and sensors drive a `DeviceOutput`: the one interface between this
package and whatever stands in for the hardware on the other side. This
package keeps the device vocabulary — the device actions, `MouseButton`,
`GamepadButton`, `ConsumerKeys`, `SystemKeys` and their kin, `KeyboardLeds`,
`TargetKeyboardLayout` — and the sensors. The stateful device models live in
[`flutter_layered_keyboard_devices`](https://pub.dev/packages/flutter_layered_keyboard_devices):
a keyboard, a mouse, a gamepad and a touchpad modelled as real hardware.

### Device output

Pass an output to the controller, and read what it has and which target
layout it types into from its capability getters:

```dart
import 'package:flutter_layered_keyboard_devices/flutter_layered_keyboard_devices.dart';

final devices = EmulatedDevices(
  mouse: const EmulatedMouseConfig(buttons: 5),
  gamepad: const EmulatedGamepadConfig(),
  touchpad: const EmulatedTouchpadConfig(widthMm: 100, heightMm: 65),
);
final keyboard = LayeredKeyboardController(
  keymap: myKeymap,
  deviceOutput: devices.attach(), // output defaults to KeyboardOutput.emulatedDevices
);
```

Every controller or standalone control gets its own attached source, so
detaching one does not disturb the other. Read a snapshot from
`devices.keyboard.state`, `devices.mouse!.state`, `devices.gamepad!.state` and
`devices.touchpad!.state`, or listen to every edge with
`devices.addEventListener`; see the devices package's README for the models.
A controller releases what it holds on the output when it is disposed, and the
keyboard releases everything when the app pauses, goes inactive or hidden.

`ConsumerKeys` and `SystemKeys` name HID usages that Flutter puts on the
Keyboard page, such as volume and power, and `emulatedKeyLabel` gives a key a
label and a spoken name in release builds, where `debugName` is null.

### Where actions go

`KeyboardOutput` decides where text-capable actions go: `textInput` (the
default without an output) to the text path, `emulatedDevices` (the default
with one) to the output as physical keys, and `both` to both: text on taps and
repeats, devices on presses and releases. Explicit device actions always go to
the output. A `LayeredKeyboardInput` in `emulatedDevices` output leaves its
text field alone, because the keys belong to another computer; `both` types in
the field too.

### Typing on the target: characters and text

A keyboard reports key positions, not characters, so the controllers turn a
character into the keys that type it only when they know the target's layout:

```dart
final devices = EmulatedDevices(
  keyboard: const EmulatedKeyboardConfig(
    targetLayout: TargetKeyboardLayout.us, // the one layout built in
  ),
);
final keyboard = LayeredKeyboardController(
  keymap: myKeymap,
  deviceOutput: devices.attach(),
);
```

With a layout, `character` keys and `MacroAction` text type on the target, one
character at a time, with Shift around a character that needs it. A `.` is the
period key, `!` is Shift and `1`, `A` is Shift and `A`, and `hi!` types three
characters in turn. Implement `TargetKeyboardLayout` for another layout; anything
that needs more than Shift, such as AltGr for `€`, is a character the layout
cannot type yet.

- A character the layout cannot type drops that key, with a debug warning. A
  macro with one such character sends nothing at all, so the target never sees
  half of it.
- Case is the target's: hold Shift for capitals. A Shift tap latches on the
  on-screen keyboard too, since it holds no target key by the time the next
  character goes out. Caps Lock never adds Shift, because the target already
  flips the letter; with `both`, locking it by the Shift key locks the target
  too.
  A macro types exactly what it says.
- A character key types when it is lifted, like the text key it is, so it keeps
  its press preview, alternates and slide. Nothing goes to the target while
  the finger is down, so a press cannot type twice or make the target repeat.

### Device keys

Use the device actions for keys that are real inputs:

```dart
// In a keymap:
KeyBinding(action: KeyboardAction.deviceKey(PhysicalKeyboardKey.keyW), label: 'W'),
KeyBinding(action: KeyboardAction.mouseButton(MouseButton.left), label: 'L'),
KeyBinding(action: KeyboardAction.gamepadButton(GamepadButton.south), label: 'A'),
KeyBinding(
  action: KeyboardAction.deviceKeyChord([
    PhysicalKeyboardKey.controlLeft,
    PhysicalKeyboardKey.keyC,
  ]),
  label: 'Ctrl+C',
),
```

- Structural keys map to real keys in device output: enter, backspace, tab,
  space, the arrows, home, end, page up and down, Caps Lock, Shift and the
  modifiers. Select all, undo and redo become Ctrl chords, which assumes a
  Windows or Linux target.
- In device output, character keys have no meaning until the output's
  `targetLayout` says what layout the target is set to; see
  [Typing on the target](#typing-on-the-target-characters-and-text). Layers and
  panels still work, since they act on the keyboard.
- A device key stays pressed while the finger is down, even when it slides off
  the key, and releases once on lift. There is no repeat, long press or press
  preview. Each press records what it sent, so the release is exact across
  layer, Shift and output changes.
- Target Caps Lock LEDs drive the indicators: read `controller.isCapsLockShown`
  instead of `isCapsLocked` for display. Pausing the app releases everything
  held.

### Sensors

A sensor is a control that is not a key: a touchpad, a stick, a wheel, a knob.
As with the encoders of a ZMK keyboard, installing one and giving it a job are
two things. `Keymap.sensors` lists the hardware by sensor id, and each
layer says in `sensorBindings` what it does there:

```dart
const volume = StepBinding(
  increase: KeyboardAction.deviceKey(ConsumerKeys.volumeUp),
  decrease: KeyboardAction.deviceKey(ConsumerKeys.volumeDown),
);
const tracks = StepBinding(
  increase: KeyboardAction.deviceKey(ConsumerKeys.scanNext),
  decrease: KeyboardAction.deviceKey(ConsumerKeys.scanPrevious),
);

final keymap = Keymap(
  name: 'media',
  defaultLayerName: 'base',
  layouts: const [mediaLayout],
  sensors: const {
    'dial': RotaryEncoderSensor(pressKeyId: 'dialPress'),
  },
  layers: const [
    KeyboardLayer(
      name: 'base',
      layoutId: 'media',
      bindings: {
        'dialPress': KeyBinding(
          action: KeyboardAction.holdTap(
            tap: KeyboardAction.deviceKey(ConsumerKeys.mute),
            hold: KeyboardAction.layerMomentary('fn'),
          ),
        ),
      },
      sensorBindings: {'dial': volume},
    ),
    KeyboardLayer(
      name: 'fn',
      layoutId: 'media',
      bindings: {},
      sensorBindings: {'dial': tracks},
    ),
  ],
);
```

Here turning the dial changes the volume and a tap on it mutes. Turning it while
it is pressed down changes the track, since its press is a key that can switch
layers like any other.

| Sensor | Bindings |
| --- | --- |
| `TouchpadSensor` | `TouchpadBinding` |
| `JoystickSensor` | `DirectionBinding`, `MotionBinding.leftStick`, `.rightStick`, `.axes`, `.mouse`, `.scroll` |
| `PointingStickSensor` | `DirectionBinding`, `MotionBinding.mouse`, `.scroll` |
| `DPadSensor` | `DirectionBinding` |
| `TriggerSensor` | `MotionBinding.leftTrigger`, `.rightTrigger`, `.axis` |
| `WheelSensor`, `RotaryEncoderSensor` | `StepBinding`, `MotionBinding.scroll` |
| `KnobSensor`, `SliderSensor` | `MotionBinding.axis`, and `StepBinding` with `steps` |
| `RadialMenuSensor` | `RadialMenuBinding` |

A keymap rejects any other pair when it is validated.

**Layers.** A sensor that a layer leaves out does what the next active layer
below says. A `TouchpadBinding` and a `DirectionBinding` do so for each gesture
and direction, so a layer can change one swipe and keep the rest of the
touchpad. `KeyboardAction.noop()` switches off one gesture or direction, and
`SensorBinding.none()` the whole sensor. Keys differ: a key that a layer leaves
out is blank, so repeat it there or bind `KeyBinding.transparent`. A layer that
replaces the base layer, with `KeyboardAction.layerTo` or `switchLayer`, has
nothing below it.

**Held touches.** Every detent and gesture does what the layer says at that
moment, so a held Fn key can come and go during a turn. A direction or a button
that is held ends with what it began with, and so does a stick, a trigger, a knob
or an open menu, which would jump otherwise.

**Presses.** An encoder, a joystick, a pointing stick, a D-pad and a trigger take
a `pressKey`: the id of a key that layers bind in `bindings` like any other, and
that has no slot in the layout. A tap presses a stick or an encoder, the centre a
D-pad, and the `pressThreshold` a trigger. Resting a finger on an encoder holds
its key down, so it can turn while pressed. In `KeyboardLayer.rows`, bind it in
`pressBindings`.

`controller.sensorBinding(id)` tells what a sensor does now. A `label` on the
sensor or on the binding is drawn on the control, the binding's first.

A binding's output must have its device: a gamepad stick, trigger or hat needs a
gamepad, an auxiliary axis must be declared on the output's gamepad, and the
pointer and the wheel need a mouse, with a horizontal wheel for a horizontal
`WheelSensor`. The controller checks this when it is created and when its keymap
changes.

#### Touchpad

`TouchpadSensor` describes the pad, and `TouchpadBinding` what its gestures do:

```dart
sensors: const {
  'pad': TouchpadSensor(
    scrolling: TouchpadScrolling(isNaturalScrolling: true),
    clickpadZone: ClickpadZone(),
  ),
},
// On the base layer:
sensorBindings: const {'pad': TouchpadBinding.macos},
// On the Fn layer, where only these two swipes change:
sensorBindings: const {
  'pad': TouchpadBinding(
    threeFingerLeft: KeyboardAction.deviceKey(ConsumerKeys.scanPrevious),
    threeFingerRight: KeyboardAction.deviceKey(ConsumerKeys.scanNext),
  ),
},
```

One finger moves the pointer, one, two and three fingers tap left, right and
middle, and two fingers scroll. On the sensor, `sensitivity`, `acceleration`,
`tapTimeout`, `tapSlop`, `landingGrace`, `enableTapAndDrag` and `enableDragLock`
tune it, `edgeScrolling` adds one-finger edge scrolling, and
`enableThreeFingerDrag` drags with the left button held instead of swiping.

Fingers do one thing at a time, whichever they start with, until one lifts:

| Gesture | `TouchpadBinding` | Default |
| --- | --- | --- |
| Move one finger | `motion`, `speed` | the pointer |
| Tap | `tapButtons` | left, right and middle |
| Pinch with two fingers | `zoom` | Ctrl and the wheel |
| Turn two fingers | `rotateClockwise`, `rotateCounterclockwise` | nothing |
| Double tap with two fingers | `twoFingerDoubleTap` | two right clicks |
| Two fingers sideways | `twoFingerLeft`, `twoFingerRight` | scroll |
| Two fingers in from the right edge | `rightEdgeSwipe` | scroll |
| Swipe with three or four fingers | `threeFingerUp`, `fourFingerLeft`, … | nothing |
| Four fingers together or apart | `fourFingerPinch`, `fourFingerSpread` | nothing |
| Tap with four fingers | `fourFingerTap` | nothing |

"Left" means that the fingers moved left. `TouchpadBinding.windows`, `.macos` and
`.gnome` set the shortcuts each system has by default. `TouchpadZoom.actions`
zooms with shortcuts instead of the wheel.

`TouchpadMotion.scroll` makes one finger scroll too, and
`TouchpadMotion.multiTouch` feeds the contacts to an emulated touchpad and leaves
the gestures to the target. That one needs an output with a touchpad, the others
one with a mouse; the devices package models both.

A mouse and a keyboard cannot send a pinch or a turn as such, so they arrive as
wheel detents and shortcuts. To move your own content with the fingers, listen
to the gestures:

```dart
controller.addSensorEventListener((event) {
  if (event case TouchpadGestureEvent(
    kind: TouchpadGestureKind.pinch,
    :final scale,
  )) {
    zoomTo(scale);
  }
});
```

Pinches, turns and swipes report `start`, `update` and then `end` or `cancel`,
also when the gesture has no action. On a phone the system may take three and
four finger gestures for itself, such as a screenshot swipe.

#### Joystick

A joystick shapes a vector from its centre:

```dart
sensors: const {
  'stick': JoystickSensor(
    response: StickResponse(deadZone: 0.2, outerDeadZone: 0.95),
    pressKeyId: 'l3',
  ),
},
sensorBindings: const {'stick': MotionBinding.leftStick()},
```

`StickResponse` removes the dead zone before rescaling, so the vector rises
from zero at its edge, and clamps the result to the unit circle.
`origin: StickOrigin.floating` puts the centre at the finger's down point, and
`isSelfCentering: false` keeps the value where the finger left it, as a
throttle does.

The vector drives a gamepad stick, auxiliary axes with `MotionBinding.axes`, or
the pointer and the wheel at a speed that grows with the lean.
`DirectionBinding.arrows()`, `.wasd()` and `.hat()`, or one with actions of your
own, turn it into 4 or 8 `directions`, which are held in device output and
repeated in text output.

#### Pointing stick

`PointingStickSensor` is a small stick meant to sit between keys, like a
ThinkPad's:

```dart
sensors: const {
  'stick': PointingStickSensor(
    curve: PointingStickCurve.standard,
    middleButton: MiddleButtonScrolling.onDevice,
    pressKeyId: 'stickPress',
  ),
},
sensorBindings: const {'stick': MotionBinding.mouse()},
```

`MotionBinding.mouse()` moves the pointer with a TrackPoint-like
transfer curve: the finger's displacement from its down point is the force,
`PointingStickCurve` maps it to a speed in logical pixels per second, and the
motion is integrated over time. The curve has a dead zone, a
constant plateau for precise aiming, then a ramp to a cap;
`PointingStickCurve.standard`, `.precise` and `.fast` are presets.
`negativeInertia` sharpens starts and stops, a short tap without motion presses
the `pressKey`, for a left click for example, and `scrollPixelsPerDetent` sets
the travel of one wheel detent. `MotionBinding.scroll()` scrolls without a
button.

With `MiddleButtonScrolling.onDevice` (the default) the middle button is
intercepted: holding it turns stick motion into wheel and pan detents, and
releasing it without motion sends a middle click. The click waits for the
release, and a middle drag is not possible. `MiddleButtonScrolling.byTarget`
leaves the middle button to the target, which may scroll on it itself
(libinput, TPMiddle).

With a `DirectionBinding` the keyboard dims, a round pad appears around the
finger, and the direction repeats, faster the further the finger is.
`DirectionRepeat.hold` holds the keys in device output and lets the target
repeat them, while `DirectionRepeat.pulsed`, the default of this sensor, taps
them
again and again. Distances are unscaled logical pixels, so the same finger
travel behaves the same at any keyboard width.

#### D-pad

`DPadSensor` splits into 4 or 8 sectors by angle, with an optional centre
button:

```dart
sensors: const {
  'pad': DPadSensor(directions: 8, pressKeyId: 'ok'),
},
bindings: const {
  'ok': KeyBinding(action: KeyboardAction.enter()),
},
sensorBindings: const {'pad': DirectionBinding.arrows()},
```

A sector runs its direction's action, such as an arrow or a direction of the
gamepad's hat with `DirectionBinding.hat()`. A diagonal in 8-way mode holds two
of them, or runs its own action, such as `upRight`. In text output the actions
repeat with the keyboard's `repeatConfig` timing; in device output they stay held
so the target repeats them. Sliding into another sector switches at once, and
sliding into the centre stops. A touch that starts in the centre holds the press
key, and one that slid there taps it on release.

#### Trigger and wheel

`TriggerSensor` turns finger travel along an axis into a value from 0 to 1 for
a gamepad trigger or an auxiliary axis, and holds its `pressKey` past a threshold
with hysteresis. `WheelSensor` turns travel into wheel detents: it
scrolls the mouse wheel or pans, or taps one action per detent, such as volume
up and down. Their distances are unscaled logical pixels, so the same finger
travel gives the same output at any keyboard width.

#### Rotary encoder, knob and slider

Three controls for values and steps:

| Sensor | Like | Reports |
| --- | --- | --- |
| `RotaryEncoderSensor` | the endless, clicking knob of a keyboard | steps |
| `KnobSensor` | a rotary potentiometer | a value from 0 to 1 |
| `SliderSensor` | a linear potentiometer, or fader | a value from 0 to 1 |

```dart
sensors: const {
  'volume': RotaryEncoderSensor(pressKeyId: 'mute'),
  'balance': KnobSensor(initialValue: 0.5, originValue: 0.5, label: 'PAN'),
  'light': SliderSensor(axis: Axis.horizontal, steps: 10),
},
sensorBindings: const {
  'volume': StepBinding(
    increase: KeyboardAction.deviceKey(ConsumerKeys.volumeUp),
    decrease: KeyboardAction.deviceKey(ConsumerKeys.volumeDown),
  ),
  'balance': MotionBinding.axis(AuxiliaryAxis.dial),
},
```

An encoder scrolls or runs an action for each of its `detentsPerTurn`. A knob and
a slider move an auxiliary axis, or run an action for each of their `steps`.
Without a binding they only report to the app:

```dart
controller.addSensorEventListener((event) {
  switch (event) {
    case SensorValueEvent(sensorId: 'light', :final value):
      setBrightness(value);
    case SensorStepEvent(sensorId: 'size', :final steps):
      resizeBy(steps);
    default:
      break;
  }
});

// Show a value that changed elsewhere.
controller.setSensorValue('light', 0.4);
```

A knob or a slider has one value for each thing it does: the volume stays where it
was while another layer uses the same slider for the light. Pass `layerName` to
`sensorValue` and `setSensorValue` for a layer that is not shown.

A finger goes around a large knob; a knob up to 80 pixels wide turns when the
finger moves up or right, since the finger covers it. `motion` picks one of the
two. A slider's cap moves with the finger from where it is, or goes to the finger
with `shouldJumpToTouch`.

To put one in a key's place, use `RowSensor`:

```dart
KeyboardLayer.rows(
  'media',
  [
    [KeyBinding.character('a'), const RowSensor('volume'), KeyBinding.character('b')],
  ],
  sensorBindings: const {'volume': volume},
)
```

#### Radial menu

`RadialMenuSensor` opens an arc of actions on a flick, drag or hold:

```dart
sensors: const {
  'edit': RadialMenuSensor(semanticLabel: 'Edit actions'),
},
sensorBindings: const {
  'edit': RadialMenuBinding([
    RadialMenuItem(action: KeyboardAction.custom('copy'), label: 'Copy'),
    RadialMenuItem(action: KeyboardAction.custom('paste'), label: 'Paste'),
    RadialMenuItem(action: KeyboardAction.undo(), label: 'Undo'),
  ]),
},
```

Moving past `openThreshold` from the down position, or holding for the
keyboard's long-press duration, opens it. Items sit on an arc of `sweepAngle`
(a half circle opening upward by default) at `radius`; the arc flips down and
its items clamp to stay on screen. Sliding toward an item highlights it by
angle once the finger is past `deadZone`, and lifting on it runs its action
through the controller like a key tap, so character, layer, panel and custom
actions need no host code. Lifting in the centre cancels. The keys dim while it
is open, it respects reduced motion and text scaling, and each item is a
screen-reader custom action.

The button can sit among the letters, as a [sensor between
keys](#sensors-between-keys) or in a key's place with `RowSensor`, where it is as
large as the keys beside it. Give it an `icon` or a `label` to show what it
opens; without one it has three dots. A layer's binding can show another one:

```dart
final keymap = UsEnKeymap.standard.withFloatingSensor(
  const FloatingSensor('edit', between: ['g', 'v'], size: 0.8),
  const RadialMenuSensor(icon: Icons.edit, semanticLabel: 'Edit actions'),
  binding: const RadialMenuBinding([
    RadialMenuItem(action: KeyboardAction.undo(), label: 'Undo'),
    RadialMenuItem(action: KeyboardAction.redo(), label: 'Redo'),
  ]),
);
```

#### Accessibility

A touchpad that taps offers click and right click to screen readers; a
non-centering joystick, a trigger and a wheel offer increase and decrease; a
sensor with directions offers the four of them, and one with a press key that
key; a radial menu offers each of its items. Triggers, wheels and
non-centering sticks announce their value.

#### Look and feel

Each sensor draws a control that follows the finger: a stick's cap leans in its
well, a D-pad tips towards the pressed side, a trigger's grip fills its track, a
wheel turns with the finger and rests in a detent, and a touchpad lights up
around every finger. They settle with a short animation after the lift, or at
once when the system asks for reduced motion.

`KeyboardTheme.sensor` styles them. Without it, the colours come from the key
theme, with the primary key's colour as the accent:

```dart
KeyboardTheme.materialDark.copyWith(
  sensor: const KeyboardSensorTheme(
    accentColor: Color(0xFFFF7043),
    controlColor: Color(0xFF5F6368),
  ),
)
```

`label` draws a short text on a joystick, trigger, encoder, knob or slider, such
as `L` or `LT`.

A D-pad or hat direction, a trigger's press key and a touchpad tap give the
`press` feedback, as does a press on an encoder. A detent of a wheel or an
encoder and a step of a knob or a slider give `detent`, one event with a
`count` for a fast turn, and a stick, a trigger without a button, or a knob or
slider without steps gives `limit` at the end of its travel. A touchpad
gesture that is recognised, and a drag that locks, give `gesture`. Where a
sensor made the moment, the event names it in `sensorId` and `sensor`; a key
leaves both null. While a field hides its text, `isObscured` is true.

## Extending the keyboard

A sensor, an action, a typing stage, a device sink or a theme token of
your own is written in your own code against the package's public
libraries — no fork, and nothing private. Each sealed family a host
plugs its own behaviour into has one documented `Custom…` escape
hatch at the family's root — `CustomSensor`, `CustomSensorBinding`,
`CustomSensorEvent`, `CustomAction`, `CustomKeyShape` — and a custom
extension can do through the public libraries everything the built-in
ones of its kind do. Sub-families of those roots (`ValueSensor`,
`MotionBinding`), options of built-in sensors (`TouchpadZoom`), the
layout tree (`LayoutNode`) and the devices package's events are closed
on purpose: replace the whole sensor or binding instead.

| Extension | Type | Library |
|---|---|---|
| Panel | `KeyboardPanel` | main, plus `panel_kit.dart` |
| Sensor | `CustomSensor` | main, plus `sensor_kit.dart` |
| Sensor event | `CustomSensorEvent` | main |
| Binding | `CustomSensorBinding` | main |
| Action | `CustomAction` | main |
| Key behaviour | `KeyBehavior` | main |
| Typing stage | `InputStage` | main |
| Device sink | `DeviceOutput` | main |
| Key shape | `CustomKeyShape` | main |
| Key content | `labelBuilder` | main |
| Theme tokens | `KeyboardThemeExtension` | main |
| Feedback | `KeyboardFeedback` | main |
| Suggestions | `SuggestionProvider` | main |
| Storage | `KeyboardDataStore` | main |
| Keymap per field | keymap resolver | main |

The worked examples in `example/lib/extensions/` (`xy_pad.dart`,
`telex_stage.dart`, `log_device.dart` and `caps_behavior.dart`) import only public libraries,
and each has a test that checks its imports.

### Your own sensors

A host-made sensor works exactly like a built-in one: it is placed with
`SensorSlot`, `RowSensor` or `FloatingSensor`, layers bind it in
`sensorBindings`, its presses go through `SensorKeyPress` and the
controller, and it is themed, focused and announced the same way. It is
a `CustomSensor` from the main library, built on the third public
library, `sensor_kit.dart`:

```dart
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/sensor_kit.dart';

final class VolumePadEngine extends SensorEngine {
  VolumePadEngine({required super.context});

  @override
  void onPointerMove(SensorContact contact, SensorContact previous) {
    // Read the binding at each step: it follows the layers.
    if (context.currentBinding
        case StepBinding(:final increase, :final decrease)) {
      if (contact.delta.dy < 0) context.tapAction(increase);
      if (contact.delta.dy > 0) context.tapAction(decrease);
    }
  }

  @override
  SensorPressVisuals get visuals => const SensorPressVisuals();
}

const volumePad = CustomSensor(
  createEngine: (context) => VolumePadEngine(context: context),
  buildFace: (context, details) => const SizedBox.shrink(),
  semanticLabel: 'Volume pad',
);
```

`createEngine` receives a `SensorEngineContext`: the binding now
(`currentBinding`), the sensor and its id, `pressKey`/`releaseKey` by
key id through the sensor's switch, `tapAction`, `emit` for
`SensorEvent`s, `feedback`, the value the sensor stands at
(`storedValue`/`storeValue`), the `deviceOutput` and `output`, the
`clock`, and `announce` for screen readers. It never exposes the
keyboard's runtime. `buildFace` builds the face from
`SensorFaceDetails` — the engine, the resolved `KeyboardSensorTheme`,
the slot's shape and size, and whether the sensor is focused, pressed
and disabled — drawing with `SensorPalette` and `SensorOutline` from
the same library, plus the pure engines in `devices/engines/` that the
built-in sensors use (`StickResponse`, `PointingStickCurve`,
`ScrollCoasting`, and the rest). An engine overrides
`SensorEngine.canSwitch` to say whether a held touch may follow a layer
change, just like a built-in.

Layers bind a custom sensor with any binding at all: a keymap accepts
every binding on a `CustomSensor`, and the engine decides what it
understands. `CustomSensorBinding(id: …, data: …)` is the binding
for what only the engine knows; it may bind any sensor, and a built-in
engine treats it as no binding. A custom sensor takes D-pad focus when
its `enableFocus` is set (the default), and `SensorFaceDetails.isFocused`
says so to its face; built-in sensors never take focus.

An engine reports what the built-in events don't describe with
`CustomSensorEvent(sensorId, id: …, data: …)`, which reaches
`addSensorEventListener` like any sensor event. Give `data` a value
equality (a record works) so equal events compare equal.

The example app's XY pad (`example/lib/extensions/xy_pad.dart`, its page
in `example/lib/xy_pad_example.dart`) is the worked example: a
`CustomSensorBinding(id: 'xy')` makes it report its point as
`CustomSensorEvent`s, a
`DirectionBinding` on the FN layer turns it into arrow keys through a
`DirectionOutput`, and its colour comes from a theme extension.

### Your own theme tokens

`KeyboardThemeExtension<T>` carries a host's own tokens the way
`ThemeData` extensions do: register them by type in
`KeyboardTheme.extensions` and read them back with
`theme.extension<MyTokens>()`. `copyWith`, `lerp` (also new on
`KeyboardTheme`), equality and hashing include them, and a custom
sensor's face reads its own tokens that way:

```dart
final class MyTokens extends KeyboardThemeExtension<MyTokens> {
  const MyTokens({this.accent = const Color(0xFF00897B)});

  final Color accent;

  @override
  MyTokens copyWith({Color? accent}) => MyTokens(accent: accent ?? this.accent);

  @override
  MyTokens lerp(MyTokens other, double t) =>
      MyTokens(accent: Color.lerp(accent, other.accent, t)!);
}

final theme = baseTheme.copyWith(
  extensions: {...baseTheme.extensions, MyTokens: const MyTokens()},
);
final accent = theme.extension<MyTokens>()?.accent;
```

### Your own actions

Subclass `CustomAction` to give an action its own type, its own
presentation and, for a device, its own trip to the device output:

```dart
final class ToggleTorchAction extends CustomAction {
  const ToggleTorchAction();

  @override
  String get semanticLabel => 'Torch';

  @override
  IconData? get icon => Icons.flashlight_on;
}
```

It works in a `KeyBinding`, a `KeyAlternate`, a hold-tap, a macro, a
toolbar item, a radial menu item and every sensor binding, and arrives
intact through `LayeredKeyboardEvent` and the activation listeners.
Override `label` and `icon` for what the key shows, `isRepeatable` for a
key that repeats while held, and `isDeviceAction` to also send it to the
device output (see below). A subclass with fields overrides `==` and
`hashCode`. For a quick named action, `KeyboardAction.custom(id, data:)`
builds a `NamedCustomAction`, matched by `id`.

### Your own key behaviours

A `KeyBehavior` decides over time what a press means: taps counted, holds
timed, another key's press awaited. Its instance is immutable configuration;
each press makes a `KeyBehaviorState` that drives the keyboard through a
`KeyBehaviorContext` — `tap`, `press` and `release` for actions, `startTimer`
for time, the layer, Shift and modifiers to read, `showAlternate` to preview
what a release would type, and `finish` to end the press. State that spans
presses of one key lives in `context.sharedState`, keyed by slot and
behaviour:

```dart
final class HoldForAlternate extends KeyBehavior {
  const HoldForAlternate({required this.letter, required this.alternate});

  final String letter;
  final String alternate;

  @override
  KeyBehaviorState createState() => _HoldForAlternateState(this);
}

final class _HoldForAlternateState extends KeyBehaviorState {
  _HoldForAlternateState(this._behavior);

  final HoldForAlternate _behavior;
  bool _isDown = false;
  bool _held = false;

  @override
  void onPress(KeyBehaviorContext context) {
    _isDown = true;
    context.startTimer('hold', context.tappingTerm);
  }

  @override
  void onRelease(KeyBehaviorContext context) {
    _isDown = false;
    context.cancelTimer('hold');
    if (!_held) {
      context.tap(KeyboardAction.character(_behavior.letter));
    }
    context.finish();
  }

  @override
  void onTimer(KeyBehaviorContext context, Object timerId) {
    if (_isDown) {
      _held = true;
      context.tap(KeyboardAction.character(_behavior.alternate));
    }
  }
}
```

Put it on a key with `KeyBinding.behavior(...)` or
`KeyboardAction.behavior(...)`: it works in alternates, toolbar and radial
items and a sensor's press key, but not nested in a macro, a hold-tap or
another behaviour's actions. The built-in `TapDanceBehavior` and
`ModMorphBehavior` are behaviours written the same way, on the public API
only. The example's `CapsLetterBehavior`
(`example/lib/extensions/caps_behavior.dart`) taps a letter, holds for its
alternate and double-taps for Caps Lock, counting the taps in
`sharedState`.

### Your own typing stages

An `InputStage` rewrites what a key types; a language can carry its
own, as Korean carries `HangulStage` and the example's Vietnamese
carries its Telex stage:

```dart
final vietnamese = KeyboardLanguage(
  id: 'vi',
  name: 'Vietnamese',
  textKeymap: UsEnKeymap.standard,
  createInputStages: () => [TelexStage()],
);
```

Stages run after multi-tap (always on, in front) and before the
double-space period, the host's first and the language's after them; the
first to consume an event wins. `LayeredKeyboardInput` appends the
active field language's stages, and `attachTarget(target, language:)`
does the same for a standalone controller.

### Your own device sinks

Extend `DeviceOutput` and override only what the sink drives — every
method is a no-op and every capability getter reports nothing by
default:

```dart
final class RcCarDevice extends DeviceOutput {
  @override
  bool get hasGamepad => true;

  @override
  void setLeftStick(double x, double y) => drive(x, y);
}
```

A custom action with `isDeviceAction` true also arrives here, down on
its press and up on its release, when the keyboard's output includes
devices — from keys, hold-taps, macros and sensors alike:

```dart
@override
void handleCustomAction(CustomAction action, {required bool isDown}) {
  if (action is BeaconAction) beacon(isDown);
}
```

The example's `LogDevice` (`example/lib/extensions/log_device.dart`)
wraps another output, logs its gamepad input and its beacon action, and
is what the gamepad page drives.

### Panels, devices and the rest

Panels are registered `KeyboardPanel`s, built with the second public
library, `panel_kit.dart` (see [Panels](#panels) and the
`flutter_layered_keyboard_panels` package):

```dart
LayeredKeyboard(
  controller: controller,
  panels: {
    'mine': KeyboardPanel(
      builder: (context, panel) => const MyPanelBody(),
    ),
  },
);
```

A sensor reports what the built-in events don't describe with a
`CustomSensorEvent`, and a layer binds what only its engine understands
with a `CustomSensorBinding` (see [Your own sensors](#your-own-sensors)):

```dart
context.emit(CustomSensorEvent(sensorId, id: 'xy', data: point));
sensorBindings: {padId: CustomSensorBinding(id: 'xy')},
```

A key takes a shape of its own with `CustomKeyShape`, and content of
its own with a `labelBuilder`:

```dart
KeySlot('a', shape: KeyShape.custom((keycap) => keycapPath(keycap)));
// Or spaced along its own outline, like a polygon, with the cell and inset:
KeySlot('b', shape: CustomKeyShape.outline((cell, inset) => outlinePath(cell, inset)));
KeyBinding(
  action: KeyboardAction.custom('integral'),
  labelBuilder: (context, info) => const IntegralLabel(),
)
```

Touch responses are answered through a `KeyboardFeedback` of your own:

```dart
LayeredKeyboardInput(
  feedback: const KeyboardFeedbackSettings(enableSounds: true).toFeedback(),
  child: child,
);
```

Suggestions and the keymap a field gets are seams the host fills.
Panels keep their small lists (recents, choices) through a
`KeyboardDataStore` you implement — `read`, `write` and `delete` by key
— or the in-memory default for tests:

```dart
final class MySuggestions implements SuggestionProvider {
  @override
  Future<List<Suggestion>> suggest(
    SuggestionQuery query,
    SuggestionCancellation cancel,
  ) async => suggestionsFor(query);

  @override
  void learn(String committed) => learnFrom(committed);
}

LayeredKeyboardInput(
  suggestionProvider: MySuggestions(),
  clipboardHistory: myClipboardHistory,
  resolveKeymap: (configuration) => keymapFor(configuration),
  child: child,
);
```

All of it uses only the three public libraries —
`flutter_layered_keyboard.dart`, `panel_kit.dart` and `sensor_kit.dart`
— never a `src/` import.

## Haptics and sound

`feedback` on `LayeredKeyboardInput` or `LayeredKeyboard` receives every touch
interaction as a `KeyboardFeedbackEvent`. The default is a haptic pulse, whose
key press uses the platform's own key effect; `KeyboardFeedback.none` does
nothing. `KeyboardFeedback.all` runs several answers in order. To add the
system's click to the haptics:

```dart
LayeredKeyboardInput(
  feedback: const KeyboardFeedbackSettings(enableSounds: true).toFeedback(),
  child: child,
);
```

Or implement `KeyboardFeedback` yourself:

```dart
class ClickFeedback implements KeyboardFeedback {
  const ClickFeedback();

  @override
  void perform(KeyboardFeedbackEvent event) {
    const KeyboardHapticFeedback().perform(event);
    if (event.type == KeyboardFeedbackType.press) {
      SystemSound.play(SystemSoundType.click);
    }
  }
}

LayeredKeyboardInput(feedback: const ClickFeedback(), child: child);
```

`KeyboardFeedbackSettings` holds the switches a settings page offers, for
haptics, sounds and sensors, and turns them into feedback with `toFeedback`.
With sensor feedback off, events from a sensor are dropped. The key pulse is
`mediumImpact` on Android, where that is the keyboard tap, and `lightImpact`
elsewhere.

On Android, haptics and the system click follow the phone's settings. If nothing
vibrates, turn on touch vibration, also called haptic feedback, in the sound and
vibration settings of the phone. Desktops have no haptics.

For a switch and a strength of the keyboard's own, add the companion package
[`flutter_layered_keyboard_haptics`](https://pub.dev/packages/flutter_layered_keyboard_haptics).
Its `KeyboardVibrationFeedback` vibrates on Android also where touch
vibration is off, when your settings say so, and
`VibrationCapabilities.load()` reports what the phone can do for a settings page.
On iOS it follows the system, as there is no public way around its switch.

`SystemSound` plays nothing on the web. For your own sounds, play them from
`perform` with an audio package.

## Custom key content

A key or alternate can draw any widget, such as a formula typeset with
[`katex`](https://pub.dev/packages/katex) from your app:

```dart
KeyBinding(
  action: const KeyboardAction.custom('fraction'),
  semanticLabel: 'Fraction',
  labelBuilder: (context, info) => FittedBox(
    fit: BoxFit.scaleDown,
    child: Math(
      r'\dfrac{\square}{\square}',
      color: info.color,
      fontSize: 17 * info.scaleFactor,
    ),
  ),
);
```

- `info.surface` says where the widget is drawn: the keycap, the press preview,
  an alternates cell, the corner hint or the highlighted source key.
- Screen readers skip custom widgets, so set `semanticLabel`.
- A keymap compares builders by identity. Build it once, not in `build`.
- `legends` prints legends at fixed positions. `KeyLegendPosition` has KLE's
  twelve slots, from `topLeft` through `center` to `frontRight`:
  `legends: const {KeyLegendPosition.bottomCenter: KeyLegend('gamma')}`
  writes a small name under `γ`, and an empty `KeyLegend('')` hides the
  generated hint at that position.
- A `KeyLegend` holds text, an icon or both (one line, icon first), a
  `TextStyle` and a `scale` relative to the theme's size for the position. Its
  `builder` draws the content instead, at any position.
- `primaryPosition` moves the main label of one key; `KeyboardTheme.legendLayout`
  moves all of them. Its presets are `KeyLegendLayout.phone()` (the default),
  `.topLeft()`, `.stacked(align:)` and `.centered()`.

The primary legend has a fixed place. A secondary legend that would touch it
shrinks, and is left out if it would become unreadable.

To wrap or replace whole keys, use `keyBuilder`:

```dart
LayeredKeyboard(
  controller: keyboard,
  keyBuilder: (context, binding, child) => binding.label == '?'
      ? Tooltip(message: 'Help', child: child)
      : child,
);
```

## Laying out keys yourself

For layouts that rows cannot express, put `LayeredKeyboardKey` widgets under a
`LayeredKeyboardOverlay`, which supplies their settings and popups:

```dart
LayeredKeyboardOverlay(
  controller: keyboard,
  theme: KeyboardTheme.materialLight,
  child: SizedBox(
    height: 52,
    child: Row(
      children: [
        for (final letter in ['x', 'y', 'z'])
          Expanded(
            child: LayeredKeyboardKey(binding: KeyBinding.character(letter)),
          ),
      ],
    ),
  ),
);
```

Hosted keys share the controller's pressed state. `pressedBindings` is a
read-only `ValueListenable<Set<KeyBinding>>` of the keys that are down, so a
custom
header or a row of your own can mirror the grid:

```dart
ValueListenableBuilder<Set<KeyBinding>>(
  valueListenable: keyboard.pressedBindings,
  builder: (context, pressed, _) => Text('${pressed.length} down'),
);
```

## Other options

| Option                  | Use                                              |
| ----------------------- | ------------------------------------------------ |
| `sizing`                | Width, height, least height (`bodyUnits`), scaling |
| `panels`                | Panels that keys and toolbar items can open      |
| `behavior`              | Press previews, hints, slides, focus and timing  |
| `behavior.shapeHitPolicy` | Where a touch outside a shaped key goes       |
| `textInputAction`       | Show search, send, done and so on on Enter       |
| `semanticLabelBuilder`  | Your own spoken key names                        |
| `shouldRevealCursor`          | Whether typing scrolls the field to the cursor   |
| `tapRegionGroupId`      | Keep focus in an editor with its own `TapRegion` |
| `behavior.isDimmedOnAlternatePopup` | Whether alternates dim the keyboard |
| `behavior.alternatePopupOrientation` | Row grid or column for alternates |
| `behavior.enableAlternateSlide` | Slide down to type the first alternate |
| `behavior.enableKeyPressAnimation` | Keys sink when pressed, follow a slide |

## Limitations

- No built-in suggestion engine or autocorrect, no glide typing and no
  autofill. The suggestion strip and an `InputStage` are seams for your
  own engine.
- `LayeredKeyboardInput` works with Flutter text fields and other
  `TextInputClient`s. Its keys cannot be focused with a remote or D-pad;
  a keyboard you place yourself can (`KeyboardBehavior` with
  `enableFocusNavigation`).
- Which keyboard a field gets is decided before it connects, relying on
  the order Flutter's `FocusManager` notifies nodes — an order Flutter
  does not promise. The package's tests guard it across Flutter
  versions, and the example is verified on a real Android phone.
- Built-in languages are a reviewed subset — US English, Indonesian,
  Spanish, French, German, Portuguese, Arabic and Korean. Other
  languages and variants are yours to register, and French and German
  keep US punctuation positions for now.
- Panel titles, button labels and key spoken labels follow the
  language's `strings`, but layer-change and Caps Lock announcements
  are still English only, and emoji category names stay in the
  language the catalog was written in.
- Device emulation has no HID transport yet, so the emulated devices cannot
  drive another computer. That needs the planned sibling packages.
- The only target keyboard layout is US QWERTY. A character it cannot type, such
  as an accented letter behind the alternates, is dropped from device output.
  Use `KeyboardOutput.both` when you still need text.
- Pointer acceleration and wheel handling are the target's, so the feel differs
  between apps and systems. The touchpad's own acceleration is off by default.

## Roadmap

[ROADMAP.md](https://github.com/karnadii/flutter_layered_keyboard/blob/main/ROADMAP.md)
lists what shipped and what is planned, such as HID transports,
autocorrect and more panels.

## Example

The package-local [`example/`](https://github.com/karnadii/flutter_layered_keyboard/tree/dev/packages/flutter_layered_keyboard/example)
is a small app to start from: one text field typed on through
`LayeredKeyboardInput`, with the built-in US English keymap plus a
custom layer. The fuller showcase is the
[gallery app](https://github.com/karnadii/flutter_layered_keyboard/tree/main/example),
which shows ordinary fields, typing with your own wiring, ZMK-style layers and a teaching keymap for them, a math keyboard with a
functions panel, D-pad navigation, a phone keypad, and the emulated devices
with their sensors: a ThinkPad-style touchpad and pointing stick, knobs and
sliders, a radial menu, a gamepad, and an HHKB-style board with its Fn
layer, stick and mouse buttons (wide screens only).

## License

[MIT](LICENSE)
