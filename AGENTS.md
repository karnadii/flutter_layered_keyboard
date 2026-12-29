# Contributor & Agent Guidelines for `flutter_layered_keyboard`

Standalone guidance for working in `flutter_layered_keyboard`
(`https://github.com/karnadii/flutter_layered_keyboard`). Excluded from pub
archives via `.pubignore`.

## Branches

- `main` carries published versions (`0.7.0-dev.1` for the core package and
  `0.1.0-dev.*` for the companion packages). Work for the next release lands on
  the `dev` branch first; versions in `dev` are the next unreleased ones,
  so never tag or publish from `main` versions without checking `dev`.
- `dev` may stay local for a while; push it only when asked.

## Requirements

- Dart `^3.12.0`
- Flutter `>=3.44.0` (the floor CI tests on 3.44.0; the example apps ask for more)
- Runtime dependencies are `flutter`, `collection` and
  `material_symbols_icons` only.
  `packages/flutter_layered_keyboard/test/dependency_boundary_test.dart` enforces this: no `material`,
  `cupertino`, `material_ui` or plugins in `packages/flutter_layered_keyboard/lib/`. Tests and the example may use
  `material_ui`.

## Verification Commands

```bash
cd packages/flutter_layered_keyboard
flutter pub get
dart format --output=none --set-exit-if-changed .
flutter analyze --fatal-infos
flutter test
dart doc --dry-run
dart pub publish --dry-run

cd ../flutter_layered_keyboard_panels
flutter pub get
dart format --output=none --set-exit-if-changed .
flutter analyze --fatal-infos
flutter test
dart pub publish --dry-run

cd ../flutter_layered_keyboard_languages
flutter pub get
dart format --output=none --set-exit-if-changed .
flutter analyze --fatal-infos
flutter test
dart pub publish --dry-run

cd ../flutter_layered_keyboard_devices
flutter pub get
dart format --output=none --set-exit-if-changed .
flutter analyze --fatal-infos
flutter test
dart pub publish --dry-run

cd ../flutter_layered_keyboard_kle
flutter pub get
dart format --output=none --set-exit-if-changed .
flutter analyze --fatal-infos
flutter test
dart pub publish --dry-run

cd ../flutter_layered_keyboard_ergo
flutter pub get
dart format --output=none --set-exit-if-changed .
flutter analyze --fatal-infos
flutter test
dart pub publish --dry-run

cd ../../example
flutter pub get
flutter analyze --fatal-infos
flutter test
flutter build web --release

cd ../packages/flutter_layered_keyboard_haptics
flutter pub get
flutter analyze --fatal-infos
flutter test
```

The public API of every package is listed in `tool/public_api/snapshots/`, and
CI fails when the code and the lists differ. After an intended change, rewrite
them and read the difference before you commit it:

```bash
flutter pub get
cd tool/public_api && dart pub get && cd ../..
dart run tool/public_api/bin/public_api.dart --update
```

`tool/check_lowest_core.sh <package>` tests a companion against the oldest core
on pub.dev that its pubspec allows. The publish workflow runs it.

Golden images live in `packages/flutter_layered_keyboard/test/goldens/`. After an intended visual change, run
`flutter test --update-goldens test/widgets/layered_keyboard_golden_test.dart` from the core package directory
and look at the new images before committing them.

## Package boundary

- The core (`flutter_layered_keyboard`) holds the engine, its seams and
  the minimum defaults: keymaps and layers, the controller and runtime,
  the text pipeline, sensors and their bindings, the device vocabulary
  and `DeviceOutput`, themes, popups and the widgets. Anything a host
  can replace wholesale — a catalog, a settings screen, a history, a
  device model — goes in a companion package instead.
- Companion packages use only the core's public libraries
  (`flutter_layered_keyboard.dart`, `panel_kit.dart` and
  `sensor_kit.dart`), never `src/` imports or `@internal` members.
- The host wires the rest: text state, suggestions, fonts,
  persistence, services and OS integration. The core has no plugins,
  large data or account-backed features.
- Companion packages:
  - `flutter_layered_keyboard_panels`: the built-in panels (emoji and
    its search, clipboard, text editing, menu, language and
    appearance), built on `panel_kit.dart`.
  - `flutter_layered_keyboard_languages`: the language catalog
    (`KeyboardLanguages`), each language's letters and field keymaps,
    localized `KeyboardStrings`, and script composers such as
    `HangulStage`.
  - `flutter_layered_keyboard_devices`: the stateful emulated device
    models (keyboard, mouse, gamepad, touchpad) behind the core's
    `DeviceOutput`.
  - `flutter_layered_keyboard_haptics`: vibration feedback through
    platform channels, published separately under its own tag.
  - `flutter_layered_keyboard_kle`: import of
    keyboard-layout-editor.com (KLE) layouts — parsing, `toLayout`
    (fitted canvas, stepped-key polygons) and `toLayer` bindings.
  - `flutter_layered_keyboard_ergo`: Ergogen-style placement in
    millimetres — the typed `ErgoConfig` model and `points`-section
    YAML parsing, resolved points and a fitted-canvas `toLayout`,
    plus curved rows along a `Path` (`ErgoPathZone`).

## Architecture

- `packages/flutter_layered_keyboard/lib/flutter_layered_keyboard.dart`: the main
  public library. Anything it does not export is private to the package.
  `packages/flutter_layered_keyboard/lib/panel_kit.dart` is the second public
  library, for panel packages: the bar, key motion and `StoredListSync`.
  `packages/flutter_layered_keyboard/lib/sensor_kit.dart` is the third public
  library, for packages that implement sensors: `SensorEngine`,
  `SensorEngineContext`, and the contacts, visuals and painters of a sensor.
  It is experimental, and so is every type marked `@experimental`: mark a new
  sensor-kit, device or touchpad type too. The pure engines of
  `devices/engines/` are private but for `DPadSectors`.
- `packages/flutter_layered_keyboard/lib/src/models/`: immutable keymap data (`Keymap` in `keymap.dart`, `KeyboardLayer`,
  `KeyBinding`, `RowSpan`, `RowGap`, `KeyAlternate`, `KeyboardAction`,
  `ConditionalLayer`, `KeyboardLanguage` and its immutable `KeyboardLanguageRegistry`), the sensors (`KeyboardSensor`) with what layers make them
  do (`SensorBinding`), `LayeredKeyboardEvent` and `SensorEvent`, and the
  tester/editor vocabulary (`KeyboardInteraction` and `KeySelection` in
  `keyboard_interaction.dart`/`key_selection.dart`, `KeyMark` and `KeyMarks`
  in `key_mark.dart`).
- `packages/flutter_layered_keyboard/lib/src/controller/`: `LayeredKeyboardController` (layer stack, Shift,
  modifiers, events, `panels`, `attachTarget`), `KeyboardPanelController` (the panel stack) and
  `KeyboardRuntime` (not exported: the working state widgets, gestures and sensor engines use;
  reached with `KeyboardRuntime.of(controller)` from inside the package).
- `packages/flutter_layered_keyboard/lib/src/composer/`: `InputComposer`, the only pipeline from key events to a
  `TextTarget`: macro expansion, the multi-tap stage (`MultiTapStage`), the
  typing stages (`InputStage`, including a language's script stages), the
  double-space period and the auto-capitalization hint.
- `packages/flutter_layered_keyboard/lib/src/devices/`: the device
  vocabulary (`MouseButton`, `GamepadButton`, `GamepadAxis`, `AuxiliaryAxis`,
  `DPadDirection`, `HatSwitchPosition`, `ConsumerKeys` and `SystemKeys` with
  the `EmulatedKeyLabel` table, `KeyboardLeds`, `TargetKeyboardLayout` and
  `TargetKeyStroke`), the `DeviceOutput` interface a controller sends device
  actions to, and the pure engines in `engines/` that sensors use. The
  stateful device models live in `flutter_layered_keyboard_devices`.
- `packages/flutter_layered_keyboard/lib/src/widgets/`: `LayeredKeyboard` (with
  `KeyboardSizing` and `KeyboardBehavior` in `keyboard_options.dart`), the
  layout-driven key area
  (`KeyboardBody`), `LayeredKeyboardKey`, the key gesture handler, key face
  layout, scope, toolbar and footer. `keyboard_bar.dart` has the sizes and
  the button that the toolbar, suggestion strip and panel headers share.
- `packages/flutter_layered_keyboard/lib/src/layout/`: the layout tree (`LayoutNode`, `KeyboardLayout`,
  `FloatingSensor`, `KeyGeometry`, `SensorGeometry`, `SliderGeometry`), its resolver
  (including rotated canvas children), rows-to-layout conversion and the geometry cache.
  `key_shape.dart` holds the key shapes (polygons space along their outline, so their
  keycap is the whole cell and `KeyGeometry` carries the inset and corner radius);
  `tessellations.dart` builds triangle, hexagon and rhombus canvases of polygon keys;
  `key_group.dart` holds the internal resolved key group geometry
  (`KeyGroupGeometry`, not exported, with
  roll and chord touch resolution), the `KeyGroups`
  presets and the slice and plate outline construction behind `KeyGroupNode`.
- `packages/flutter_layered_keyboard_panels/`: the built-in panels (emoji and
  its search, clipboard, text editing, menu, language and appearance),
  built only on the core's public libraries. The language picker a long
  press of the spacebar opens is one of them; register it to get the gesture.
- `packages/flutter_layered_keyboard_languages/`: the language catalog
  (`KeyboardLanguages`, a `KeyboardLanguageRegistry` of them), one folder per
  language with its `LetterKeymap` and derived field keymaps, its
  `KeyboardStrings`, and its script composer (`HangulStage` for Korean),
  built only on the core's public libraries.
- `packages/flutter_layered_keyboard_devices/`: the emulated device models
  (`EmulatedDevices` and its `EmulatedInputSource`s, which implement the
  core's `DeviceOutput`, the keyboard, mouse, gamepad and touchpad models
  with their configs and states, their events, and the emulation clock and
  scheduler with `FakeEmulationScheduler` in its `testing.dart`), built only
  on the core's public libraries.
- `packages/flutter_layered_keyboard_kle/`: KLE import (`KleLayout.parse`
  with KLE's cursor, rotation and legend-alignment semantics,
  `KleKey`, `KleMetadata`, `KleFormatException`), built only on the
  core's public libraries. `toLayout` bakes rotations and pivots into
  a fitted canvas and shapes stepped keys by their rectangle union;
  `toLayer` supplies default bindings a host can override.
- `packages/flutter_layered_keyboard_ergo/`: Ergogen-style placement
  (`ErgoConfig.parseYaml` for the `points` section — dotted keys,
  `$unset`, `$extends`, units/variables expressions — and the typed
  model of `ErgoZone`/`ErgoColumn`/`ErgoKey`/`ErgoAnchor` behind it,
  `ErgoFormatException`/`ErgoUnsupportedException`), built only on
  the core's public libraries plus `yaml`. `resolve()` places points
  in millimetres with Ergogen's semantics; `ErgoResult.toLayout`
  converts them to a fitted canvas in units, like the KLE import's.
  `ErgoPathZone` places keys along a `Path` the same way.
- `packages/flutter_layered_keyboard/lib/src/behaviors/`: `KeyBehavior` and
  its context facade, the behaviour presses the runtime hosts, and the
  built-in `TapDanceBehavior` and `ModMorphBehavior`, which import only
  public types (`dart:`, `package:flutter/...`, and relative imports of
  files the main library exports; a test in `test/behaviors/` checks it).
- `packages/flutter_layered_keyboard/lib/src/input/`: `TextTarget` and its adapters, and `LayeredKeyboardInput`,
  which installs a `TextInputControl`, publishes the focused target and the
  field's values for the keyboard it builds, turns key events into edits on
  the focused client, and handles back.
- `packages/flutter_layered_keyboard/lib/src/popup/`: the press preview, the alternates popup, their geometry, the
  overlay manager and `LayeredKeyboardOverlay`.
- `packages/flutter_layered_keyboard/lib/src/gestures/`: the key press owner and session, which bind pointers to
  keys across layer and layout changes, coordinate key group roll and chord
  touches between members, key repeat, spacebar trackpad and
  Backspace swipe state, free of widgets and side effects. `sensor_engines/`
  has the behaviour of each sensor (`SensorEngine`, public through
  `sensor_kit.dart`, working through its `SensorEngineContext` facade and
  never the runtime) and their host, which the controller owns.
- `packages/flutter_layered_keyboard/lib/src/theme/`: `KeyboardTheme` (with the preset themes as its static members), its sub-themes, and `KeyStyle` (the per-key style merged over the theme).
- `packages/flutter_layered_keyboard_haptics/`: the haptics companion
  plugin. `KeyboardVibrationFeedback` and `VibrationCapabilities`, with
  Kotlin and Swift behind one method channel. Published separately
  under its own tag (`flutter_layered_keyboard_haptics-v...`).
- `packages/flutter_layered_keyboard/lib/src/feedback/`: `KeyboardFeedback` and its events, the haptic default,
  `SystemSoundFeedback` and `KeyboardFeedbackSettings`.
- `packages/flutter_layered_keyboard/lib/src/clipboard/`: the `ClipboardHistory`
  a host's history implements, and the internal system-clipboard reads
  and writes that cut, copy and paste share. The clipboard panel and its
  controller live in `flutter_layered_keyboard_panels`.
- `packages/flutter_layered_keyboard/lib/src/storage/`: `KeyboardDataStore` and `InMemoryKeyboardDataStore`,
  the stores a host implements to keep small lists between runs, and
  `StoredListSync` (exported only from `panel_kit.dart`) that loads one
  list once and saves it after every change, one write at a time.
- `packages/flutter_layered_keyboard/lib/src/keymaps/`: built-in keymaps.
- `packages/flutter_layered_keyboard/lib/src/icons/`: `KeyboardIcons`, glyphs of Material Symbols in the
  rounded style, spelled out as `IconData` of the `material_symbols_icons` font
  so that a renamed constant there can't break this package. No name of that
  package is part of the API: `KeyboardIcons.inStyle` gives the other styles.

## Design Invariants

- Keymap data and themes are `@immutable`. Mutable state belongs to
  `LayeredKeyboardController` or widget state.
- The controller holds no text. It reports events; the host, an attached
  target or `LayeredKeyboardInput` (through `InputComposer`) edits text.
- Every `keyDown` gets exactly one release, also when the key's widget is
  removed mid-press by a layer or keymap change.
- Keys resolve on pointer events so that fast, overlapping touches are not lost.
  A press preview never takes touches.
- Layouts and the alternates grid are physical positions and stay left to right
  in right-to-left apps.
- A hint or caption never moves or resizes the label. Only a slide down does,
  and every motion of a key is paint, never layout.
- A floating sensor cuts the keycaps around it. It never moves a key or its
  touch area.
- A keymap's sensors are hardware, the same on every layer. What one does is in
  the layers' `sensorBindings`, and an engine asks for it at each step, never
  once at the start. `SensorEngine.canSwitch` says what a held touch may follow.
- A sensor's press goes through `SensorKeyPress` and the controller like a key,
  so every key action works there.
- The keyboard never takes focus from the text field while typing.
- `LayeredKeyboardInput` edits text only through the focused `TextInputClient`,
  never a `TextEditingController`, so formatters and callbacks run.
- Which keyboard a field gets is decided before it connects. That relies on the
  order in which `FocusManager` notifies nodes, which Flutter does not promise;
  the tests of `LayeredKeyboardInputOptions.system` guard it.
- The back handling reorders `WidgetsBinding` observers so that it is asked
  before the app pops a page. Keep its tests passing across Flutter upgrades.
- A fill on a bar button means something: none for ordinary, a tint for
  selected, filled for prominent, the accent color for prominent and selected.
- Touch responses go through `KeyboardFeedback`. Do not call `HapticFeedback` or
  play sounds elsewhere.
- Keys read their controller, theme and settings from `LayeredKeyboardScope`.
- A custom `labelBuilder` widget is laid out with the surface's constraints and
  is not resized by the package, except for corner hints.
- Respect reduced motion, text scaling, D-pad focus and screen reader semantics
  in every UI change.
- The package provides seams; the host wires the rest. Text state,
  suggestions, fonts, persistence, services and OS integration belong to the
  host or a companion package — no plugins, large data or account-backed
  features in the core (see the README's "What you wire yourself").
- Every sealed family a host plugs its own behaviour into has one
  documented `Custom…` escape hatch at the family's root (`CustomSensor`,
  `CustomSensorBinding`, `CustomSensorEvent`, `CustomAction`,
  `CustomKeyShape`), and a custom extension can do through the public
  libraries everything the built-in ones of its kind do. Sub-families of
  those roots (`ValueSensor`, `MotionBinding`), options of built-in
  sensors (`TouchpadZoom`), the layout tree (`LayoutNode`) and the devices
  package's events are closed on purpose: replace the whole sensor or
  binding instead.
- The worked extension examples in `example/lib/extensions/` import only
  public libraries.

## API and Documentation Style

- Follow Effective Dart. Every public member has a doc comment
  (`public_member_api_docs`, `comment_references`).
- Mark members that exist only for the package's own widgets `@internal`.
- Booleans start with `is`, `show`, `enable` or a verb that reads as a question.
  Members holding the name of another layer end in `LayerName`; a layer's
  own name is `name`.
- Comments explain why, not history. Do not reference reviews, tickets or
  earlier behavior.
- A public `copyWith` is a getter of a function type with the fields' real
  types, over a private `_copyWith` that uses `unset` and `given` from
  `lib/src/copy_with.dart`. A field left out stays and null clears it. When a
  caller forwards a value that may be null, decide which of the two it means.
- A public callback with more than one value takes one `...Details`,
  `...Request` or `...Event` object, so it can gain a field without breaking
  anyone.

## Tests

Name test files and groups after the behavior they cover. Keymap and pumping
helpers are in `packages/flutter_layered_keyboard/test/widgets/keyboard_harness.dart`.

## Commit Rules

Keep commit messages standard and concise without AI attribution,
`Co-authored-by` footers, or tool signatures.
