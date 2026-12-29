# flutter_layered_keyboard

[![pub package](https://img.shields.io/pub/v/flutter_layered_keyboard.svg)](https://pub.dev/packages/flutter_layered_keyboard)
[![CI](https://github.com/karnadii/flutter_layered_keyboard/actions/workflows/ci.yml/badge.svg)](https://github.com/karnadii/flutter_layered_keyboard/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

[Web demo](https://karnadii.github.io/flutter_layered_keyboard/) ·
[API reference](https://pub.dev/documentation/flutter_layered_keyboard/latest/)

An on-screen keyboard engine for Flutter. Layouts are sets of layers, modelled
after [ZMK](https://zmk.dev) keyboard firmware: hold-tap, macros, behaviors,
conditional layers, custom geometry, and hardware sensors.

Put `LayeredKeyboardInput` around your app and every `TextField` uses it instead
of the system keyboard (in-app only — not an OS-wide IME). Or embed
`LayeredKeyboard` directly to drive custom editors, testers, keymap editors,
or emulated HID devices.

> **Pre-1.0.** APIs may still change in breaking ways between minor releases.
> Pin an exact version if stability matters to you.

## Screenshots

| | |
| --- | --- |
| ![Pointing stick between the letters](screenshots/pointing-stick-keyboard.jpg)<br>**Pointing stick** — push to move the pointer, hold Fn for numbers and symbols. | ![Pointing stick pushed](screenshots/pointing-stick-open.jpg)<br>**Stick pushed** — arrow pad opens around the nub. |
| ![Knob and slider scene](screenshots/knob-and-slider.jpg)<br>**Knobs & sliders** — rotary encoders, knobs and sliders. | ![Typing keyboard with stick and edit menu](screenshots/typing-keyboard.jpg)<br>**Typing + sensors** — pointing stick and radial edit menu between keys. |
| ![ThinkPad-style touchpad](screenshots/touchpad_thinkpad.png)<br>**Touchpad** — matte multi-touch pad with three trapezoid buttons. | ![Gamepad with symmetric sticks](screenshots/gamepad-symmetric-sticks.jpg)<br>**Gamepad** — dual sticks, triggers, D-pad and buttons. |

## Companion packages

The core stays lean (`flutter`, `collection`, `material_symbols_icons` only —
no Material/Cupertino widgets, no plugins, no large data). Optional features
live in companion packages built on the core's public libraries:

| Package | What it adds |
| --- | --- |
| [`flutter_layered_keyboard_panels`](https://pub.dev/packages/flutter_layered_keyboard_panels) | Emoji picker & search, clipboard history, text editing, menu, language picker, appearance panel. |
| [`flutter_layered_keyboard_languages`](https://pub.dev/packages/flutter_layered_keyboard_languages) | 37-language catalog: letter and field keymaps, translated keyboard words, and five script composers (Hangul, dead keys, Telex, romaji, pinyin). |
| [`flutter_layered_keyboard_devices`](https://pub.dev/packages/flutter_layered_keyboard_devices) | Stateful emulated HID devices (keyboard, mouse, gamepad, touchpad) behind `DeviceOutput`. |
| [`flutter_layered_keyboard_haptics`](https://pub.dev/packages/flutter_layered_keyboard_haptics) | Android & iOS vibration feedback with its own mode and strength. |
| [`flutter_layered_keyboard_kle`](https://pub.dev/packages/flutter_layered_keyboard_kle) | Import & export [keyboard-layout-editor.com](https://www.keyboard-layout-editor.com/) JSON (rotations, stepped keys, legends). |
| [`flutter_layered_keyboard_ergo`](https://pub.dev/packages/flutter_layered_keyboard_ergo) | Ergogen-style placement in millimetres (Dart or YAML), plus curved path zones. |

## What you wire yourself

The core provides the widgets, state engine, and seams; your app owns the text,
data, and platform services behind them:

- **Text & storage**: `TextEditingController` / `TextTarget` and `KeyboardDataStore` (files, preferences, sync).
- **Suggestions**: supply a `SuggestionProvider`; the core renders the strip and manages the session.
- **Panels & devices**: register panels from `flutter_layered_keyboard_panels` (or your own via `panel_kit.dart`), and pass `EmulatedDevices.attach()` from `flutter_layered_keyboard_devices` (or your own `DeviceOutput`).
- **Fonts & feedback**: bundle your own text/emoji fonts, and plug in `flutter_layered_keyboard_haptics` or a custom `KeyboardFeedback`.

## Install

```sh
flutter pub add flutter_layered_keyboard:^0.7.0-dev.1
```

Requires **Flutter >=3.44.0** (Dart `^3.12.0`). Rounded Material Symbols bundle
automatically via `material_symbols_icons`. `KeyboardIcons.inStyle` gives them in
the outlined or sharp style, and `iconResolver` remaps icons at render time. Add
`material_symbols_icons` to your own app to use its other glyphs.

## Quick start

### 1. Replace the keyboard for every `TextField`

```dart
MaterialApp(
  builder: (context, child) => LayeredKeyboardInput(child: child!),
  home: const HomePage(),
);
```

Ordinary `TextField`s now open the layered keyboard, push `Scaffold` up via
`MediaQuery.viewInsets`, run `inputFormatters` / `onChanged` / `onSubmitted`,
pick a layout by `keyboardType` (text, email, URL, password, phone, numeric,
date/time), and close on Back / Escape. Use `LayeredKeyboardInputOptions` to
customize per-field behavior or opt a field back into the system keyboard.

### 2. Drive a keyboard directly with a controller

```dart
final controller = LayeredKeyboardController(
  keymap: UsEnKeymap.standard,
);

// Wire to a TextEditingController (or any TextTarget):
final attachment = controller.attachTarget(
  TextEditingControllerTarget(textController, focusNode: focusNode),
  capitalization: TextCapitalization.sentences,
);

// Render the keyboard:
LayeredKeyboard(
  controller: controller,
  theme: KeyboardTheme.materialLight,
);
```

## Recipes

### PIN / digits-only entry

```dart
LayeredKeyboardInputOptions(
  keymap: DigitPadKeymap.standard,
  child: TextField(keyboardType: TextInputType.number),
)
```

`DigitPadKeymap.shuffled()` randomizes the digits for PIN fields, and
`DigitPadKeymap.withDigits` lays out any ten-digit order; Backspace and Enter
stay in their places.

### Kiosk mode (no dismiss, no switch to system keyboard)

```dart
LayeredKeyboardInput(
  behavior: const KeyboardBehavior(showDismissKey: false),
  showKeyboardSwitch: false,
  child: child,
)
```

### TV / D-pad focus navigation

```dart
LayeredKeyboard(
  controller: controller,
  behavior: const KeyboardBehavior(enableFocusNavigation: true),
)
```

With `LayeredKeyboardInput(enableDpadTyping: true)`, a field keeps focus while
the D-pad or arrow and Select/Enter/A keys move around the on-screen keyboard
and type.

### Emulated HID devices (PC remote / gamepad)

```dart
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard_devices/flutter_layered_keyboard_devices.dart';

final devices = EmulatedDevices(
  mouse: const EmulatedMouseConfig(buttons: 5),
  gamepad: const EmulatedGamepadConfig(),
);
final controller = LayeredKeyboardController(
  keymap: myGamepadKeymap,
  deviceOutput: devices.attach(),
);
devices.addEventListener((event) {
  // Forward EmulatedKeyEvent, MouseMotionEvent, GamepadAxisEvent, etc.
});
```

## Core concepts

### Layers & ZMK actions

`Keymap` holds named `KeyboardLayer`s and optional `ConditionalLayer` rules
(tri-layers). Keys bind to `KeyboardAction`s:

- **Layers**: `layerTo` (`&to`), `layerMomentary` (`&mo`), `layerToggle` (`&tog`), `layerSticky` (`&sl`), `transparent` (`&trans`).
- **Dual-function & macros**: `holdTap` (`&lt` / `&mt`, tap-preferred or hold-preferred, `requirePriorIdle`), `macro`, `macroSequence`, `delay`, `oneShotModifier`, `multiTap`.
- **Combos**: `Keymap.combos` — a `KeyCombo` fires one binding when several keys are pressed together, resolving before key behaviors and hold-taps.
- **Behaviors**: `KeyboardAction.behavior(...)` with built-in `TapDanceBehavior` (`&td`) and `ModMorphBehavior` (`&mm`), or your own `KeyBehavior`.
- **Editing & navigation**: `character`, `backspace`, `deleteWord`, `enter`, `space`, `shift`, `capsLock`, `arrow*`, `home`/`end`, `pageUp`/`pageDown`, `selectAll`, `undo`/`redo`, `cut`/`copy`/`paste`.
- **Devices & panels**: `deviceKey`, `mouseButton`, `gamepadButton`, `dPad`, `openPanel`, `closePanel`, `dismissKeyboard`, `custom`.

```dart
final keymap = Keymap(
  name: 'custom',
  layers: [
    KeyboardLayer.rows('letters', [
      [KeyBinding.character('q'), KeyBinding.character('w'), KeyBinding.character('e')],
      [
        KeyBinding(
          label: '123',
          action: const KeyboardAction.layerMomentary('numbers'),
        ),
        KeyBinding.space(),
        KeyBinding.backspace(),
      ],
    ]),
    KeyboardLayer.rows('numbers', [
      [KeyBinding.character('1'), KeyBinding.character('2'), KeyBinding.character('3')],
      [const KeyBinding.transparent(), KeyBinding.space(), KeyBinding.backspace()],
    ]),
  ],
);
```

### Layouts, shapes & key groups

`KeyboardLayer.rows(...)` is shorthand for a `KeyboardLayout` tree. Build trees
directly with `RowNode`, `ColumnNode`, `GridNode`, `ScrollNode` (scrolling or
paged strips), `CanvasNode` (free placement & rotation in key units),
`KeySlot` (rectangles, circles, capsules, polygons, stepped shapes,
`CustomKeyShape`), `SensorSlot`, and `KeyGroupNode` (ABXY, D-pad, inverted-T
with `roll`/`chord` touch and shared plates/slices). Use `Tessellations` for
triangle/hexagon/rhombus grids, and `pinnedRowCount` / `pinnedRoot` for pinned
action rows.

### Sensors & device output

Declare hardware controls once on `Keymap.sensors` (`TouchpadSensor`,
`JoystickSensor`, `DPadSensor`, `TriggerSensor`, `WheelSensor`,
`PointingStickSensor`, `RadialMenuSensor`, `RotaryEncoderSensor`, `KnobSensor`,
`SliderSensor`, or `CustomSensor`), place them in `SensorSlot`s or between keys
with `FloatingSensor`, and bind what they do per layer in
`KeyboardLayer.sensorBindings`. Pass a `DeviceOutput` (such as
`EmulatedDevices.attach()`) to `LayeredKeyboardController.deviceOutput`.

### Themes, toolbar, suggestions & panels

- **Themes**: `KeyboardTheme.materialLight` / `materialDark` / `fromSeed` / `fromColorScheme`, `iosLight` / `iosDark`, `windowsLight` / `windowsDark`, plus sculpted `KeycapStyle` and `KeyboardCaseTheme` / `KeyboardBoardTheme`.
- **Toolbar & footer**: `KeyboardToolbar` (layer tabs & action buttons), `SuggestionStrip` (wired to your `SuggestionProvider`), and `KeyboardFooter`.
- **Panels**: register panels via `LayeredKeyboard.panels` (built-in panels live in `flutter_layered_keyboard_panels`, or build your own with `package:flutter_layered_keyboard/panel_kit.dart`).

### Languages & text composition

`KeyboardLanguage` and its immutable `KeyboardLanguageRegistry` describe the
languages a host offers. Core ships `KeyboardLanguage.usEnglish` as the safe
fallback; `flutter_layered_keyboard_languages` adds 37 languages — from Latin
and Cyrillic layouts to Arabic, Hebrew, Devanagari, Southeast Asian and
Nusantara scripts — each with its `LetterKeymap`, derived field keymaps and
translated `KeyboardStrings`. It also exports the script composers
`HangulStage`, `DeadKeyStage`, `TelexStage`, `RomajiStage` and `PinyinStage`.
`LayeredKeyboardInput` resolves the typing language from the field options, an
explicit language or the device locale, and the keyboard's own words from the
app locale first. `InputComposer` runs macro expansion, `MultiTapStage`, custom
`InputStage`s (script stages included), double-space period, and
auto-capitalization.

### Testers & keymap editors

Use `KeymapView`, `HardwareKeyMirror`, `KeyboardInteraction.select` / `display`,
`KeyMarks`, true-unit `KeyboardSizing`, `controller.pressKey` / `releaseKey` /
`showPressed`, and `Keymap.replaceLayer` / `keyIdForPhysical` to build keyboard
testers and visual keymap editors.

## Stability

Before 1.0 a minor release may break your code, and the changelog says what to
do about each change. The API is already shaped by the rules that hold from 1.0
on. A minor release keeps your code compiling when you follow them:

- **Enums and sealed types may gain members.** End a `switch` over one with a
  default case, unless its docs say it is closed. For sealed types the compiler
  asks for it. For enums it doesn't, and it even calls a default unreachable
  when every value of today is listed, so leave one of them to the default.
- **Extend only what is there to be extended.** Classes you fill in, such as
  `TextTarget`, `InputStage` or `KeyBehavior`, are `abstract base`, so a new
  member can come with a default. Everything else is `final`.
- **Callbacks take one object that may gain members**, such as
  `KeyBuilderDetails` or `KeymapRequest`, so their parameters stay as they are.
- **Three small interfaces stay as they are:** `KeyboardFeedback`,
  `KeyboardDataStore` and `ClipboardHistory`. Implement them freely.
- **Types the keyboard hands you may gain members**, such as
  `LayeredKeyboardInputHandle`. Don't implement those.
- **Rows of the built-in keymaps may change**, and with them the
  `auto:<row>:<column>` ids of their keys. Build your own rows when you depend
  on a key's id. The layer names stay.
- **`@internal` members are not API**, even where your editor shows them.
- **What is marked `@experimental` may change in a minor release**, and the
  analyzer warns where you use it: everything in `sensor_kit.dart`,
  `CustomSensor`, `DeviceOutput` and the names that go with it (device actions,
  mouse and gamepad buttons, target layouts, `KeyboardOutput`), and the
  touchpad's options. Few apps have used them yet, so your experience can still
  change them. To accept that, put
  `// ignore_for_file: experimental_member_use` in the file.

## Extending the keyboard

Every extensible family has a single public escape hatch:

- **Custom actions**: subclass `CustomAction` (or use `KeyboardAction.custom(...)`).
- **Custom behaviors**: subclass `KeyBehavior` / `KeyBehaviorState`.
- **Custom typing stages**: extend `InputStage`.
- **Custom editors**: mix in `TextTarget`, and give it to `attachTarget`.
- **Custom suggestions**: mix in `SuggestionProvider`.
- **Custom key shapes**: use `CustomKeyShape`.
- **Custom sensors** (experimental): import `package:flutter_layered_keyboard/sensor_kit.dart`, extend `SensorEngine`, and give it to a `CustomSensor`.
- **Custom panels**: import `package:flutter_layered_keyboard/panel_kit.dart`.
- **Custom device sinks** (experimental): extend `DeviceOutput`.

See [`example/lib/extensions/`](https://github.com/karnadii/flutter_layered_keyboard/tree/main/example/lib/extensions) for worked examples using only public imports.

## Limitations

- Works inside your Flutter app only — not a system-wide OS keyboard.
- Emulated device output stays inside the app; OS-level HID transports (Bluetooth/USB/network) are planned as separate packages.
- Built-in `TargetKeyboardLayout.us` covers printable US QWERTY ASCII; for another target, extend `TargetKeyboardLayout`, which can also type through AltGr and dead keys.

## Roadmap & Examples

- [ROADMAP.md](https://github.com/karnadii/flutter_layered_keyboard/blob/main/ROADMAP.md) — what shipped and what is planned next.
- [Minimal example](https://github.com/karnadii/flutter_layered_keyboard/tree/main/packages/flutter_layered_keyboard/example) — single-file quick start.
- [Full gallery app](https://github.com/karnadii/flutter_layered_keyboard/tree/main/example) — fields, languages, themes, math keyboard, sensors, devices, KLE/Ergo, testers, and custom extensions.

## License

[MIT](LICENSE)
