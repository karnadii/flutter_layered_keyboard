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

> **Pre-release.** The API may still change in breaking ways.

## Screenshots

The keyboard itself, in four of the built-in themes:

|                                                               |                                                             |
| ------------------------------------------------------------- | ----------------------------------------------------------- |
| ![Light, Gboard-style](screenshots/keyboard_gboard_light.png) | ![Dark, Gboard-style](screenshots/keyboard_gboard_dark.png) |
| ![Light, iOS-style](screenshots/keyboard_ios_light.png)       | ![Dark, iOS-style](screenshots/keyboard_ios_dark.png)       |

A dark Material-style theme is also included:

![Dark, Material-style](screenshots/keyboard_material_dark.png)

## What it does

- Replaces the device keyboard for your app's text fields, with an option to
  switch back.
- Layers: switch, hold, toggle, one-shot, transparent and conditional.
- Hold-tap keys, macros and separate shifted symbols.
- Press previews, long-press alternates, key repeat, swipe on Backspace to
  delete words, slide on the spacebar to move the cursor.
- Typing into a `TextEditingController`, with auto-capitalization.
- Themes modelled on Gboard, iOS, Windows and Material 3.
- Toolbar with layout tabs and buttons.
- Any widget as a key label.
- Screen reader labels and D-pad focus navigation.
- Built-in layouts chosen from the field type: US English letters, email, URL,
  password, phone, numeric, date/time and a compact digit pad.
- Keymaps for programming, a calculator and navigation.

## Install

Add the pre-release:

```sh
flutter pub add flutter_layered_keyboard:^0.1.0-dev.1
```

Requires Flutter 3.47 or later. The built-in icons use the Material icon font,
so your `pubspec.yaml` also needs:

```yaml
flutter:
  uses-material-design: true
```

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
  number and phone fields get a digit pad, and obscured fields get a number row.
  Enter shows the field's action, passwords have no press previews, and
  capitalization follows the field.
- The system back button and Escape close the keyboard first.
- A field with `keyboardType: TextInputType.none` shows no keyboard, so a custom
  editor can drive its own `LayeredKeyboard`.

### Layouts by field type

| Field                                                    | Layout                              |
| -------------------------------------------------------- | ----------------------------------- |
| `text`, `name`, `streetAddress`, `multiline`             | US English letters                  |
| `emailAddress`, `twitter`                                | Letters with `@` and domain endings |
| `url`, `webSearch`                                       | Letters with `/` and domain endings |
| Obscured fields, `visiblePassword`                       | Letters with a number row           |
| `number` with `decimal` or `signed`                      | Decimal or signed pad               |
| Other `number` fields, numeric passwords, one-time codes | Digit pad                           |
| `phone`                                                  | Phone pad                           |
| `datetime`                                               | Date and time pad                   |

`DefaultKeymapResolver` has one slot per layout, so you can replace just the
letters layout and keep the rest. Pass your resolver as `resolveKeymap`, or set a
keymap on a subtree with `LayeredKeyboardInputOptions`.

**Autofill:** the keyboard cannot read saved passwords, SMS codes or the device's
suggestion bar. If a field needs platform autofill, wrap it in
`LayeredKeyboardInputOptions.system(child: field)`. A one-time code field gets
the digit pad when it uses `keyboardType: TextInputType.number` and
`AutofillHints.oneTimeCode`; a text code field keeps the letters layout.

Mount only one `LayeredKeyboardInput`, because Flutter has one text input
control for the whole app.

## Options per field

The options nearest to a field apply to it.

```dart
// Another layout.
LayeredKeyboardInputOptions(
  keymap: ProgrammerKeymap.defaultKeymap,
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
    theme: KeyboardThemes.gboardDark,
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

`LayeredKeyboardInput.of(context)` gives `show`, `hide`, `isVisible` and
`height`.

## Driving a keyboard yourself

For an editor that is not a text field, such as a calculator display or a math
editor, place a `LayeredKeyboard` where you want it and handle its events.

```dart
final keyboard = LayeredKeyboardController(
  keymap: CalculatorKeymap.defaultKeymap,
  onKeyEvent: (event) => handler.applyEventToController(display, event),
);

LayeredKeyboard(controller: keyboard);
```

`TextInputHandler` writes to the `TextEditingController` directly, so a field's
formatters and `onChanged` do not run. If the controller belongs to a
`TextField`, give the field `keyboardType: TextInputType.none` so that the
device keyboard stays closed.

## Text targets

`TextTarget` is the text side of an editor. A keyboard, a composer or a
suggestion engine reads and edits it without knowing what is behind it. Two
adapters ship:

- `TextEditingControllerTarget` edits a plain `TextEditingController`.
- `TextInputClientTarget` edits the focused field of `LayeredKeyboardInput`
  through its `TextInputClient`, so the field's `inputFormatters`, `onChanged`
  and other callbacks run and its controller is never written directly.
  `LayeredKeyboardInput.textTargetOf(context)` gives a
  `ValueListenable<TextTarget?>` that follows focus changes.

```dart
final target = LayeredKeyboardInput.textTargetOf(context)?.value;
target?.setComposing('hello');
target?.commitText('hello ');
```

`TextTargetHints` describes the field: its input type, whether it is obscured
and whether suggestions may learn from it. An editor that is not a text field
implements `TextTarget` itself.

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

`TextInputHandler` and `LayeredKeyboardInput` run the same composer: pass the
handler a `wordComposer:` and it applies to both a plain controller and the
focused field. Each key reaches the field as one update, so its formatters and
callbacks run once. `TextTargetHints` tells the composer what the field
accepts: obscured fields, fields with autocorrect off and non-prose input types
such as email or number get no word work and no double-space period.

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

| ZMK         | Key                            | Effect                               |
| ----------- | ------------------------------ | ------------------------------------ |
| `&to`       | `KeyDefinition.layerTo`        | Change the base layer                |
| `&mo`       | `KeyDefinition.layerMomentary` | Layer on while held                  |
| `&tog`      | `KeyDefinition.layerToggle`    | Layer on or off                      |
| `&sl`       | `KeyDefinition.layerSticky`    | Layer on for the next key            |
| `&trans`    | `KeyDefinition.transparent`    | Show the key of the layer below      |
| `&none`     | `KeyDefinition.noop`           | Blank key                            |
| `&lt` `&mt` | `KeyDefinition.holdTap`        | One action on tap, another on hold   |
| macro       | `KeyDefinition.macroSequence`  | Several actions from one tap         |
| tri-layer   | `ConditionalLayer`             | A layer on while other layers are on |

A transparent key falls through to the same position in the layer below. Give
it an id, `KeyDefinition.transparent(id: KeyId('space'), flex: 5)`, to find the
key with that id instead, so layers can arrange their rows differently; the
slot's `flex` then sets the width. `space`, `enter`, `backspace` and `shift`
have ids already, and any key can get one with `copyWith(id: ...)`.

## Writing a keymap

```dart
final keymap = KeyboardKeymap(
  name: 'editor',
  defaultLayerName: 'base',
  conditionalLayers: const [
    ConditionalLayer(ifLayers: {'lower', 'raise'}, thenLayer: 'adjust'),
  ],
  layers: {
    'base': KeyboardLayer(
      name: 'base',
      rows: [
        [
          KeyDefinition.char('q', hintLabel: '1'),
          KeyDefinition.char(
            'e',
            alternates: [KeyAlternate.char('é'), KeyAlternate.char('è')],
          ),
          KeyDefinition.char(',', shifted: ';'),
        ],
        [
          const KeyDefinition.shift(),
          KeyDefinition.holdTap(
            label: 'space',
            tap: const KeyboardAction.space(),
            hold: const KeyboardAction.layerMomentary('lower'),
            role: KeyRole.space,
            flex: 4,
          ),
          KeyDefinition.layerSticky('raise', label: 'SYM'),
          const KeyDefinition.backspace(),
        ],
      ],
    ),
    'lower': KeyboardLayer(
      name: 'lower',
      rows: [
        [
          KeyDefinition.char('1'),
          KeyDefinition.char('2'),
          KeyDefinition.macroSequence(const [
            KeyboardAction.character('()'),
            KeyboardAction.arrowLeft(),
          ], label: '()'),
        ],
        const [
          KeyDefinition.transparent(flex: 1.5),
          KeyDefinition.transparent(flex: 4),
          KeyDefinition.transparent(flex: 1.5),
          KeyDefinition.transparent(flex: 1.5),
        ],
      ],
    ),
    'raise': KeyboardLayer(
      name: 'raise',
      rows: [
        [KeyDefinition.char('!'), KeyDefinition.char('@')],
        const [KeyDefinition.enter()],
      ],
    ),
    'adjust': const KeyboardLayer(
      name: 'adjust',
      rows: [
        [KeyDefinition.noop(), KeyDefinition.backspace()],
      ],
    ),
  },
);
```

Keys take their width from `flex`. `KeyboardLayer` and `KeyboardKeymap` have
`copyWith` and `mapKeys` to derive one layout from another.

## Toolbar

`KeyboardToolbar` is one strip above the keys, with layout tabs on one side and
buttons on the other.

```dart
LayeredKeyboard(
  controller: keyboard,
  // Keeps one height for keymaps with different row counts.
  rowCount: 4,
  toolbar: ValueListenableBuilder<UndoHistoryValue>(
    valueListenable: undoController,
    builder: (context, history, _) => KeyboardToolbar(
      tabs: const [
        KeyboardToolbarTab.keymap(UsEnKeymap.defaultKeymap, label: 'ABC'),
        KeyboardToolbarTab.keymap(
          CalculatorKeymap.defaultKeymap,
          icon: KeyboardIcons.calculator,
          semanticLabel: 'Calculator',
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
          onPressed: startVoiceInput,
        ),
      ],
    ),
  ),
);
```

A button has either an `action`, which reaches `onKeyEvent` like a key, or an
`onPressed` callback. For undo and redo, give the same `UndoHistoryController`
to the text field and to the handler. Speech recognition is up to your app.

## Themes

```dart
final fromSeed = KeyboardTheme.fromSeed(
  seedColor: const Color(0xFF6750A4),
  brightness: Brightness.dark,
);

final adjusted = KeyboardThemes.gboardLight.copyWith(
  keyHeight: 48,
  keyShadowStyle: KeyShadowStyle.none,
);
```

`KeyboardThemes` has `gboardLight`, `gboardDark`, `iosLight`, `iosDark`,
`materialLight`, `materialDark`, `windowsLight`, `windowsDark` and
`forPlatform`. `KeyboardTheme.fromPalette` takes your own surface and accent
colors. One key can differ from the rest with `KeyDefinition.themeOverride`.

## Haptics and sound

`feedback` on `LayeredKeyboardInput` or `LayeredKeyboard` receives every touch
interaction. The default is a haptic pulse; `KeyboardFeedback.none` does
nothing. The package ships no audio. To add sound, implement `KeyboardFeedback`:

```dart
class ClickFeedback implements KeyboardFeedback {
  const ClickFeedback();

  @override
  void perform(KeyboardFeedbackType type, KeyDefinition key) {
    const KeyboardHapticFeedback().perform(type, key);
    if (type == KeyboardFeedbackType.press) {
      SystemSound.play(SystemSoundType.click);
    }
  }
}

LayeredKeyboardInput(feedback: const ClickFeedback(), child: child);
```

`SystemSound` plays nothing on the web. For your own sounds, play them from
`perform` with an audio package.

## Custom key content

A key or alternate can draw any widget, such as a formula typeset with
[`katex`](https://pub.dev/packages/katex) from your app:

```dart
KeyDefinition(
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
  theme: KeyboardThemes.gboardLight,
  child: SizedBox(
    height: 52,
    child: Row(
      children: [
        for (final letter in ['x', 'y', 'z'])
          Expanded(
            child: LayeredKeyboardKey(definition: KeyDefinition.char(letter)),
          ),
      ],
    ),
  ),
);
```

## Other options

| Option                  | Use                                              |
| ----------------------- | ------------------------------------------------ |
| `enableFocusNavigation` | Move between keys with a remote or D-pad         |
| `textInputAction`       | Show search, send, done and so on on Enter       |
| `modifierBar`           | A `ModifierIndicatorBar` of modifiers and layers |
| `semanticLabelBuilder`  | Your own spoken key names                        |
| `revealCursor`          | Whether typing scrolls the field to the cursor   |
| `tapRegionGroupId`      | Keep focus in an editor with its own `TapRegion` |
| `dimOnAlternatePopup`   | Whether alternates dim the keyboard              |

## Limitations

- No word suggestions, autocorrect, glide typing or autofill.
- `LayeredKeyboardInput` works with Flutter text fields and other
  `TextInputClient`s. Its keys cannot be focused with a remote or D-pad.
- On Android, the keyboard behaviour of `LayeredKeyboardInput` is covered by
  widget tests only; it has not been tried on a device.
- The only language layout included is US English.
- Built-in key names and screen reader announcements are in English.
  `semanticLabelBuilder` renames keys, but not announcements such as "Caps Lock
  on".

## Roadmap

Planned work, including suggestions, emoji and irregular layouts, is in
[ROADMAP.md](ROADMAP.md). None of it is implemented yet.

## Example

[`example/`](example) shows ordinary text fields, typing with your own wiring, ZMK-style layers, a math
keyboard and D-pad navigation.

## License

[MIT](LICENSE)
