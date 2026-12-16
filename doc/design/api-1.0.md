# API cleanup before 1.0

The package is still `0.6.0-dev.1` and unpublished, so these are breaking
changes with no deprecation period. Every change goes under the top
`## 0.6.0-dev.1` section of `packages/flutter_layered_keyboard/CHANGELOG.md`
as a `Breaking:` entry. The last phase adds a migration table there.

Work happens in eight phases, one PR each, merged into `dev` in order. Each
phase starts from the `dev` that holds the phase before it. **The names in
this document are fixed.** If a name doesn't fit, stop and say so in the PR
description instead of inventing another one.

## Goals

1. **Core vs companion packages.** The core holds the engine, its seams and
   the minimum defaults. Anything that can be replaced wholesale (a catalog,
   a settings screen, a history, a device model) goes in a companion
   package.
2. **One obvious way to build a keyboard.** No name written twice, no
   values forwarded by hand.
3. **Unambiguous names.** One word for one concept, and one concept per
   word.
4. **Extensible without a fork.** A host adds a sensor, a binding, an
   action, a key behaviour, a typing stage, a device sink or a themed
   widget of its own in its own code or package, using only public
   libraries, without a PR to this repository. Every sealed family has one
   documented `Custom…` escape hatch, the way `KeyShape` has
   `CustomKeyShape`.

## Rules for every phase

- Keep `dart format`, `flutter analyze --fatal-infos`, `flutter test`,
  `dart doc --dry-run` and `dart pub publish --dry-run` green for every
  package in the workspace: `packages/*`, `example`, `examples/layerboy`
  and `packages/flutter_layered_keyboard_haptics/example`.
- Run `flutter build web --release` in `example` and `examples/layerboy`.
- Goldens must not change unless a phase says so. If one changes, explain
  why in the PR.
- No new runtime dependencies in the core.
  `test/dependency_boundary_test.dart` keeps its set. A new package depends
  only on `flutter`, the core and what its pubspec states here.
- Update `test/public_api_test.dart`, the README sections that mention a
  changed API, `AGENTS.md` (Architecture) and the dartdoc examples.
- Move tests along with the code they test. Don't delete tests unless the
  behaviour they cover is removed.
- No `@internal` member may be used across packages. A new package uses
  only the public API, or the `panel_kit.dart` library added in phase 1.
- Commit messages are plain, with no attribution trailers.

---

## Phase 1: built-in panels move to `flutter_layered_keyboard_panels`

### New package

`packages/flutter_layered_keyboard_panels/`:
- Version `0.1.0-dev.1`.
- Same SDK and Flutter floor as the core.
- Dependencies: `flutter`, `flutter_layered_keyboard` (a workspace path
  dependency, as the haptics package does it) and `collection` if needed.
- Added to the root `pubspec.yaml` `workspace:` list and to `ci.yml` the
  same way the haptics package is. No publish workflow yet.
- Its only public library is `lib/flutter_layered_keyboard_panels.dart`.
- It gets README, CHANGELOG, LICENSE (copy), `analysis_options.yaml` (same
  as the core) and `.pubignore`.

These move, with their tests, from `packages/flutter_layered_keyboard/lib/src/`
to `lib/src/` of the new package:

| From the core | Contents |
|---|---|
| `emoji/` | `EmojiPanel`, `EmojiSearchPanel`, `EmojiPanelController`, `EmojiButton`, `EmojiCatalog`, `EmojiCategory`, `EmojiEntry` |
| `clipboard/clipboard_panel.dart`, `clipboard/clipboard_panel_controller.dart` | `ClipboardPanel`, `ClipboardPanelController`, `ClipboardEntry` |
| `menu/` | `MenuPanel` |
| `text_editing/` | `TextEditingPanel` |
| `language/` | `LanguagePanel` |
| `theme/theme_panel.dart` | `AppearancePanel`, `KeyboardThemeOption`, `KeyboardFontOption`, `KeyboardEmojiFontOption`, `KeyboardIconPack`. Delete `typedef ThemePanel` |

`clipboard/clipboard_actions.dart` (the system clipboard reads and writes
behind cut, copy and paste) **stays in the core**.

### Panel kit library in the core

Add `packages/flutter_layered_keyboard/lib/panel_kit.dart`. It is a second
public library holding the building blocks a panel package needs, and it
exports:
- `KeyboardBar`, `KeyboardBarMetrics`, `KeyboardBarPlacement`,
  `keyboardBarHeight` (from `widgets/keyboard_bar.dart`)
- `KeyMotion`, `KeyMotionBuilder` (from `widgets/key_motion.dart`)
- `StoredListSync` (from `storage/stored_list_sync.dart`)

Remove `@internal` from what it exports and give each one a public doc
comment. `AGENTS.md` changes from "the only public library" to "the main
library, plus `panel_kit.dart` for panel packages".

### Seams the core needs to stop knowing the panels

- **Clipboard history.** Add `abstract interface class ClipboardHistory`
  with `void add(String text)` in `lib/src/clipboard/clipboard_history.dart`,
  exported from the main library.
  - `TextInputHandler.clipboard`, `LayeredKeyboardInput.clipboard` and the
    `clipboard`/`clipboardOverride` parameters change their type from
    `ClipboardPanelController?` to `ClipboardHistory?` and are renamed
    `clipboardHistory`.
  - `ClipboardPanelController` implements `ClipboardHistory`.
  - Private typing still records nothing.
- **Panel ids.** Add `abstract final class KeyboardPanelIds` in
  `lib/src/models/keyboard_panel.dart` with
  `static const String emoji = 'emoji'`, `emojiSearch`, `clipboard`,
  `textEditing`, `menu`, `language` and `appearance`. Each value is the
  string the matching panel uses today.
  - The panels' `defaultPanelId` constants are removed and use these
    instead.
  - The spacebar long press in `key_gesture_handler.dart` opens
    `KeyboardPanelIds.language` when that panel is registered, as it does
    today.
- **No implicit emoji panel.** `LayeredKeyboard` no longer registers
  `EmojiPanel` and no longer owns an `EmojiPanelController`. Hosts register
  `EmojiPanel.panels()` from the new package.
- **Emoji key.** `UsEnKeymap.defaultKeymap` has **no** emoji key. Remove
  `withoutEmojiKey` and `rowsWithoutEmojiKey`. Add
  `static final KeyboardKeymap withEmojiKey` and
  `static const List<List<RowItem>> rowsWithEmojiKey`, whose emoji key
  opens `KeyboardPanelIds.emoji`. `withNumberRow({bool emojiKey = false})`
  flips its default. (Phase 4 merges these into `UsEnKeymap.build`.)
- **Letter keymaps.** The other letter keymaps built by
  `letter_keymap_builder.dart` follow the same rule: no emoji key unless
  asked for.

### Example and LayerBoy

- `example` and `examples/layerboy` depend on the new package where they
  use the moved panels.
- The example registers the emoji, clipboard, text-editing, menu, language
  and appearance panels explicitly, and uses the emoji-key keymap, so the
  web demo looks and behaves the same.

### Exit gate

- The core's `lib/` contains no `emoji/`, `menu/`, `text_editing/` or
  `language/` directory, no `theme_panel.dart` and no
  `clipboard_panel*.dart`.
- No core file names `EmojiPanel`, `LanguagePanel` or
  `ClipboardPanelController`, including in doc comments.
- All the checks under "Rules for every phase" pass.
- The core README "Panels" section explains that the built-in panels come
  from `flutter_layered_keyboard_panels`. The new package's README covers
  each panel, with the content moved from the core README.

---

## Phase 2: device models move to `flutter_layered_keyboard_devices`

The core keeps the **vocabulary** of devices and one output interface. The
new package keeps the **stateful models**.

### Stays in the core

- Device actions: `KeyAction`, `KeyChordAction`, `MouseButtonAction`,
  `GamepadButtonAction`, `GamepadDPadAction`, `TouchpadClickAction`
  (phase 5 renames some).
- Enums and tables: `MouseButton`, `GamepadButton`, `GamepadAxis`,
  `AuxiliaryAxis`, `DPadDirection`, `HatSwitchPosition`, `ConsumerKeys`,
  `SystemKeys`, `EmulatedKeyLabel`, `KeyboardLeds`.
- `HostKeyboardLayout` and `HostKeyStroke`: the controller translates
  characters into key strokes.
- `KeyboardOutput`.
- The sensors, their bindings, `devices/engines/` and the sensor engines.
  Sensors are the keyboard's own hardware.

Move these declarations into files under `lib/src/devices/`, outside the
model files, so that nothing in the core imports a model.

### New interface in the core

Add `lib/src/devices/device_output.dart`, exported:

```dart
abstract interface class DeviceOutput {
  HostKeyboardLayout get hostLayout;
  ValueListenable<KeyboardLeds> get keyboardLeds;
  int get mouseButtonCount;          // 0 = no mouse
  bool get hasGamepad;
  bool get hasTouchpad;
  void pressKey(PhysicalKeyboardKey key);
  void releaseKey(PhysicalKeyboardKey key);
  void pressMouseButton(MouseButton button);
  void releaseMouseButton(MouseButton button);
  void moveMouse(double dx, double dy);
  void scrollMouse({double vertical = 0, double horizontal = 0});
  void pressGamepadButton(GamepadButton button);
  void releaseGamepadButton(GamepadButton button);
  void setLeftStick(double x, double y);
  void setRightStick(double x, double y);
  void setLeftTrigger(double value);
  void setRightTrigger(double value);
  void setAuxiliaryAxis(AuxiliaryAxis axis, double value);
  void pressDPad(DPadDirection direction);
  void releaseDPad(DPadDirection direction);
  void touchDown(int pointerId, double x, double y);
  void touchMove(int pointerId, double x, double y);
  void touchUp(int pointerId);
  void touchCancel(int pointerId);
  void setTouchpadButton(bool isPressed);
  void releaseAll();
}
```

Keep the same parameter lists as today's `EmulatedInputSource` where they
differ. The capability getters replace what
`_validateDeviceActions`/`_validateDeviceSensors` read from
`EmulatedDevices` today.

`LayeredKeyboardController(devices: EmulatedDevices?)` becomes
`LayeredKeyboardController(deviceOutput: DeviceOutput?)`.
`controller.devices` and `controller.deviceSource` are replaced by
`DeviceOutput? get deviceOutput`. Everything in the core that called
`EmulatedInputSource` calls `DeviceOutput` instead.

### New package

`packages/flutter_layered_keyboard_devices/` follows the same layout and
CI rules as phase 1. It depends on `flutter` and the core.

These move to it:
- `EmulatedDevices`, `EmulatedInputSource`
- `EmulatedKeyboard`, `EmulatedKeyboardConfig`, `EmulatedKeyboardState`
- `EmulatedMouse` and its config and state
- `EmulatedGamepad`, `EmulatedGamepadConfig`, `EmulatedGamepadState`,
  `AuxiliaryAxisConfig`, `RumbleState`, `RumbleFeedback`
- `EmulatedTouchpad` and its config and state, `TouchpadContact`
- `EmulatedDeviceEvent` and its subclasses
- `EmulationClock`, `EmulationScheduler`, `EmulationTimer`,
  `SystemEmulationClock`, `SystemEmulationScheduler`

Model-only engines move too. Check each file in `devices/engines/`: an
engine that only a model uses moves, and one that a sensor engine or a
sensor model uses stays.

`EmulatedDevices` implements `DeviceOutput` through `attach()`, which
returns an `EmulatedInputSource implements DeviceOutput`. The source is
what gets passed to the controller:

```dart
final devices = EmulatedDevices(mouse: const EmulatedMouseConfig());
final keyboard = LayeredKeyboardController(
  keymap: myKeymap,
  deviceOutput: devices.attach(),
);
```

`FakeEmulationScheduler` moves to
`lib/testing.dart` of the devices package, the only thing that library
exports.

### Exit gate

- No file in the core's `lib/` defines or imports an `Emulated*` model or
  an `Emulation*` time type.
- Device tests run in the devices package. Controller tests in the core use
  a small fake `DeviceOutput` in `test/`.
- LayerBoy and the example's device pages work through
  `devices.attach()`.
- The README "Emulated devices and sensors" section is split: the core
  keeps sensors and `DeviceOutput`, and the devices README gets the models.
- All the checks under "Rules for every phase" pass.

---

## Phase 3: controller split and one text pipeline

### Controller

`LayeredKeyboardController` keeps only the API a host needs:
- keymap and its setter
- layers: `baseLayerName`, `activeLayerNames`, `currentLayerName`,
  `toggledLayerNames`, `stickyLayerName`, `isLayerActive`, `switchLayer`,
  `toggleLayer`, `setStickyLayer`, `resetLayers`
- Shift and Caps Lock: `isShifted`, `isShiftAutomatic`, `isCapsLocked`,
  `isUpperCase`, `setShift`, `setCapsLock`
- modifiers: `activeModifiers`, `isModifierActive`, `oneShotModifiers`
- `isPrivate`, `isPrivateModeOn` (getter and setter) and the
  `isFieldPrivate` getter
- `output`, `deviceOutput`
- timing fields
- key event listeners, `pressedKeys`
- sensor event listeners, `sensorValue`, `setSensorValue`
- `panels` (below)
- `dispose`

Every member that is `@internal` today moves to a new class,
`KeyboardRuntime`, in `lib/src/controller/keyboard_runtime.dart`. It is
**not exported**. Widgets reach it with `KeyboardRuntime.of(controller)`,
which is backed by an `Expando` or a private field set at construction.
After this phase, `layered_keyboard_controller.dart` has no `@internal`
member.

That covers, among others:
- press, release, tap, hold and repeat entry points that take a
  `KeyBinding`. Name them so they don't clash with the public `pressKey`,
  `releaseKey` and `tapKey` that take a key id, which
  `doc/design/tester-and-editor.md` adds later; don't add those here
- device helpers
- sensor-engine access and stored sensor values
- the `isFieldPrivate` setter
- focused key
- popup dimming
- `markKeyPressIdle`
- `activatePendingSensorHoldTaps`
- panel plumbing

### Panels

Add `class KeyboardPanelController extends ChangeNotifier` in
`lib/src/controller/keyboard_panel_controller.dart`, exported. It is
reached as `controller.panels`. Its public API:
- `List<String> get stack`
- `String? get topPanelId`
- `bool get hasOpenPanel`
- `void open(String panelId)`
- `void close()`
- `void closeAll()`

The panels package needs two more, so they are public on
`KeyboardPanelController` too:
- `void replaceTop(String panelId)`, today's `replaceTopPanel`
- `void setBackHandler(String panelId, bool Function()? handler)`, today's
  `setPanelBackHandler`

`isFieldPrivate` stays a public getter on the controller; its setter is
internal. The registration and text-redirect logic is internal and reached
through `KeyboardRuntime`. Remove `openPanel`,
`closePanel`, `closeAllPanels`, `panelStack` and `topPanelId` from the
controller. `KeyboardPanelContext` keeps its own `close()`.

### Events

- Add `bool get isActivation` to `LayeredKeyboardEvent`: true for `keyTap`
  and `keyRepeat`.
- Add the `onActivation: ValueChanged<LayeredKeyboardEvent>?` constructor
  parameter, plus `addActivationListener`/`removeActivationListener`.
  These fire only for activation events, after the key event listeners.

### Text pipeline

- **`TextInputHandler` is removed.** `InputComposer` is the only pipeline.
  It takes `useSpacesForTab`, `tabSize` (clamped 1 to 8),
  `enableDoubleSpacePeriod`, `multiTapTimeout`, `wordComposer`,
  `clipboardHistory` and `clock`.
- **`TextEditingControllerTarget`** gains whatever the handler did for
  plain controllers: undo/redo through an optional `UndoHistoryController`,
  paste, and a `focusNode` that is focused before an edit.
- **Attaching a target.** Add
  `KeyboardTextAttachment attachTarget(TextTarget target, {InputComposer? composer, TextCapitalization capitalization = TextCapitalization.none})`
  to the controller.
  - It routes activation events through the composer into the target, and
    keeps automatic Shift in sync with the target as `applyAndCapitalize`
    did.
  - `KeyboardTextAttachment` (exported) has `detach()` and `composer`.
  - One attachment at a time: attaching again detaches the previous one.
  - Disposing the controller detaches.
- **`LayeredKeyboardInput`.** `textInputHandler:` is replaced by
  `composer: InputComposer?` and `clipboardHistory:`.
- **Clock.** Add `typedef KeyboardClock = DateTime Function();` (exported).
  Every `clock` parameter in the core uses it.

### Exit gate

- The standalone recipe in the README is now this, and an example test
  runs it:

  ```dart
  final keyboard = LayeredKeyboardController(keymap: myKeymap);
  keyboard.attachTarget(
    TextEditingControllerTarget(textController, focusNode: focusNode),
    capitalization: TextCapitalization.sentences,
  );
  ```

- Every behaviour test of `TextInputHandler` is ported to `InputComposer`,
  `TextEditingControllerTarget` or `attachTarget`, and none is dropped.
- `rg '@internal' lib/src/controller/layered_keyboard_controller.dart` is
  empty.
- All the checks under "Rules for every phase" pass.

---

## Phase 4: building a keyboard

### Ids

- **`KeyId` is removed.** Every id is a `String`: key slots, layer names,
  sensor ids and panel ids.
  - `KeyboardLayer.bindings` is `Map<String, KeyBinding>`.
  - `KeySlot(String id, …)`.
  - `KeyBinding.id` is `String?`.
  - `KeyboardSensor.pressKey` is `String?`.
- `KeyboardKeymap.validate()` keeps catching unknown ids, with error
  messages that name the id and the layer.

### Keymap

- `KeyboardKeymap.layers` becomes `List<KeyboardLayer>`, keyed by
  `KeyboardLayer.name`.
- `layouts` becomes `List<KeyboardLayout>`, keyed by `KeyboardLayout.id`.
- Duplicate names or ids throw an `ArgumentError` from `validate()`.
- `defaultLayerName` is optional and defaults to `layers.first.name`.
- Lookups: `KeyboardLayer? layer(String name)`,
  `KeyboardLayout? layout(String id)`, and `Iterable<String> layerNames`.
- `copyWith` and `mapBindings` follow the change.

### Built-in keymaps

- **`UsEnKeymap`.** Replace `defaultKeymap`, `withEmojiKey`,
  `withNumberRow()`, `withPointingStick()` and `withPointingStickKey()`
  with:
  - `static KeyboardKeymap build({bool emojiKey = false, bool numberRow = false, PointingStickPlacement? pointingStick, double pointingStickSize = defaultPointingStickSize, PointingStickSensor pointingStickSensor = const PointingStickSensor(), SensorBinding pointingStickBinding = const DirectionBinding.arrows()})`
  - `static final KeyboardKeymap standard = build()`

  Keep `PointingStickPlacement`. Add a value for the key variant if
  `withPointingStickKey` is not already one of its values.
- **Other keymaps.** On every other keymap class, `defaultKeymap` becomes
  `standard`. On `NumericKeymap`, `decimalKeymap` becomes `decimal` and
  `signedKeymap` becomes `signed`.

### Per-key style

- `KeyBinding.themeOverride: KeyboardTheme?` is replaced by
  `style: KeyStyle?`.
- `KeyStyle` is a new `@immutable` class in `lib/src/theme/key_style.dart`
  with these fields, all nullable:
  - colors: `color`, `pressedColor`, `textColor`, `iconColor`
  - `border`
  - `textStyle`, `hintTextStyle`
  - `borderRadius`
  - `shadow`

  It has `copyWith`, `lerp`, `==` and `hashCode`. The key widget merges it
  over the theme's values for its role.

### `LayeredKeyboard` parameters

Group the parameters into two `@immutable` classes in
`lib/src/widgets/keyboard_options.dart`:
- **`KeyboardSizing`:** `width`, `height`, `bodyUnits`, `minWidth`,
  `maxWidth`, `baseWidth`, `minScale`, `maxScale`.
- **`KeyboardBehavior`:** `showPressPopups`, `showKeyHints`,
  `showKeyCaptions`, `alternatePopupOrientation`,
  `isDimmedOnAlternatePopup`, `enableAlternateSlide`,
  `alternateSlideThreshold`, `enableSpacebarTrackpad`,
  `enableKeyPressAnimation`, `enableFocusNavigation`, `shapeHitPolicy`,
  `longPressDuration`.

Each class has a const default constructor with today's defaults, plus
`copyWith`. `LayeredKeyboard` takes `sizing:` and `behavior:` in place of
those parameters.

`animationDuration` and `animationCurve` are removed from
`LayeredKeyboard` and `LayeredKeyboardInput`. Add
`showDuration`/`showCurve` to `KeyboardMotionTheme` if they aren't there,
and read them from the theme.

### `LayeredKeyboardInput` without copying the builder

- **Values from the field.** `LayeredKeyboardInput` publishes a scope,
  `LayeredKeyboardInputScope`: internal, not exported. It carries
  `feedback`, `textInputAction`, `textInputActionLabel`, the obscured flag,
  `suggestionProvider`, `suggestionTarget`, `strings`, `iconResolver` and
  `bodyUnits`.
  - `LayeredKeyboard` uses a value from the scope whenever its own
    parameter is null.
  - An obscured field turns press popups off unless `behavior` set
    `showPressPopups` explicitly. Make `showPressPopups` a nullable `bool?`
    in `KeyboardBehavior`, where null means "decide from the field, true
    otherwise".
- **New parameters.** `LayeredKeyboardInput` gains `theme`, `toolbar`,
  `footer`, `panels`, `sizing`, `behavior`, `language`, `languages`,
  `useSystemLanguage` and `fallbackLanguageId`.
  - The default builder uses them.
  - A null `theme` keeps today's platform theme, and a null `footer` keeps
    today's platform footer.
  - `keyboardBuilder` stays for full control.
- **Language.**
  - `language`/`languages`/`useSystemLanguage`/`fallbackLanguageId` feed
    the default keymap resolver and choose `strings`: the language's
    `strings`, else English.
  - `LayeredKeyboardInputOptions` gains `language`, with the same effect
    for its subtree.
  - `DefaultKeymapResolver.automaticLanguage` becomes `useSystemLanguage`.
- **Exit test.** A widget test shows that
  `LayeredKeyboardInput(theme: KeyboardThemes.materialDark, child: …)`
  on an obscured field gives a dark keyboard with no press popups, the
  field's Enter action and haptic feedback, without a `keyboardBuilder`.

### Exit gate

- The README keymap examples use lists and plain string ids.
- LayerBoy has no `MapEntry(KeyId(…))` and no repeated layer or layout
  names.
- The kiosk and theme recipes in the README need no `keyboardBuilder`.
- All the checks under "Rules for every phase" pass.

---

## Phase 5: renames and the migration table

### Renames

A mechanical pass across all packages, the examples, the tests, the READMEs
and the dartdoc:

| Old | New |
|---|---|
| `KeyboardKeymap` | `Keymap` |
| `LayeredKeyboardEvent.key` | `binding` |
| `LayeredKeyboardKey(definition:)` | `binding:` |
| `KeyBinding.id` | `fallThroughId` |
| `KeyBinding.char`, `KeyAlternate.char` | `KeyBinding.character`, `KeyAlternate.character` |
| `KeyAction`, `KeyChordAction`, `KeyboardAction.key`, `KeyboardAction.keyChord` | `DeviceKeyAction`, `DeviceKeyChordAction`, `KeyboardAction.deviceKey`, `KeyboardAction.deviceKeyChord` |
| `KeyboardAction.dismiss` | `KeyboardAction.dismissKeyboard` |
| `KeyboardAction.layerTap`, `KeyboardAction.modTap` | removed; `holdTap` documents the ZMK names |
| `KeyboardThemes.*` presets and builders | static members of `KeyboardTheme`: `KeyboardTheme.materialLight`, `.materialDark`, `.iosLight`, `.iosDark`, `.windowsLight`, `.windowsDark`, `.material(…)`, `.forPlatform(…)`; `KeyboardThemes.materialFromSeed` merges into `KeyboardTheme.fromSeed`; the `KeyboardThemes` class is removed |
| `KeyboardLanguages.builtIns` | `KeyboardLanguage.builtIns`; the `KeyboardLanguages` class is removed |
| `RegionSlot`, `RowRegion`, `FloatingRegion`, `RegionGeometry`, `KeyboardRegionTheme`, `KeyboardTheme.region` | `SensorSlot`, `RowSensor`, `FloatingSensor`, `SensorGeometry`, `KeyboardSensorTheme`, `KeyboardTheme.sensor` |
| `PlacedChild` | `CanvasChild` |
| `LayeredKeyboardHost` | `LayeredKeyboardOverlay` |
| `HostKeyboardLayout`, `HostKeyStroke`, `DeviceOutput.hostLayout` | `TargetKeyboardLayout`, `TargetKeyStroke`, `DeviceOutput.targetLayout` |
| `KeyboardToolbarItem.selected`, `.enabled` | `isSelected`, `isEnabled` |
| `KeyboardPanel.keepsToolbar` | `showToolbar` |
| other `bool` fields that don't start with `is`, `show`, `enable`, `has`, `should`, `can`, `allow` or `use` (`emphasized`, `repeat`, `repeats`, `reducedMotion`, `snapToPages`, `jumpsToTouch`, `playsDetents`, `hintScalesWithKey`, `highlightSourceKey`, `ignorePointer`, `revealCursor`, `releaseWithoutMovingTypesKey`) | each gets a prefix that reads as a question, chosen by the implementer and listed in the PR |

Internal (`lib/src`, not exported) names follow these renames so the code
stays consistent. File names follow class names (`keyboard_keymap.dart` →
`keymap.dart`, and so on).

### Docs

- **CHANGELOG.** Under `## 0.6.0-dev.1`, add a `### Migrating from
  0.5.0-dev.1` table that lists every rename and removal from phases 1–5,
  old to new.
- **AGENTS.md.**
  - Add a "Package boundary" section with the goal-1 rule and the list of
    companion packages.
  - Update the Architecture paths.
- **README "What you wire yourself".** Name the panels and devices
  packages.

### Exit gate

- None of the old names in the table appear in any package, example, test,
  README or dartdoc, except in the CHANGELOG migration table.
- All the checks under "Rules for every phase" pass.

---

## Phase 6: your own sensors and bindings

Builds on the final names from phase 5. When this phase is done, a sensor
written in a host's own package works exactly like a built-in one: it is
placed with `SensorSlot`/`RowSensor`/`FloatingSensor`, layers bind it in
`sensorBindings`, its presses go through `SensorKeyPress` and the
controller, and it is themed, focused and announced the same way.

### `sensor_kit.dart`

Add `packages/flutter_layered_keyboard/lib/sensor_kit.dart`, the third
public library, for packages that implement sensors. It exports:
- `SensorEngine`, the base class every built-in engine extends, with
  `canSwitch`. It is now documented as public API.
- `SensorEngineContext`, a new class: what an engine may use and nothing
  more. It is a facade over `KeyboardRuntime` and never exposes it. Members:
  - `SensorBinding? currentBinding`: read at each step, as the invariant
    requires
  - `KeyboardSensor get sensor`, `String get sensorId`
  - `void pressKey(String keyId)` and `void releaseKey(String keyId)`, which
    go through `SensorKeyPress`
  - `void tapAction(KeyboardAction action)`
  - `void emit(SensorEvent event)`
  - `void feedback(KeyboardFeedbackEvent event)`
  - `double? storedValue` and `void storeValue(double value)`
  - `DeviceOutput? get deviceOutput` and `KeyboardOutput get output`
  - `KeyboardClock get clock`
  - `void announce(String message)`, for screen readers
- `MotionTicker`, `RegionContact` (renamed `SensorContact`),
  `SensorPressVisuals` (today's `RegionPressVisuals`), `SensorEnvironment`
  (today's `RegionEnvironment`) and `DirectionOutput`. Name them in the PR.
- The painter building blocks a custom face needs: `SensorPalette` (today's
  `RegionPalette`) and `SensorOutline` (today's `RegionOutline`).
- The pure engines in `devices/engines/` that stayed in the core
  (`StickResponse`, `PointingStickCurve`, `ScrollCoasting`, …), so a custom
  sensor can reuse the same response curves.

Built-in engines change their constructors to take a
`SensorEngineContext` and nothing private. That proves the facade is
enough: **no built-in engine may reach `KeyboardRuntime` directly.**

### `CustomSensor`

Add `final class CustomSensor extends KeyboardSensor` to the sensor models,
exported from the main library:

```dart
const CustomSensor({
  required SensorEngine Function(SensorEngineContext context) createEngine,
  required Widget Function(BuildContext context, SensorFaceDetails details)
      buildFace,
  String? pressKey,
  String? semanticLabel,
  bool enableFocus = true,
});
```

- `SensorFaceDetails` (exported from `sensor_kit.dart`) carries the engine,
  the resolved `KeyboardSensorTheme`, the slot shape and its size, and
  whether the sensor is focused, pressed and disabled.
- The sensor engine host builds a `CustomSensor`'s engine with
  `createEngine`, in place of its built-in `switch`.
- The sensor's face widget builds it with `buildFace`, in place of a
  built-in painter.
- Gesture routing, cutouts around floating sensors, D-pad focus and
  semantics work as they do for built-in sensors.
- `KeyboardKeymap.validate()` accepts any binding on a `CustomSensor`; the
  engine decides what it understands.

### `CustomSensorBinding`

Add `final class CustomSensorBinding extends SensorBinding`, exported:

```dart
const CustomSensorBinding({required String id, Object? data});
```

- It may be bound to any sensor. A built-in engine treats it as no binding.
- `==` and `hashCode` use `id` and `data`.
- A custom engine reads it from `context.currentBinding`, so it changes
  with layers like any other binding.

### Theme extensions

`KeyboardTheme` gains
`Map<Object, KeyboardThemeExtension<dynamic>> extensions` and a lookup,
`T? extension<T>()`. This mirrors `ThemeData.extensions`: same
registration by type, and `copyWith` and `lerp` include the extensions.
- `abstract class KeyboardThemeExtension<T extends KeyboardThemeExtension<T>>`
  declares `copyWith` and `lerp`, and is exported from the main library.
- Custom sensors, panels and key label builders read their own tokens from
  the theme with `theme.extension<MySensorTheme>()`.

### Worked example

Add `example/lib/extensions/xy_pad.dart`: an XY pad sensor.
- It is a `CustomSensor` with its own `SensorEngine` and face.
- A `CustomSensorBinding('xy')` makes it report `SensorValueEvent`s.
- On another layer, a `DirectionBinding` turns it into arrow keys.
- Its color comes from a theme extension.

The example app shows it on a page. Its file may import only
`package:flutter_layered_keyboard/flutter_layered_keyboard.dart` and
`package:flutter_layered_keyboard/sensor_kit.dart`. A test in `example/`
checks those imports.

### Exit gate

- `rg 'KeyboardRuntime' packages/flutter_layered_keyboard/lib/src/gestures/sensor_engines`
  finds nothing.
- The XY pad works, and widget tests cover drag, value events, the layer
  switch to arrows, focus, and the semantics label.
- The README gets an "Extending the keyboard" section, starting with
  sensors.
- Goldens don't change.
- All the checks under "Rules for every phase" pass.

---

## Phase 7: your own actions, typing stages and device sinks

### Typed custom actions

- `CustomAction` stops being `final`. It becomes
  `abstract base class CustomAction extends KeyboardAction`, so hosts
  subclass it:

  ```dart
  final class ToggleTorchAction extends CustomAction {
    const ToggleTorchAction();
    @override
    String get semanticLabel => 'Torch';
  }
  ```

- `KeyboardAction.custom(String id, {Object? data})` stays and builds a
  private `_NamedCustomAction` with `id` and `data`. `id` and `data` move
  from `CustomAction` to that class, which is exported as
  `NamedCustomAction` so hosts can match it.
- A `CustomAction` subclass reports itself through `LayeredKeyboardEvent`
  and the activation listeners. It is valid in a `KeyBinding`,
  `KeyAlternate`, `HoldTapAction`, macro, toolbar item, radial menu item
  and every sensor binding.
- Overridable members, each with a default: `semanticLabel`, `label`,
  `icon`, `bool get isRepeatable` (false), and
  `bool get isDeviceAction` (false; see "Device sinks" below).

### Typing stages

- Add `abstract interface class InputStage` in
  `lib/src/composer/input_stage.dart`, exported, with:
  - `bool handle(LayeredKeyboardEvent event, TextTarget target)`
  - `void reset()`
  - `void dispose()`
- `WordComposer` is removed; `InputStage` replaces it with the same
  contract.
- `InputComposer(stages: List<InputStage>)` runs the given stages after
  macro expansion and before the double-space period. This replaces
  `wordComposer:`. The first stage that returns true consumes the event.
  `reset()` is called on every stage where `WordComposer.reset()` is called
  today.
- The built-in stages become public classes: `MultiTapStage` (already a
  class) and `HangulStage`. `MultiTapStage` stays always-on in front of the
  given stages, because multi-tap keys need it.
- **Languages carry their stages.** `KeyboardLanguage` gains
  `List<InputStage> Function() createInputStages`, which defaults to none.
  Korean returns `[HangulStage()]`. `LayeredKeyboardInput` and
  `attachTarget` add the active language's stages after the host's own.
  This replaces today's hidden rule that the Hangul stage runs whenever no
  `wordComposer` is set.
- **Worked example:** `example/lib/extensions/telex_stage.dart`, a small
  Vietnamese Telex stage (`aa` → `â`, `dd` → `đ`, `s` after a vowel →
  acute accent), registered through a custom `KeyboardLanguage`. Same
  import rule and import test as phase 6.

### Device sinks

- `DeviceOutput` becomes a plain `abstract class`: no `interface` modifier,
  so a host can extend it or implement it. Every method gets a no-op
  default, and every capability getter returns false or 0. A host that
  drives an RC car extends it and overrides only the gamepad methods.
- Add `void handleCustomAction(CustomAction action, {required bool isDown})`,
  no-op by default.
  - The controller calls it for a custom action whose `isDeviceAction` is
    true, when `output` includes devices, on press and on release.
  - Hold-tap, macros and sensor bindings reach it like any device action.
- `EmulatedInputSource` in the devices package extends `DeviceOutput` and
  keeps working.
- **Worked example:** `example/lib/extensions/log_device.dart`, a
  `DeviceOutput` that logs gamepad input and one custom device action, used
  by the gamepad page in the example. Same import rule and import test.

### Docs and rules

- **README.** "Extending the keyboard" gets a table that maps each kind of
  extension to its type and library:

  | Extension | Type | Library |
  |---|---|---|
  | Panel | `KeyboardPanel` | main, plus `panel_kit.dart` |
  | Sensor | `CustomSensor` | main, plus `sensor_kit.dart` |
  | Binding | `CustomSensorBinding` | main |
  | Action | `CustomAction` | main |
  | Typing stage | `InputStage` | main |
  | Device sink | `DeviceOutput` | main |
  | Key shape | `CustomKeyShape` | main |
  | Key content | `labelBuilder` | main |
  | Theme tokens | `KeyboardThemeExtension` | main |
  | Feedback | `KeyboardFeedback` | main |
  | Suggestions | `SuggestionProvider` | main |
  | Storage | `KeyboardDataStore` | main |
  | Keymap per field | keymap resolver | main |

  Then a short example for each kind.
- **AGENTS.md.** Add these Design Invariants:
  - "Every sealed family exported from the core has one documented
    `Custom…` escape hatch; a built-in feature never uses a private
    shortcut that a custom one could not."
  - "The worked extension examples in `example/lib/extensions/` import only
    public libraries."
- **CHANGELOG.** Add `Breaking:` entries for `WordComposer`, `CustomAction`
  and `DeviceOutput`, and add them to the migration table.

### Exit gate

- The Telex stage and the logging device have widget or unit tests in
  `example/`.
- Korean typing tests pass unchanged through the language-carried
  `HangulStage`.
- Goldens don't change.
- All the checks under "Rules for every phase" pass.

---

## Phase 8: your own key behaviours

A *behaviour*, in ZMK's sense, decides over time what a press means. Today
every behaviour (hold-tap, sticky layer, one-shot modifier, repeat) is
decided by closed type checks in `key_press_session.dart` and the
controller. This phase lets hosts write their own, and adds two built-in
behaviours written only on the public API to prove it.

### `KeyBehavior`

Add `abstract class KeyBehavior` in `lib/src/behaviors/key_behavior.dart`,
exported from the main library. A behaviour instance is immutable
configuration. Its per-press state lives in a `KeyBehaviorState` that it
creates for each press:

```dart
abstract class KeyBehavior {
  const KeyBehavior();
  KeyBehaviorState createState();
  String? get semanticLabel => null;
}

abstract class KeyBehaviorState {
  void onPress(KeyBehaviorContext context);
  void onRelease(KeyBehaviorContext context);
  void onOtherKeyPress(KeyBehaviorContext context, KeyBinding other) {}
  void onTimer(KeyBehaviorContext context, Object timerId) {}
  void onCancel(KeyBehaviorContext context) {}
}
```

- **One state per press.** A press creates the state. It lives until the
  behaviour calls `context.finish()`, or until the press is cancelled (key
  widget removed, keymap changed, controller disposed), which calls
  `onCancel`.
- **State that spans presses.** A behaviour such as tap-dance needs state
  across presses of the same key. `context.sharedState`, keyed by the
  binding's slot id and the behaviour instance, holds it and is cleared
  when the behaviour calls `context.resetShared()` or the keymap changes.
- **Hold-tap ordering.** `onOtherKeyPress` runs before the other key
  resolves, the way the hold-preferred flavour of hold-tap needs.
  `context.deferOtherKey()` holds that key's resolution until this
  behaviour finishes. The existing hold-tap code has this ordering
  already; reuse its mechanism.

### `KeyBehaviorContext`

A facade over `KeyboardRuntime`, exported, that never exposes it:
- **Act:** `void tap(KeyboardAction action)`,
  `void press(KeyboardAction action)`,
  `void release(KeyboardAction action)`. These go through the same path as
  a key's own action. Every `press` must be matched by a `release` before
  `finish()`; `finish()` releases anything still pressed and asserts in
  debug mode.
- **Time:** `void startTimer(Object id, Duration duration)`,
  `void cancelTimer(Object id)` and `KeyboardClock get clock`. Timers stop
  when the state finishes or is cancelled.
- **Read:** `String get currentLayerName`, `bool get isShifted`,
  `bool get isCapsLocked`, `Set<ModifierType> get activeModifiers`,
  `bool get isPrivate`, `KeyBinding get binding`,
  `Duration get tappingTerm`.
- **Look:** `void showAlternate(KeyAlternate? alternate)` previews what a
  release would type, in the key and its press popup.
- `void feedback(KeyboardFeedbackEvent event)` and
  `void announce(String message)`.
- `void finish()`, `Map<Object, Object?> get sharedState` and
  `void resetShared()`.

### Wiring

- Add `final class BehaviorAction extends KeyboardAction` with
  `final KeyBehavior behavior`, and the factory
  `const KeyboardAction.behavior(KeyBehavior behavior)`, plus
  `KeyBinding.behavior(KeyBehavior behavior, {label, icon, …})` with the
  same presentation parameters as the other `KeyBinding` factories.
- A `BehaviorAction` works anywhere an action does: a key, an alternate,
  a toolbar item, a radial menu item, and the press key of a sensor. It may
  not appear inside a macro, a hold-tap or another behaviour's emitted
  actions, because those would nest timelines; `validate()` rejects that
  with a clear message.
- Events: `LayeredKeyboardEvent` for a behaviour key reports `keyDown` and
  `keyUp` for the physical press. The actions the behaviour emits arrive as
  their own events with `effectiveAction` set and `isActivation` true,
  with the source binding as `binding`.
- The one-release-per-press invariant holds for the physical key and for
  every action the behaviour pressed.
- Screen readers: a double tap on a behaviour key with a screen reader on
  runs `onPress` then `onRelease` at once.

### Built-in behaviours on the public API

Both live in `lib/src/behaviors/` and import only what a host package could
(the main library's public types). A test checks the imports of that
directory:
- **`TapDanceBehavior({required List<KeyboardAction> taps, KeyboardAction? hold, Duration? tappingTerm})`.**
  - Each tap within `tappingTerm` (default: the controller's) of the last
    advances the count.
  - After the term with no further tap, it taps `taps[count - 1]`.
  - A tap past the end taps the last action.
  - Holding past the term on any tap presses `hold` until release. With no
    `hold`, the held tap counts as a tap.
  - Another key pressed during a dance resolves the dance first, then lets
    that key through.
  - The key shows the next tap's label as its hint when `taps` are
    characters.
- **`ModMorphBehavior({required KeyboardAction normal, required KeyboardAction morphed, Set<ModifierType> modifiers = const {}, bool whenShifted = true, bool keepModifiers = false})`.**
  - Emits `morphed` when Shift is on (if `whenShifted`) or any of
    `modifiers` is active, and `normal` otherwise.
  - With `keepModifiers` false, the triggering modifiers are released for
    the morphed action, as ZMK does.
  - The key's label follows the morphed action while it applies.

### Key data

`KeyBinding` gains `final Object? data`, for host metadata.
- It is part of `==`/`hashCode` and `copyWith`, and each factory takes it.
- `keyBuilder`, `labelBuilder` (through `KeyLabelInfo.binding`) and events
  (`event.binding.data`) can all read it.
- The package never reads it.

### Worked example

Add `example/lib/extensions/caps_behavior.dart`, a behaviour for a letter
key:
- tap types the letter
- hold past the tapping term types its first alternate
- double tap turns on Caps Lock

It is used on a page of the example app, with tests, and the same
public-imports-only test as phases 6 and 7.

### Docs

- Add "Key behaviour | `KeyBehavior` | main" to the "Extending the
  keyboard" table. Document tap-dance and mod-morph next to hold-tap in the
  README's Layers section, with their ZMK names (`&td`, `&mm`).
- Add combos (keys pressed together that trigger an action, ZMK's combos)
  to `ROADMAP.md` as a later keymap feature, noting that a combo resolves
  before behaviours.

### Exit gate

- Tap-dance and mod-morph have unit tests in `fake_async` for:
  - tap counts and timeouts
  - holds
  - interruption by another key
  - Shift and modifier morphing
  - modifier release
  - cancellation when the keymap changes mid-press
  - one release per press
- The example behaviour has widget tests.
- The existing hold-tap, sticky and one-shot tests pass unchanged.
- Goldens don't change.
- All the checks under "Rules for every phase" pass.
