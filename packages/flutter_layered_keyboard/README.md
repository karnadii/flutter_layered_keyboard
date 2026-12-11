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
  auto-capitalization and a pluggable word stage.
- Themes in the Material (Gboard colors), iOS and Windows shapes,
  generatable from a seed or your app's colors, with themed motion
  and popup geometry.
- Toolbar with layout tabs and buttons.
- Panels in place of the keys — emoji, clipboard, text editing, menu and
  appearance built in, and your own (a GIF, sticker or symbol picker)
  behind the same registration, with text hand-off to a panel's search box.
- Emulated keyboard, mouse, gamepad and touchpad output, driven by device keys
  and by sensors: joystick, D-pad, trigger, wheel, touchpad, pointing stick,
  radial menu, rotary encoder, knob and slider.
- A suggestion strip for your own suggestions, an emoji panel, and cut, copy
  and paste actions with a clipboard panel for what they took.
- Any widget as a key label.
- Screen reader labels and D-pad focus navigation.
- Built-in layouts chosen from the field type: US English letters, email, URL,
  password, phone, numeric, date/time and a compact digit pad.
- Languages: eight built-in letters layouts — Arabic right-to-left,
  Korean composed from jamo into syllables — with automatic selection
  from the system locale and translated keyboard text.
- An appearance panel (themes, icon packs, emoji fonts, key fonts) that
  applies the tapped choice through your callbacks.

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
packages behind the same interfaces (the haptics companion is the first).
What the package does ship — built-in keymaps, themes, panels and the emoji
catalog — are defaults behind seams, not commitments: every one sits behind
a resolver slot, a registry entry, a panels-map registration, or a
callback, ready to be replaced wholesale by the host's own.

|                        | Package provides                                                                                                                                                                        | Host wires                                                                                                       |
| ---------------------- | ------------------------------------------------------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------- |
| Text                   | Key events, `TextInputHandler`, the composer pipeline, and `LayeredKeyboardInput`, which edits only through the focused text client | The text itself: a `TextEditingController` or `TextTarget` (and its `FocusNode`). The controller holds no text |
| Layouts                | Built-in keymaps by field type, a resolver with one replaceable slot per kind, and keymaps, layouts and sensors you write yourself | Which keymap each field gets, and special-purpose layouts (PIN, kiosk, TV)                                      |
| Suggestions            | The strip UI, its session, and the `SuggestionProvider` interface                                                       | The suggestions: the engine, dictionaries and any learning, or your service                                      |
| Panels                 | Panel hosting, and built-in emoji, clipboard, text-editing, menu and appearance panels to register                      | Which panels to register; GIF/sticker services and what inserted media does                                      |
| Fonts and icons        | `keyTextStyle`/`hintTextStyle` seams, font and icon-pack pickers, `KeyboardIcons` and the `Symbols` sets, icon remapping | The font families on offer — bundled or loaded by the app. The package ships no text or emoji fonts            |
| Persistence            | The `KeyboardDataStore` interface small lists sync through                                                              | Storage itself: files, preferences or your sync backend, for recents, choices and remaps                         |
| Feedback               | Feedback events, the system click, and haptics by default                                                              | Custom sounds and haptic patterns: a companion package (see `flutter_layered_keyboard_haptics`) or your own `KeyboardFeedback` |
| Devices                | Emulated keyboard, mouse, gamepad and touchpad inside the app, with output routing to text, devices or both             | Getting output to a real computer. Nothing leaves the app today; HID transports are separate future packages   |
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
`KeyboardKeymap.withIconFontFamily` still works for the Material
Symbols styles.) The key font reaches the same places: merge a
`KeyboardFontOption`'s style into the theme's key text style and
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
`UsEnKeymap.withNumberRow()` as the `text:` slot.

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
  keymap: UsEnKeymap.withNumberRow(),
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
  keymap: DigitPadKeymap.defaultKeymap,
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
  keyboardBuilder: (context, details) => LayeredKeyboard(
    controller: details.controller,
    theme: myTheme,
    feedback: details.feedback,
  ),
  child: child,
)
```

See [Customizing the app keyboard](#customizing-the-app-keyboard).

### An editor that is not a text field

Place a `LayeredKeyboard` yourself and handle its events — a calculator
display, a code editor, a math surface. Pair it with `TextInputHandler` for
a `TextEditingController`, or implement `TextTarget` for your own editor:

```dart
final keyboard = LayeredKeyboardController(
  keymap: myKeymap,
  onKeyEvent: (event) =>
      handler.applyEventToController(textController, event),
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
  enableFocusNavigation: true,
)
```

### A PC remote: emulated devices

Give the controller `EmulatedDevices` and route output to them, or to both
the devices and your text. Keys and sensors then drive the modeled
keyboard, mouse, gamepad and touchpad, and you read their state — or listen
to every edge — from the host side:

```dart
final devices = EmulatedDevices(
  keyboard: const EmulatedKeyboardConfig(
    hostLayout: HostKeyboardLayout.us,
  ),
  mouse: const EmulatedMouseConfig(buttons: 5),
  gamepad: const EmulatedGamepadConfig(),
);
final keyboard = LayeredKeyboardController(
  keymap: myKeymap,
  devices: devices,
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
the catalogue. Korean types Hangul jamo, which the input pipeline
composes into syllables in the composing range — no dictionary
needed. That composition runs with the default word composer;
plugging in your own `WordComposer` replaces it, as it replaces the
word stage it sits in front of:

```dart
final languages = KeyboardLanguageRegistry();

final options = LayeredKeyboardInputOptions(
  resolveKeymap: DefaultKeymapResolver(language: languages.byId('fr')),
);
```

Ordinary text fields then use the language's letters, with accented
variants a long press away on each letter; an explicit `text:` slot
wins over the language.

To start from the system locale instead of a fixed choice, pass the
registry with `automaticLanguage: true`: each field follows the
device locale (exact tag, then language and script, then language),
falling back to `fallbackLanguageId`, then English. An explicit
`language:` always wins over automatic, which is how a manual pick
from the panel overrides the automatic default. A language can also
carry its own keymaps for the other slots (`emailKeymap`,
`digitPadKeymap`, `phoneKeymap`, …); each slot falls back slot →
language → built-in, so overriding any built-in layout — the digit
pad included — is a resolver slot or a registry entry away. Register the `LanguagePanel` like
the other panels and a long press of the spacebar opens it: tapping a
language reports it to your callback and closes, and keeping the
selected id (and saving it) is yours to wire. Layouts stay physical
for every language, Arabic included — its keymap is authored in
visual order. A language's `direction` is for your field, not the
keys: pass it as the field's `textDirection` (Arabic puts the text
and cursor at the right) and the keyboard follows the selection.

The keyboard's own words follow the same selection. Pass the
language's `strings` as the keyboard's `strings` (or an options'
`strings` for fields), and panel titles, button labels and spoken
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
  keymap: UsEnKeymap.withNumberRow(),
  child: const TextField(),
);

// The device keyboard.
LayeredKeyboardInputOptions.system(child: const TextField());
```

## Letting users choose their keyboard

Your app owns the setting. With `enabled: false` fields open the device
keyboard.

```dart
MaterialApp(
  builder: (context, child) => ValueListenableBuilder<bool>(
    valueListenable: useAppKeyboard,
    child: child,
    builder: (context, enabled, child) => LayeredKeyboardInput(
      enabled: enabled,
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

Changing `enabled` while a field is focused unfocuses and refocuses it, so code
that runs when a field loses focus will run.

## Customizing the app keyboard

`keyboardBuilder` replaces the keyboard. Build a `LayeredKeyboard` with
`details.controller` and any of its options:

```dart
LayeredKeyboardInput(
  keyboardBuilder: (context, details) => LayeredKeyboard(
    controller: details.controller,
    theme: KeyboardThemes.materialDark,
    textInputAction: details.configuration.inputAction,
    showPressPopups: !details.configuration.obscureText,
    feedback: details.feedback,
  ),
  // The layout of fields that give none in their options.
  resolveKeymap: LayeredKeyboardInput.defaultKeymap,
  // Handle your own actions. True means nothing is typed.
  onKey: (event, details) {
    if (event.effectiveAction case CustomAction(id: 'emoji')) {
      if (event.type == LayeredKeyboardEventType.keyTap) openEmojiPicker();
      return true;
    }
    return false;
  },
  textInputHandler: TextInputHandler(enableDoubleSpacePeriod: true),
  child: child,
);
```

`LayeredKeyboardInput.of(context)` gives `show`, `hide`, `isVisible`, `height`
and `textTarget`.

## Driving a keyboard yourself

For an editor that is not a text field, such as a calculator display or a math
editor, place a `LayeredKeyboard` where you want it and handle its events.

```dart
final keyboard = LayeredKeyboardController(
  keymap: DigitPadKeymap.defaultKeymap,
  onKeyEvent: (event) => handler.applyEventToController(display, event),
);

LayeredKeyboard(controller: keyboard);
```

`TextInputHandler` writes to the `TextEditingController` directly, so a field's
formatters and `onChanged` do not run. If the controller belongs to a
`TextField`, give the field `keyboardType: TextInputType.none` so that the
device keyboard stays closed. Typing edits the controller whether or not the
field is focused; pass the field's `FocusNode` as `focusNode:` to
`applyEventToController` or `applyAndCapitalize` (or to a
`TextEditingControllerTarget`) and typing requests focus first, so the cursor
shows where the text lands.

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
  wordComposer: MyWordComposer(),
);
composer.handle(event, target);
final shift = composer.shiftFor(
  event,
  before: before,
  after: target.value,
  textCapitalization: TextCapitalization.sentences,
);
if (shift != null) keyboardController.setShift(shift);
```

Call `composer.dispose()` when you are done with it: it stops listening to the
target, and a new target ends the old listener on its own.

`TextInputHandler` and `LayeredKeyboardInput` run the same composer: pass the
handler a `wordComposer:` and it applies to both a plain controller and the
focused field. Text edits from one key reach the field as one update, so its
formatters and callbacks run once. `TextTargetHints` tells the composer what
the field accepts: obscured fields, fields with autocorrect off and non-prose
input types such as email or number get no word work and no double-space
period.

A `WordComposer` replaces the word stage:

```dart
abstract interface class WordComposer {
  bool handle(LayeredKeyboardEvent event, TextTarget target);
  void reset();
}
```

`handle` runs inside the pipeline's batch and returns true when it consumed the
event. The pipeline calls `reset()` when the word ends: another field or an
outside edit, a moved cursor, select all, undo, redo or another action that
leaves the word. Shift, Caps Lock and layer changes keep it, so the user can
still reach an apostrophe on the symbols layer. A dictionary word composer
that corrects on space and reverts on an immediate backspace needs nothing
beyond `TextTarget.setComposing`, `commitText` and `replaceRange`.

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
    case CustomAction(id: 'emoji'):
      openEmojiPicker();
    case DismissKeyboardAction():
      closeKeyboard();
    default:
      handler.applyEventToController(textController, event);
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
| macro       | `KeyBinding.macroSequence`  | Several actions from one tap         |
| tri-layer   | `ConditionalLayer`          | A layer on while other layers are on |

A transparent key falls through to the same slot id in the layer below, or to
the key named by its `KeyBinding.id` when it has one. `space`, `enter`,
`backspace` and `shift` carry an id already, and `copyWith(id: ...)` gives any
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

## Writing a keymap

```dart
final keymap = KeyboardKeymap(
  name: 'editor',
  defaultLayerName: 'base',
  conditionalLayers: const [
    ConditionalLayer(ifLayers: {'lower', 'raise'}, thenLayer: 'adjust'),
  ],
  layers: {
    'base': KeyboardLayer.rows('base', [
      [
        KeyBinding.char('q', hintLabel: '1'),
        KeyBinding.char(
          'e',
          alternates: [KeyAlternate.char('é'), KeyAlternate.char('è')],
        ),
        KeyBinding.char(',', shifted: ';'),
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
    'lower': KeyboardLayer.rows('lower', [
      [
        KeyBinding.char('1'),
        KeyBinding.char('2'),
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
    'raise': KeyboardLayer.rows('raise', [
      [KeyBinding.char('!'), KeyBinding.char('@')],
      [KeyBinding.enter()],
    ]),
    'adjust': KeyboardLayer.rows('adjust', [
      [KeyBinding.noop(), KeyBinding.backspace()],
    ]),
  },
);
```

Widths and gaps live in the rows. A plain `KeyBinding` is one unit wide;
`RowSpan(binding, units)` gives a key another width and `RowGap(flex: units)`
leaves empty space. `RowRegion(id)` puts a [region](#region-slots) in a key's
place, as large as the keys around it. `KeyboardLayer` and `KeyboardKeymap` have `copyWith` and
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
KeyBinding.char(
  'e',
  alternates: [KeyAlternate.char('é'), KeyAlternate.char('è')],
)
```

An alternate can run any `KeyboardAction`, not only a character, so a host can
build a layout-switch key from the same popup.

The popup is a row grid above the key by default.
`LayeredKeyboard.alternatePopupOrientation` turns it into a single column, and
`KeyBinding.alternatePopupOrientation` overrides that for one key:

```dart
LayeredKeyboard(
  controller: keyboard,
  alternatePopupOrientation: AlternatePopupOrientation.vertical,
);
```

A vertical popup opens above the key with the first alternate nearest it, and
flips below when there is no room above. It stays inside the screen and keeps
selecting by physical position in right-to-left apps, like the horizontal one.

On a key with alternates, sliding down past the touch threshold previews the
first alternate on the key and in the press preview. Lifting types it, and
sliding back up cancels to the key. `LayeredKeyboard.enableAlternateSlide` is on
by default and turns it off. Backspace, spacebar, hold-tap and momentary layer
keys keep their own gestures. With Shift on, a single-character alternate is
uppercased, as in the popup.

`KeyboardLayer.showKeyHints` hides the corner hints of a whole layer, as the
symbol layers of `UsEnKeymap` do. A long press still opens the alternates there,
but a slide types nothing else, since no hint says what it would be.

## Motion

Keys sink when pressed and spring back, also after a tap too short to see them
go down. During a slide down, the alternate follows the finger from the corner
to the middle of the key as the label drops away, and the press preview rolls
from one to the other. `LayeredKeyboard.enableKeyPressAnimation` turns the
motion of the keys off. With the system's reduced motion setting on, nothing
moves.

## Layouts

A layer's geometry is a `KeyboardLayout`: a tree of `RowNode`, `ColumnNode`,
`GridNode`, `ScrollNode` and `CanvasNode` containers with `KeySlot` and `Gap`
leaves. `LayoutChild` sizes each child by `flex` or fixed `units`.
`KeyboardKeymap` holds the layouts, and a
layer shows one by `layoutId`; a layer without one uses the keymap's default
layout. `KeyboardLayer.rows` builds a layout for you. For anything rows cannot
express, write the tree:

```dart
const grid = KeyboardLayout(
  'grid',
  ColumnNode([
    LayoutChild.flex(
      RowNode([
        LayoutChild.flex(KeySlot(KeyId('a')), 1),
        LayoutChild.flex(KeySlot(KeyId('b')), 1),
      ]),
      1,
    ),
    LayoutChild.flex(
      GridNode(
        columns: 3,
        rows: 2,
        cells: [
          // One wide cell over two columns.
          GridCell(node: KeySlot(KeyId('0')), column: 0, row: 0, columnSpan: 2),
          // A nested column down the last column.
          GridCell(
            node: ColumnNode([
              LayoutChild.flex(KeySlot(KeyId('up')), 1),
              LayoutChild.flex(KeySlot(KeyId('down')), 1),
            ]),
            column: 2,
            row: 0,
            rowSpan: 2,
          ),
          GridCell(node: KeySlot(KeyId('1')), column: 0, row: 1),
          GridCell(node: KeySlot(KeyId('.')), column: 1, row: 1),
        ],
      ),
      2,
    ),
  ]),
);

final keymap = KeyboardKeymap(
  name: 'grid',
  defaultLayerName: 'default',
  layouts: {'grid': grid},
  layers: {
    'default': KeyboardLayer(
      name: 'default',
      layoutId: 'grid',
      bindings: {
        KeyId('a'): KeyBinding.char('a'),
        KeyId('b'): KeyBinding.char('b'),
        KeyId('0'): KeyBinding.char('0'),
        KeyId('1'): KeyBinding.char('1'),
        KeyId('.'): KeyBinding.char('.'),
        KeyId('up'): KeyBinding(action: KeyboardAction.arrowUp(), label: '↑'),
        KeyId('down'): KeyBinding(action: KeyboardAction.arrowDown(), label: '↓'),
      },
    ),
  },
);
```

A slot without a binding is empty space. `KeyboardKeymap.bodyUnits` is the
height of the tallest layout, in row units, pinned rows included.
`LayeredKeyboardInput` sizes its keyboard to it, so switching layers never
resizes. `LayeredKeyboard.bodyUnits` sets the least height yourself: a layout
with more rows never gets shorter keys, as the keyboard grows for it and eases
back after.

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
        node: KeySlot(KeyId('y'), shape: KeyShape.ellipse()),
        column: 1,
        row: 0,
      ),
      GridCell(
        node: KeySlot(KeyId('x'), shape: KeyShape.ellipse()),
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

A plain rectangle keeps its whole cell tappable. For a shaped key,
`LayeredKeyboard.shapeHitPolicy` decides what a touch in the cell but outside
the outline does: `KeyShapeHitPolicy.nearest` (the default) gives it to the
nearest key, and `KeyShapeHitPolicy.none` drops it. `KeyboardLayer.rows` builds
rectangles only; use a layout tree for shapes.

### Pinned rows

Action rows can stay at the bottom while the key grid above them scrolls.
Pass `pinnedRowCount` to `KeyboardLayer.rows`, or `pinnedRoot` to a
`KeyboardLayout` you write yourself:

```dart
final mathLayers = KeyboardKeymap(
  name: 'math',
  defaultLayerName: 'symbols',
  layers: {
    'symbols': KeyboardLayer.rows('symbols', [
      [KeyBinding.char('1'), KeyBinding.char('2')],
      [KeyBinding.char('+'), KeyBinding.char('-')],
      // Stays at the bottom while the rows above scroll.
      [KeyBinding.backspace(), KeyBinding.enter()],
    ], pinnedRowCount: 1),
  },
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
row of symbols that pages sideways. Its keys are ordinary keys with `KeyId`s,
so layers, transparent keys, `pressedKeys` and alternates work as everywhere
else.

```dart
const operators = ScrollNode(
  id: 'operators',
  axis: Axis.vertical,
  visibleUnits: 4,
  children: [
    KeySlot(KeyId('plus')),
    KeySlot(KeyId('minus')),
    KeySlot(KeyId('times')),
    KeySlot(KeyId('divide')),
    KeySlot(KeyId('percent')),
  ],
);
```

The strip fills the slot the layout gives it and clips the rest. `visibleUnits`
sets the scale of the axis: exactly that many one-unit children fit the
viewport. A horizontal strip of ten in a full-width row therefore has keys as
wide as a plain ten-key row, and a vertical strip in a taller slot has taller
keys. Hidden keys do not make the keyboard taller: a vertical strip counts as
`visibleUnits` row units for intrinsic height. `snapToPages` settles a drag on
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
between letter keys. Each `PlacedChild` gets an x, y, width and height in
canvas units:

```dart
const gamepad = KeyboardLayout(
  'gamepad',
  CanvasNode(
    width: 8,
    height: 6,
    children: [
      PlacedChild(KeySlot(KeyId('up')), x: 1, y: 1, width: 1, height: 1),
      PlacedChild(KeySlot(KeyId('left')), x: 0, y: 2, width: 1, height: 1),
      PlacedChild(
        KeySlot(KeyId('a'), shape: KeyShape.ellipse()),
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

Children may be any node, including rows, grids, scroll strips and shaped keys,
and they may overlap: later children paint on top and win a touch where they
overlap. Focus and screen reader order follow reading order, top to bottom and
then left to right, not list order. A child must lie inside the canvas, since
the canvas does not clip; `KeyboardLayout.validate` rejects one that does not,
along with non-finite sizes and a canvas without a positive size.

### Region slots

A `RegionSlot` is a non-key touch area placed by the layout, such as a
touchpad on a remote control. It takes a cell like a key and may carry a
`KeyShape`. The keymap's `sensors` say by id what is there, and each layer's
`sensorBindings` what it does:

```dart
const remoteLayout = KeyboardLayout(
  'remote',
  RowNode([
    LayoutChild.flex(KeySlot(KeyId('back')), 1),
    LayoutChild.flex(RegionSlot('pad'), 3),
  ]),
);

final remote = KeyboardKeymap(
  name: 'remote',
  defaultLayerName: 'remote',
  layouts: const {'remote': remoteLayout},
  sensors: const {'pad': TouchpadSensor(semanticLabel: 'Touch pad')},
  layers: {
    'remote': KeyboardLayer(
      name: 'remote',
      layoutId: 'remote',
      bindings: {const KeyId('back'): KeyBinding.backspace()},
      sensorBindings: const {'pad': TouchpadBinding()},
    ),
  },
);
```

A pointer that lands on a region belongs to it: it never types a key, even
when it slides over one, and a second finger on the same region joins the
same sequence. A region slot without a sensor is inert. Regions are
pointer-only: they take no focus, are skipped by D-pad traversal and never
take focus from the text field. Region ids must be unique, must not equal a
key id, and a region cannot sit inside a scroll strip, whose scrolling would
compete with its drag; `KeyboardLayout.validate` rejects it.

The sensors, what they can do and the devices they drive are described in
[Emulated devices and sensors](#emulated-devices-and-sensors).

Set `isKeySized` on a slot among keys: the region is then drawn with the keys'
gap and corners around it, and touches in the gap still reach it. In
`KeyboardLayer.rows`, `RowRegion` does this:

```dart
KeyboardLayer.rows(
  'letters',
  [
    [KeyBinding.char('g'), const RowRegion('stick'), KeyBinding.char('h')],
  ],
  sensorBindings: const {'stick': DirectionBinding.arrows()},
)
```

### Regions between keys

A `FloatingRegion` sits on the corner or edge its keys share. The keys keep
their places and their touch areas around it; only the keycaps lose a bite:

```dart
const stick = FloatingRegion(
  'stick',
  between: [KeyId('g'), KeyId('h'), KeyId('v'), KeyId('b')],
);
```

It works for any keys of any layout, also staggered rows, keys of different
sizes and keys placed freely on a canvas. To add one to a finished keymap,
yours or a built-in one:

```dart
final keymap = myKeymap.withFloatingRegion(
  stick,
  const PointingStickSensor(),
  binding: const DirectionBinding.arrows(),
  layerName: 'letters', // the default layer when left out
);
```

It binds the sensor on every layer that shows the same layout.

A key is named by its slot id, its own id or the character it types. In a
layout of your own you can also pass it in `KeyboardLayout.floatingRegions`,
which knows slot ids only, or to `KeyboardLayer.rows`, and give its id a sensor
like a region slot's. `size` is its diameter as a fraction of the smallest of
those keys. A hint whose corner is cut moves to the other top corner, or to the
middle when both are cut.

`UsEnKeymap.withPointingStick()` is the US English keymap with a
[pointing stick](#pointing-stick) placed this way between G, H, V and B, as on a
ThinkPad. `placement: PointingStickPlacement.fgcv` puts it one key further left,
`PointingStickPlacement.gv` on the edge between G and V, and `size` goes from 0.5 to 0.9 of a key. A touch that starts on the stick never
types a letter.

`UsEnKeymap.withPointingStickKey()` gives the stick a key of its own between G
and H instead, as large as the letters.

## Toolbar

`KeyboardToolbar` is one strip above the keys, with layout tabs on one side and
buttons on the other.

```dart
LayeredKeyboard(
  controller: keyboard,
  // Shorter keymaps keep this height, and taller ones grow.
  bodyUnits: 4,
  toolbar: ValueListenableBuilder<UndoHistoryValue>(
    valueListenable: undoController,
    builder: (context, history, _) => KeyboardToolbar(
      tabs: [
        KeyboardToolbarTab.keymap(UsEnKeymap.defaultKeymap, label: 'ABC'),
        KeyboardToolbarTab.keymap(
          DigitPadKeymap.defaultKeymap,
          icon: KeyboardIcons.calculator,
          semanticLabel: 'Digits',
        ),
      ],
      items: [
        KeyboardToolbarItem(
          semanticLabel: 'Undo',
          icon: KeyboardIcons.undo,
          action: const KeyboardAction.undo(),
          enabled: history.canUndo,
        ),
        KeyboardToolbarItem(
          semanticLabel: 'Voice input',
          icon: KeyboardIcons.mic,
          isProminent: true,
          selected: isListening,
          onPressed: toggleVoiceInput,
        ),
      ],
    ),
  ),
);
```

A button has either an `action`, which reaches `onKeyEvent` like a key, or an
`onPressed` callback. For undo and redo, give the same `UndoHistoryController`
to the text field and to the handler. Speech recognition is up to your app.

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
keyboard when `KeyboardAction.dismiss()` arrives in `onKeyEvent`. For other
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
`TextInputHandler` passes a target over its text controller, as above; there
the controller's listeners run, but formatters only run when the field applies
them.

Suggestions are never queried, shown or learned for obscured fields, when the
field forbids learning (`enableIMEPersonalizedLearning: false`), or for email,
URL, number, phone, date and password input.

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

The controller keeps the stack. `openPanel` pushes, also from your own code,
`closePanel` pops one and `closeAllPanels` clears it; `panelStack` and
`topPanelId` read it. Opening the panel already on top does nothing. Assigning
another keymap closes every panel, since the new keymap may not have what the
panel was built for. `KeyboardAction.closePanel()` closes the top one, and back
closes it before the keyboard.

The panel takes the key area below the toolbar. `KeyboardPanel.keepsToolbar`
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
  keepsToolbar: false,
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

### Emoji panel

Every `LayeredKeyboard` has an emoji picker with search, which the emoji key of
`UsEnKeymap` opens. Any key or toolbar item can open it with
`KeyboardAction.openPanel(EmojiPanel.defaultPanelId)`, and
`UsEnKeymap.withoutEmojiKey` leaves the key out.

Register the panels yourself to change them, or to keep the recent emoji when
the keyboard is removed:

```dart
// Keep the map out of `build`, so the recent emoji are not reset.
final emojiPanels = EmojiPanel.panels(
  controller: EmojiPanelController(onRecentsChanged: saveRecents),
);

LayeredKeyboard(controller: controller, panels: emojiPanels);
```

#### Keeping recent emoji between runs

Give the controller a `KeyboardDataStore` and it loads the recent emoji once,
as characters under `EmojiPanelController.storeKey`, and saves them back
after every change — one write at a time, the latest winning. Emoji picked
while the load is still running stay first, and the loaded ones follow.
Characters the built-in catalog does not know are dropped on load. A store
that throws is reported once through `FlutterError` and never breaks the
panel. `controller.ready` completes when loading ended, also after an
error, and at once when there is no store.

The package needs no storage plugin of its own: the app adds one, such as
`shared_preferences`, and implements the store. `InMemoryKeyboardDataStore`
keeps values for the current run only, for tests and as a default.

```dart
import 'package:shared_preferences/shared_preferences.dart';

// Your app's dependency: a store on shared_preferences.
class SharedPreferencesDataStore implements KeyboardDataStore {
  @override
  Future<List<String>?> read(String key) async =>
      (await SharedPreferences.getInstance()).getStringList(key);

  @override
  Future<void> write(String key, List<String> values) async {
    await (await SharedPreferences.getInstance()).setStringList(key, values);
  }

  @override
  Future<void> delete(String key) async {
    await (await SharedPreferences.getInstance()).remove(key);
  }
}

final emojiController = EmojiPanelController(
  store: SharedPreferencesDataStore(),
);
final emojiPanels = EmojiPanel.panels(controller: emojiController);

LayeredKeyboard(controller: controller, panels: emojiPanels);

// Optional: await emojiController.ready to know the recents have loaded.
```

### Clipboard panel

`KeyboardAction.cut()`, `copy()` and `paste()` work in the fields of
`LayeredKeyboardInput` and through `TextInputHandler` for every
`TextTarget`. Cut and copy need a selection and never work in an obscured
field, also while its text is shown; paste goes through the field's
formatters. In device output the three are Ctrl+X, Ctrl+C and Ctrl+V chords.
Cut, copy and paste still use the system clipboard on their own.

Give the input or the handler a `ClipboardPanelController` and what the
keyboard cuts or copies is kept there too, unless typing is private. Only
that is kept: the system clipboard is read only when the user pastes,
never on its own, because iOS asks the user and
Android shows a message on every read.

```dart
// Keep the controller and the map out of `build`.
final clipboard = ClipboardPanelController(store: SharedPreferencesDataStore());
final clipboardPanels = ClipboardPanel.panels(controller: clipboard);

LayeredKeyboardInput(
  clipboard: clipboard,
  keyboardBuilder: (context, details) => LayeredKeyboard(
    controller: details.controller,
    panels: clipboardPanels,
    toolbar: KeyboardToolbar(
      items: [
        KeyboardToolbarItem(
          semanticLabel: 'Clipboard',
          icon: KeyboardIcons.assignment,
          action: const KeyboardAction.openPanel(
            ClipboardPanel.defaultPanelId,
          ),
        ),
      ],
    ),
  ),
  child: child,
);
```

The panel is not built in by default; register it as above. It shows the
entries as cards in two columns under "Pinned" and "Recent" headers, each
card as tall as its text, showing at most five lines. Tapping a card
inserts its text into the focused field and leaves the panel open. A long
press starts selecting cards: in that mode a tap selects or deselects —
each card shows a circle at its trailing edge, filled with a check on the
selected ones — back or the close button leaves the mode with the panel
open, and the header deletes or pins the
selection at once — `removeAll`, `pinAll` and `unpinAll` on the controller
do the same for lists of your own, each saving and notifying once.
Pinning and deleting one card are custom semantics actions on the card too.
"Add", in the selecting header and under the empty text when there are no
entries, opens a panel above the keys where a preset text can be typed;
saving it keeps the text pinned in the panel, for inserting later and
again.

The header switch turns keeping off (`ClipboardPanelController.isEnabled`).
While off, nothing is kept and the panel shows what the clipboard does
with a button to turn it on again; pinned entries are kept and come back
when it is on. Cut, copy and paste through the system clipboard still
work. `clear()` stays on the controller, removing every unpinned entry.

Entries are stored as one JSON string each under
`ClipboardPanelController.storeKey`, and the on/off choice under
`ClipboardPanelController.enabledStoreKey`. Copying the same text again moves its
entry to the top and keeps its pin. Unpinned entries expire after
`maxAge` (one hour by default) and are capped at `maxEntries` (20), neither
of which applies to pinned entries. Texts over 10 000 characters are not
kept. A `TextInputHandler` used on its own takes the same `clipboard:`, and
`applyEventToController` its `isPrivate:` for a switch of your own, which
`applyAndCapitalize` fills in from the keyboard.

### Text editing panel

`TextEditingPanel` (id `TextEditingPanel.defaultPanelId`) is like
Gboard's: tall left and right keys move the cursor (holding one keeps
moving), ^ and ⌄ move between lines, **Select** toggles a mode where
the arrows extend the selection instead, and the side column selects
all, copies and pastes. The bottom row jumps to the start or end of
the line and deletes the previous word. Copy is dimmed while nothing
is selected, and disabled in obscured fields.

It is not built in by default; register it as above with
`panels: TextEditingPanel.panels()` and open it from a key or a toolbar
item (`KeyboardAction.openPanel(TextEditingPanel.defaultPanelId)`,
for example with `KeyboardIcons.textFields`). Every key dispatches
the matching `KeyboardAction`, so it works in `LayeredKeyboardInput`
fields, through a `TextInputHandler`, and as events for a host of its
own. Extending a selection uses the focused field's own selection
actions where it has one; elsewhere the same keys move the cursor.

### Menu panel

`MenuPanel` (id `MenuPanel.defaultPanelId`) lists what the keyboard
can open, in two columns of pill rows like Gboard's features menu:
Emoji, Text editing and Clipboard open their panels (register those
the same way; opening one that is not registered does nothing), Undo
and Redo dispatch their actions, and Private mode toggles the
controller's switch. One-handed, Resize, Floating, Theme and Font
have no behaviour yet, so they are shown dimmed and disabled, after
everything that works. The items are split over pages that swipe
sideways, with dots under them.

Register it with `panels: MenuPanel.panels()` alongside the panels it
opens, and open it from a key or a toolbar item
(`KeyboardAction.openPanel(MenuPanel.defaultPanelId)`, for example
with `KeyboardIcons.gridView`). Back from a panel it opened returns to
the menu.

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

final adjusted = KeyboardThemes.materialLight.copyWith(
  keyHeight: 48,
  keyShadowStyle: KeyShadowStyle.none,
);
```

`KeyboardThemes` has `materialLight`, `materialDark`, `iosLight`, `iosDark`,
`windowsLight`, `windowsDark` and `forPlatform`, which a keyboard without a
theme uses: the iOS and Windows themes on their platforms and the Material
ones elsewhere. The Material themes carry Gboard's colors and spacing.

To match your app, build a Material theme from its colors with
`KeyboardThemes.material(colors, brightness: ...)`, where `colors` is a
`KeyboardMaterialColors` filled from the host app's `ColorScheme` roles, or
generate one from a single seed with `KeyboardThemes.materialFromSeed(seed)`
(also available as `KeyboardTheme.fromSeed`): different seeds give different
themes. `KeyboardTheme.fromPalette` takes your own surface and accent
colors. Beyond colors, a theme carries the shapes (border radius per
key role, spacing, key height and padding), the keycap shadow
(`keyShadowStyle`, `keyElevation`, `keyShadowColor`), the fonts (key
and hint text styles), and sub-themes for popups (colors, radius,
blur, gap, and item size/padding/margin), focus, regions and
suggestions. Motion is themed too: `KeyboardMotionTheme` holds the
durations for key press and release, the slide-down label, panel
open/close, the key-area resize, popup entrances, bar color changes
and the suggestion swap, each falling back to its built-in value
when unset — so a preset keeps today’s feel until a host slows or
snappies part of it. The slide-to-alternate distance is a keyboard
parameter (`alternateSlideThreshold`, before scaling), like
`longPressDuration`.

The menu's **Appearance** item opens the appearance panel
(`AppearancePanel`), like Gboard's and WMKeyboard's: tabs for Themes,
Icons, Emoji and Fonts in one panel. Each tab pages through its choices
two at a time, side by side like the menu — themes as little keyboard
previews in their own colors, icon packs as glyph samples, emoji fonts
as faces, fonts as a pangram in the font — and applies the tapped one
through your callback. Register it with
`AppearancePanel.panels(onThemeSelected: ..., onFontSelected: ..., ...)`
like the clipboard panel, and pass your own options to offer seed or
app-color themes and fonts the app bundles alongside the built-ins. A
tab with no callback is disabled. One key can differ from the rest with
`KeyBinding.themeOverride`, or
with `LayeredKeyboardKey.theme` when you build the key yourself; both are
scaled to the keyboard width the way the keyboard theme is.

## Emulated devices and sensors

`EmulatedDevices` models the hardware an app can stand in for, and device keys
and sensors drive it. Read the device state, and a later HID package can carry
it to another computer.

### Devices

`EmulatedDevices` models a keyboard, and optionally a mouse, a gamepad and a
multi-touch touchpad, as real hardware: each keeps a state, emits an edge only
on a real change, and maps onto a HID report later. Pass it to a controller,
which attaches its own `EmulatedInputSource`:

```dart
final devices = EmulatedDevices(
  mouse: const EmulatedMouseConfig(buttons: 5),
  gamepad: const EmulatedGamepadConfig(),
  touchpad: const EmulatedTouchpadConfig(widthMm: 100, heightMm: 65),
);
final keyboard = LayeredKeyboardController(
  keymap: myKeymap,
  devices: devices, // output defaults to KeyboardOutput.emulatedDevices
);
```

Presses are reference counted per source and analog axes are owned by the
source that moved them last, so two controls, or the two halves of a split
gamepad, do not disturb each other. Read a snapshot from
`devices.keyboard.state`, `devices.mouse!.state`, `devices.gamepad!.state` and
`devices.touchpad!.state`, or listen to every edge with
`devices.addEventListener`. `devices.releaseAll()` releases everything and
recentres every axis; the keyboard does it when the app pauses, goes inactive
or hidden, and a controller releases what it holds when it is disposed.

`ConsumerKeys` and `SystemKeys` name HID usages that Flutter puts on the
Keyboard page, such as volume and power, and `emulatedKeyLabel` gives a key a
label and a spoken name in release builds, where `debugName` is null.

### Where actions go

`KeyboardOutput` decides where text-capable actions go: `textInput` (the
default without devices) to the text path, `emulatedDevices` (the default with
devices) to the devices as physical keys, and `both` to both: text on taps and
repeats, devices on presses and releases. Explicit device actions always go to
the devices. A `LayeredKeyboardInput` in `emulatedDevices` output leaves its
text field alone, because the keys belong to another computer; `both` types in
the field too.

### Typing on the host: characters and text

A keyboard reports key positions, not characters, so the controllers turn a
character into the keys that type it only when they know the host's layout:

```dart
final devices = EmulatedDevices(
  keyboard: const EmulatedKeyboardConfig(
    hostLayout: HostKeyboardLayout.us, // the one layout built in
  ),
);
```

With a layout, `character` keys and `MacroAction` text type on the host, one
character at a time, with Shift around a character that needs it. A `.` is the
period key, `!` is Shift and `1`, `A` is Shift and `A`, and `hi!` types three
characters in turn. Implement `HostKeyboardLayout` for another layout; anything
that needs more than Shift, such as AltGr for `€`, is a character the layout
cannot type yet.

- A character the layout cannot type drops that key, with a debug warning. A
  macro with one such character sends nothing at all, so the host never sees
  half of it.
- Case is the host's: hold Shift for capitals. A Shift tap latches on the
  on-screen keyboard too, since it holds no host key by the time the next
  character goes out. Caps Lock never adds Shift, because the host already
  flips the letter; with `both`, locking it by the Shift key locks the host too.
  A macro types exactly what it says.
- A character key types when it is lifted, like the text key it is, so it keeps
  its press preview, alternates and slide. Nothing goes to the host while the
  finger is down, so a press cannot type twice or make the host repeat.

### Device keys

Use the device actions for keys that are real inputs:

```dart
// In a keymap:
KeyBinding(action: KeyboardAction.key(PhysicalKeyboardKey.keyW), label: 'W'),
KeyBinding(action: KeyboardAction.mouseButton(MouseButton.left), label: 'L'),
KeyBinding(action: KeyboardAction.gamepadButton(GamepadButton.south), label: 'A'),
KeyBinding(
  action: KeyboardAction.keyChord([
    PhysicalKeyboardKey.controlLeft,
    PhysicalKeyboardKey.keyC,
  ]),
  label: 'Ctrl+C',
),
```

- Structural keys map to real keys in device output: enter, backspace, tab,
  space, the arrows, home, end, page up and down, Caps Lock, Shift and the
  modifiers. Select all, undo and redo become Ctrl chords, which assumes a
  Windows or Linux host.
- In device output, character keys have no meaning until
  `EmulatedKeyboardConfig.hostLayout` says what layout the host is set to; see
  [Typing on the host](#typing-on-the-host-characters-and-text). Layers and
  panels still work, since they act on the keyboard.
- A device key stays pressed while the finger is down, even when it slides off
  the key, and releases once on lift. There is no repeat, long press or press
  preview. Each press records what it sent, so the release is exact across
  layer, Shift and output changes.
- Host Caps Lock LEDs drive the indicators: read `controller.isCapsLockShown`
  instead of `isCapsLocked` for display. Pausing the app releases everything
  held.

### Sensors

A sensor is a control that is not a key: a touchpad, a stick, a wheel, a knob.
As with the encoders of a ZMK keyboard, installing one and giving it a job are
two things. `KeyboardKeymap.sensors` lists the hardware by region id, and each
layer says in `sensorBindings` what it does there:

```dart
const volume = StepBinding(
  increase: KeyboardAction.key(ConsumerKeys.volumeUp),
  decrease: KeyboardAction.key(ConsumerKeys.volumeDown),
);
const tracks = StepBinding(
  increase: KeyboardAction.key(ConsumerKeys.scanNext),
  decrease: KeyboardAction.key(ConsumerKeys.scanPrevious),
);

final keymap = KeyboardKeymap(
  name: 'media',
  defaultLayerName: 'base',
  layouts: const {'media': mediaLayout},
  sensors: const {
    'dial': RotaryEncoderSensor(pressKey: KeyId('dialPress')),
  },
  layers: const {
    'base': KeyboardLayer(
      name: 'base',
      layoutId: 'media',
      bindings: {
        KeyId('dialPress'): KeyBinding(
          action: KeyboardAction.holdTap(
            tap: KeyboardAction.key(ConsumerKeys.mute),
            hold: KeyboardAction.layerMomentary('fn'),
          ),
        ),
      },
      sensorBindings: {'dial': volume},
    ),
    'fn': KeyboardLayer(
      name: 'fn',
      layoutId: 'media',
      bindings: {},
      sensorBindings: {'dial': tracks},
    ),
  },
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
gamepad, an auxiliary axis must be declared in `EmulatedGamepadConfig`, and the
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
    threeFingerLeft: KeyboardAction.key(ConsumerKeys.scanPrevious),
    threeFingerRight: KeyboardAction.key(ConsumerKeys.scanNext),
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
the gestures to the host. That one needs an `EmulatedTouchpadConfig`, the others
an `EmulatedMouseConfig`.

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
    pressKey: KeyId('l3'),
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
    pressKey: KeyId('stickPress'),
  ),
},
sensorBindings: const {'stick': MotionBinding.mouse()},
```

`MotionBinding.mouse()` moves the pointer with a TrackPoint-like
transfer curve: the finger's displacement from its down point is the force,
`PointingStickCurve` maps it to a speed in logical pixels per second, and the
motion is integrated over the emulation clock. The curve has a dead zone, a
constant plateau for precise aiming, then a ramp to a cap;
`PointingStickCurve.standard`, `.precise` and `.fast` are presets.
`negativeInertia` sharpens starts and stops, a short tap without motion presses
the `pressKey`, for a left click for example, and `scrollPixelsPerDetent` sets
the travel of one wheel detent. `MotionBinding.scroll()` scrolls without a
button.

With `MiddleButtonScrolling.onDevice` (the default) the middle button is
intercepted: holding it turns stick motion into wheel and pan detents, and
releasing it without motion sends a middle click. The click waits for the
release, and a middle drag is not possible. `MiddleButtonScrolling.byHost`
leaves the middle button to the host, which may scroll on it itself (libinput,
TPMiddle).

With a `DirectionBinding` the keyboard dims, a round pad appears around the
finger, and the direction repeats, faster the further the finger is.
`DirectionRepeat.hold` holds the keys in device output and lets the host repeat
them, while `DirectionRepeat.pulsed`, the default of this sensor, taps them
again and again. Distances are unscaled logical pixels, so the same finger
travel behaves the same at any keyboard width.

#### D-pad

`DPadSensor` splits into 4 or 8 sectors by angle, with an optional centre
button:

```dart
sensors: const {
  'pad': DPadSensor(directions: 8, pressKey: KeyId('ok')),
},
bindings: const {
  KeyId('ok'): KeyBinding(action: KeyboardAction.enter()),
},
sensorBindings: const {'pad': DirectionBinding.arrows()},
```

A sector runs its direction's action, such as an arrow or a direction of the
gamepad's hat with `DirectionBinding.hat()`. A diagonal in 8-way mode holds two
of them, or runs its own action, such as `upRight`. In text output the actions
repeat with the keyboard's `repeatConfig` timing; in device output they stay held
so the host repeats them. Sliding into another sector switches at once, and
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
  'volume': RotaryEncoderSensor(pressKey: KeyId('mute')),
  'balance': KnobSensor(initialValue: 0.5, originValue: 0.5, label: 'PAN'),
  'light': SliderSensor(axis: Axis.horizontal, steps: 10),
},
sensorBindings: const {
  'volume': StepBinding(
    increase: KeyboardAction.key(ConsumerKeys.volumeUp),
    decrease: KeyboardAction.key(ConsumerKeys.volumeDown),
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
with `jumpsToTouch`.

To put one in a key's place, use `RowRegion`:

```dart
KeyboardLayer.rows(
  'media',
  [
    [KeyBinding.char('a'), const RowRegion('volume'), KeyBinding.char('b')],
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

The button can sit among the letters, as a [region between
keys](#regions-between-keys) or in a key's place with `RowRegion`, where it is as
large as the keys beside it. Give it an `icon` or a `label` to show what it
opens; without one it has three dots. A layer's binding can show another one:

```dart
final keymap = UsEnKeymap.defaultKeymap.withFloatingRegion(
  const FloatingRegion('edit', between: [KeyId('g'), KeyId('v')], size: 0.8),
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

`KeyboardTheme.region` styles them. Without it, the colours come from the key
theme, with the primary key's colour as the accent:

```dart
KeyboardThemes.materialDark.copyWith(
  region: const KeyboardRegionTheme(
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
- `hintBuilder` draws the corner hint; `hintLabel: ''` hides it.
  `hintAlignment` puts it on the left, in the center or on the right, for one key
  or, on `KeyboardTheme`, for all of them.
- `caption` writes a small name under a label, such as `gamma` under `γ`.

The label stays centered. A hint or caption that would touch it shrinks, and is
left out if it would become unreadable.

To wrap or replace whole keys, use `keyBuilder`:

```dart
LayeredKeyboard(
  controller: keyboard,
  keyBuilder: (context, definition, child) => definition.label == '?'
      ? Tooltip(message: 'Help', child: child)
      : child,
);
```

## Laying out keys yourself

For layouts that rows cannot express, put `LayeredKeyboardKey` widgets under a
`LayeredKeyboardHost`, which supplies their settings and popups:

```dart
LayeredKeyboardHost(
  controller: keyboard,
  theme: KeyboardThemes.materialLight,
  child: SizedBox(
    height: 52,
    child: Row(
      children: [
        for (final letter in ['x', 'y', 'z'])
          Expanded(
            child: LayeredKeyboardKey(definition: KeyBinding.char(letter)),
          ),
      ],
    ),
  ),
);
```

Hosted keys share the controller's pressed state. `pressedKeys` is a read-only
`ValueListenable<Set<KeyBinding>>` of the keys that are down, so a custom
header or a row of your own can mirror the grid:

```dart
ValueListenableBuilder<Set<KeyBinding>>(
  valueListenable: keyboard.pressedKeys,
  builder: (context, pressed, _) => Text('${pressed.length} down'),
);
```

## Other options

| Option                  | Use                                              |
| ----------------------- | ------------------------------------------------ |
| `bodyUnits`             | Least height of the key area, in layout units    |
| `panels`                | Panels that keys and toolbar items can open      |
| `enableFocusNavigation` | Move between keys with a remote or D-pad         |
| `shapeHitPolicy`       | Where a touch outside a shaped key goes          |
| `textInputAction`       | Show search, send, done and so on on Enter       |
| `semanticLabelBuilder`  | Your own spoken key names                        |
| `revealCursor`          | Whether typing scrolls the field to the cursor   |
| `tapRegionGroupId`      | Keep focus in an editor with its own `TapRegion` |
| `dimOnAlternatePopup`   | Whether alternates dim the keyboard              |
| `alternatePopupOrientation` | Row grid or column for alternates popups    |
| `enableAlternateSlide`  | Slide down on a key to type its first alternate   |
| `enableKeyPressAnimation` | Keys sink when pressed and follow a slide       |

## Limitations

- No built-in suggestion engine or autocorrect, no glide typing and no
  autofill. The suggestion strip and a `WordComposer` are seams for your
  own engine.
- `LayeredKeyboardInput` works with Flutter text fields and other
  `TextInputClient`s. Its keys cannot be focused with a remote or D-pad;
  a keyboard you place yourself can (`enableFocusNavigation`).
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
- The only host keyboard layout is US QWERTY. A character it cannot type, such
  as an accented letter behind the alternates, is dropped from device output.
  Use `KeyboardOutput.both` when you still need text.
- Pointer acceleration and wheel handling are the host's, so the feel differs
  between apps and systems. The touchpad's own acceleration is off by default.

## Roadmap

[ROADMAP.md](https://github.com/karnadii/flutter_layered_keyboard/blob/main/ROADMAP.md)
lists what shipped and what is planned, such as HID transports,
autocorrect and more panels.

## Example

[`example/`](https://github.com/karnadii/flutter_layered_keyboard/tree/main/example)
shows ordinary fields, typing with your own wiring, ZMK-style layers and a teaching keymap for them, a math keyboard with a
functions panel, D-pad navigation, a phone keypad, and the emulated devices
with their sensors: a ThinkPad-style touchpad and pointing stick, knobs and
sliders, a radial menu, a gamepad, and an HHKB-style board with its Fn
layer, stick and mouse buttons (wide screens only).

## License

[MIT](LICENSE)
