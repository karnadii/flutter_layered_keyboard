# Roadmap

What shipped and what may come next. Apart from the **Done** section, **nothing
here is implemented**, and none of it is a promise: order, names and signatures
can change. Before 1.0, minor releases may make breaking changes.

## Done

### 0.1.0 – 0.5.0
- ZMK-style layers (`&to`, `&mo`, `&tog`, `&sl`, `&trans`, conditional layers),
  hold-tap, macros, press previews, alternates, key repeat, Backspace word
  swipe, and spacebar trackpad.
- `LayeredKeyboardInput` (`TextInputControl`), `TextTarget` adapters,
  `InputComposer`, `MultiTapStage`, `SuggestionProvider`, `KeyboardDataStore`,
  private mode, cut/copy/paste, and `KeyboardFeedback`.
- Layout tree (`RowNode`, `ColumnNode`, `GridNode`, `ScrollNode`, `CanvasNode`,
  pinned rows, split keys, shaped keys, vertical alternates, slide-down hints).
- Emulated devices vocabulary (`DeviceOutput`, `TargetKeyboardLayout.us`) and
  hardware sensors (joystick, D-pad, trigger, wheel, touchpad, pointing stick,
  radial menu, rotary encoder, knob, slider) with multi-touch gestures.
- Material, iOS and Windows themes, toolbar, footer, and panels architecture.

### 0.7.0-dev.1 (core) + 0.1.0-dev.1 (languages) + 0.1.0-dev.* (companions)
- **Multilingual companion**: `flutter_layered_keyboard_languages` holds the
  language catalog (`KeyboardLanguages`) with 37 languages, per-language
  `LetterKeymap`s and derived field keymaps, translated `KeyboardStrings`, and
  five script composers (`HangulStage`, `DeadKeyStage`, `TelexStage`,
  `RomajiStage`, `PinyinStage`), including the Nusantara scripts (`su-Sund`,
  `jv-Java`, `ban-Bali`). Core keeps `KeyboardLanguage`, its immutable
  `KeyboardLanguageRegistry`, `InputStage` and `KeyboardLanguage.usEnglish`.
- **Language-aware input**: `LayeredKeyboardInput` resolves the typing language
  once (field options → explicit language → device locale → US English) and
  passes it to `KeymapResolver`; the keyboard's own words prefer the app
  locale, then the typing language.
- **Public authoring API**: `LetterKeymap`/`LetterKey`, `EmailKeymap.from`,
  `UrlKeymap.from`, `PasswordKeymap.from`, `KeyboardStrings.toMap`, and
  `KeyboardTextAttachment.setLanguage`.
- **1.0 API polish**: `KeyboardTheme.copyWith` takes `_unset` sentinels so a
  field can be cleared, `KeyGroupOutline`'s variants are public and
  exhaustively matchable (`NoneKeyGroupOutline`, `PlateKeyGroupOutline` with
  its `shape` and `padding`, `HullKeyGroupOutline`, `UnionKeyGroupOutline`),
  `SensorEngine` runs on a plain `SensorEngineContext` with fallbacks for the
  binding, stored values and the sensor's press key, web scrolling uses
  `dart:js_interop` instead of `dart:html` (ready for `dart2wasm`), and the
  keyboard's UI strings come from `KeyboardStrings`.
- **Combos**: `KeyCombo` and `ComboEngine` turn several keys pressed together
  into one action, resolving before key behaviors.
- **Shuffled digits**: `DigitPadKeymap.shuffled` and `DigitPadKeymap.withDigits`
  lay a digit pad out from a given order, for PIN fields that hide the digits.
- **D-pad typing through `LayeredKeyboardInput`**: `enableDpadTyping` types
  with a D-pad while the field keeps focus.

### 0.6.0-dev.1 (core) + 0.1.0-dev.* (companion packages)
- **Flutter floor lowered** to Flutter 3.44.0 (Dart 3.12.0), tested in CI.
- **Companion package split** behind public core seams (`flutter_layered_keyboard.dart`,
  `panel_kit.dart`, `sensor_kit.dart`):
  - `flutter_layered_keyboard_panels` (0.1.0-dev.2): emoji & search, clipboard
    history, text editing, menu, language picker, appearance panel.
  - `flutter_layered_keyboard_devices` (0.1.0-dev.2): stateful emulated keyboard,
    mouse, gamepad and touchpad with `FakeEmulationScheduler`.
  - `flutter_layered_keyboard_haptics` (0.1.0-dev.3): Android & iOS vibration
    feedback with mode, strength, zero-mute and hardware capability reporting.
  - `flutter_layered_keyboard_kle` (0.1.0-dev.3): KLE JSON import/export, Dart
    authoring (`KleDocument`), stepped keys, rotations, legend styling and
    `inferPhysicalKeys`.
  - `flutter_layered_keyboard_ergo` (0.1.0-dev.3): typed Ergogen placement in
    millimetres (Dart & YAML), curved `ErgoPathZone`, and `toLayout`.
- **Languages & translated keyboard text**: `KeyboardLanguage`,
  `KeyboardLanguageRegistry`, 8 built-in languages (`en`, `id`, `es`, `fr`,
  `de`, `pt`, `ar` RTL, `ko` with `HangulStage`), system locale matching, and
  `KeyboardStrings`.
- **Number row & appearance**: `UsEnKeymap.withNumberRow()`, `fromSeed` /
  `fromColorScheme` Material themes, `KeyboardIconResolver`, sculpted keycaps,
  board/case themes, and printed legend layouts.
- **Key behaviors**: `KeyBehavior` / `KeyBehaviorContext`, `TapDanceBehavior`
  (`&td`), and `ModMorphBehavior` (`&mm`).
- **Testers & keymap editors**: `KeyboardInteraction` (`typing`/`select`/`display`),
  `KeyMarks`, true-unit `KeyboardSizing`, `KeymapView`, `HardwareKeyMirror`,
  `pressKey`/`releaseKey`/`showPressed`, and `Keymap.replaceLayer`.
- **Free-form geometry & key groups**: rotated canvas children, polygon keys &
  `Tessellations` (triangles, hexagons, rhombi), `KeyGroupNode` (`KeyGroups`
  presets, plates/hulls/slices, `roll`/`chord` touch), and floating sensor
  cutouts.
- **Extensibility**: `CustomAction`, `CustomSensor` / `CustomSensorBinding` /
  `CustomSensorEvent` / `SensorEngine`, `CustomKeyShape`, `KeyBehavior`,
  `InputStage`, `DeviceOutput`, and `panel_kit.dart`.

## Next

### 0.7.0
1. **Keyboard placement (`KeyboardPlacement`)**: one-handed (left/right with
   switch & return buttons), floating (draggable & resizable), and split modes
   for tablets/desktops, as transforms of the resolved geometry.
2. **Voice input**: `SpeechInput` core interface + companion package on a
   platform recogniser (host owns permissions).

### Companions & Later
- **Key sounds companion package** (custom low-latency sound packs behind
  `KeyboardFeedback`).
- **Gamepad rumble in `flutter_layered_keyboard_haptics`**.
- **Autocorrect policy with undo** & pure-Dart suggestion engine companion.
- **Background images** (`KeyboardBackground` in `KeyboardTheme`).
- **HID wire packages**: pure Dart HID report builder + Bluetooth HID / USB
  gadget / network bridge transports (`doc/design/device_emulation.md`).
- **Additional `TargetKeyboardLayout`s** (AltGr, dead keys), emoji skin tones,
  and GIF/sticker panels.

## Design principles

- **No key matrix**: geometry and bindings-by-id are separate (like ZMK
  physical layouts), resolved from a layout tree into flat hit-tested shapes.
- **Core stays lean**: runtime dependencies are `flutter`, `collection`, and
  `material_symbols_icons` only. Plugins, large data, and account-backed
  services belong in companion packages or the host app.
- **Pointer-level ownership**: every `keyDown` gets exactly one release across
  layer, layout, and keymap changes.

Design specs live in [`doc/design/`](doc/design/):
[api-1.0.md](doc/design/api-1.0.md),
[device_emulation.md](doc/design/device_emulation.md),
[free-form-geometry.md](doc/design/free-form-geometry.md),
[key-groups.md](doc/design/key-groups.md),
[languages.md](doc/design/languages.md),
[physical-keyboards.md](doc/design/physical-keyboards.md),
[tester-and-editor.md](doc/design/tester-and-editor.md).
