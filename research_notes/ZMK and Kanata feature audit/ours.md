# flutter_layered_keyboard — implemented keyboard behaviors (local audit, HEAD `00fe87302bf3fb427e0e3760e72aa471a220f55e`)

Scope: core `lib/` only unless a bullet explicitly says example/test. Method: read the model, controller, gesture, composer, device, and README sources cited inline; `rg -i` term searches over `lib/`, `README.md`, and `example/lib/` for the absence list. Line numbers are at HEAD above.

## 1. Every `KeyboardAction` variant/factory, grouped

### Takeaway
`KeyboardAction` is a sealed class with 43 concrete subclasses behind 47 factory constructors (`lib/src/models/keyboard_action.dart:17-218` factories, `:391-866` subclasses). `layerTap`/`modTap` are not new subclasses — they build a `HoldTapAction`. There is no flavor/preference, delay, or condition parameter on any variant except `holdTap.tappingTerm`.

### Cited Findings
- **Character/text.** `character(value)` → `CharacterAction` (inserts the string; upper-cased in the event when Shift/Caps single-char) — `lib/src/models/keyboard_action.dart:21-22,393-406`; controller case at `lib/src/controller/layered_keyboard_controller.dart:942-945`. `multiTap(characters)` → `MultiTapAction` (phone-keypad cycling; see §5) — `keyboard_action.dart:24-32,410-424`. `macro(value)` → `MacroAction` (inserts whole string at once) — `:174-175,745-757`. `macroSequence(actions)` → `MacroSequenceAction` (see §4) — `:177-180,761-775`. `tab()` → `TabAction` — `:131-132,671-673`. `space()`/`enter()` — `:40-44,437-444`. `backspace()` — `:34-35,427-429`. `deleteWord()` — `:37-38,432-434`.
- **Cursor/navigation.** `arrowLeft/Right/Up/Down()` — `keyboard_action.dart:97-107,571-588`. `home()`/`end()` (golden glyphs `Home`/`End`) — `:109-113,591-598`. `pageUp()`/`pageDown()` — `:115-119,601-608`.
- **Editing/clipboard/field.** `selectAll()` — `:134-135,686-688`. `undo()`/`redo()` (via `UndoHistoryController` in `TextInputHandler`) — `:137-145,676-683`. `cut()`/`copy()` (no-op without selection or in obscured field) — `:147-153,691-698`. `paste()` — `:155-156,701-703`. `clear()` (deletes all text) — `:158-159,706-708`. `dismiss()` → `DismissKeyboardAction` (asks host to close; host decides) — `:161-162,714-716`.
- **Shift/caps/modifiers.** `shift()` → `ShiftAction` (tap-toggle state machine, §7) — `keyboard_action.dart:46-47,447-449`. `capsLock()` → `CapsLockAction` — `:49-50,452-454`. `modifier(ModifierType)` → `ModifierAction`, `ModifierType = {ctrl, alt, meta, shift}` — `:121-122,611-623,629-641`.
- **Layers.** `layerTo(layerName)` (`&to`) — `:52-53,458-471`. `layerMomentary(layerName)` (`&mo`) — `:55-57,475-488`. `layerToggle(layerName)` (`&tog`) — `:59-61,492-505`. `layerSticky(layerName)` (`&sl`, one-shot) — `:63-66,509-522`. `transparent()` (`&trans`) — `:68-70,525-527`. `noop()` (`&none`) — `:94-95,566-568`.
- **Hold-tap.** `holdTap({required tap, required hold, Duration? tappingTerm})` → `HoldTapAction` — `keyboard_action.dart:72-78,531-563`. Sugar factories `layerTap(layerName, tapAction, {tappingTerm})` (hold = `LayerMomentaryAction`) — `:80-85,538-539`; `modTap(modifier, tapAction, {tappingTerm})` (hold = `ModifierAction`) — `:87-92,541-542`. `KeyBinding.holdTap(...)` mirrors it — `lib/src/models/key_binding.dart:494-524`.
- **Panels.** `openPanel(panelId)` / `closePanel()` — `keyboard_action.dart:164-172,723-741`. Panels stack beside layers and never change the active layer (controller `_pushPanel/_popPanel`, re-opening an in-stack panel drops panels above it) — `layered_keyboard_controller.dart:735-767,842-871`.
- **Custom.** `custom(id, {Map<String,Object?>? data})` → `CustomAction` — `keyboard_action.dart:124-129,649-668`. Controller emits it intact; consumer handles — `:126-127`; composer treats it as non-editing — `lib/src/composer/composer_rules.dart:24-43`.
- **Device keys (explicit).** `key(PhysicalKeyboardKey)` → `KeyAction` (press while held; any HID usage incl. `ConsumerKeys`/`SystemKeys` aliases) — `keyboard_action.dart:182-187,779-791`. `keyChord(List<PhysicalKeyboardKey>)` → `KeyChordAction` (down in list order, up reversed; tap holds `minimumTapDuration`) — `:189-195,795-809`. `mouseButton(MouseButton)` — `:197-201,813-826`. `gamepadButton(GamepadButton)` — `:203-207,830-843`. `gamepadDPad(DPadDirection)` — `:209-213,847-860`. `touchpadClick()` — `:215-218,864-866`.
- **Binding-level (not actions).** `KeyBinding` adds `shiftedLabel`/`shiftedAction` (used only when user Shift is on, §10), `alternates`, `id`, `enableBackspaceWordSwipe=true` default, `releaseWithoutMovingTypesKey=false` — `key_binding.dart:188-210,636-698`. Named convenience constructors exist for transparent/noop/shift/backspace/enter/space/char/layerTo/layerMomentary/layerToggle/layerSticky/holdTap/modifier/macro/macroSequence — `key_binding.dart:212-600`.

### Inferences
- The action vocabulary maps ~1:1 onto a ZMK subset (`&mo &lt &mt &tog &to &sl &trans &none`, macros) plus mobile-keyboard editing and emulated-device output; there is no parameter anywhere for timing windows other than `tappingTerm`, no condition/requirement lists, and no per-action repeat flag (repeat eligibility is hard-coded by action type in the gesture session, §6).

### Gaps
- None for the catalog itself; semantics of individual variants are detailed in the sections below.

## 2. Hold-tap decision logic

### Takeaway
Tap-vs-hold is **timeout-only**: a plain `Timer(tappingTerm)` started at pointer-down. No other-key interruption, no prior-idle requirement, no retro-tap, no quick-tap/repeat window, no flavors (`balanced`/`hold-preferred`/`tap-preferred`) exist anywhere in core.

### Cited Findings
- Default term is controller-wide `tappingTerm = 200ms`; per-key override via the action — `layered_keyboard_controller.dart:65,185-187`; `keyboard_action.dart:550-551`.
- Key path: on press, `if (action is HoldTapAction) { term = action.tappingTerm ?? controller.tappingTerm; _holdTapTimer = Timer(term, _onHoldTapTimeout); }` — `lib/src/gestures/key_press_session.dart:327-330`. `_onHoldTapTimeout` only re-checks pressed/suppressed/invalidated/released, then sets `_holdTapActivated`, suppresses the tap, stops repeat, fires long-press feedback, calls `controller.activateHold` — `key_press_session.dart:690-704`. Tap path cancels the timer and calls `tapKey`, whose `resolveTapAction` returns the `tap` half — `key_press_session.dart:781-796`; `key_binding.dart:724-733`. No code path in `KeyPressSession`/`KeyPressOwner` inspects other pointers/keys for a pending hold-tap (`key_press_owner.dart:7-91` is a per-pointer session map only).
- Hold activation (`activateHold`): `LayerMomentaryAction` pushes the layer; `ModifierAction`/`ShiftAction` register a held modifier; a device-capable hold is pressed on the devices and released by `releaseHold`; a `MacroSequenceAction` hold plays once; **any other hold action is simply run as a tap** via `tapKey(key, actionOverride: holdAction)` — `layered_keyboard_controller.dart:1198-1251`. Release pops layer / removes held modifier / releases last device hold — `:1254-1282`.
- Sensor path is the same timeout: `SensorKeyPress.down` arms `Timer(tappingTerm ?? controller.tappingTerm, _startHold)` unless `isHeldAlready`, which starts the hold immediately — `lib/src/gestures/sensor_engines/sensor_key_press.dart:32-60`. Its doc states a sensor press “goes through the controller like a key… so a hold-tap, a layer key and a device key all work” — `sensor_key_press.dart:9-13`.
- Search evidence: `rg -i "flavor|flavour|retro|priorIdle|requirePriorIdle|quickTap|preferHold|tapPreferred|holdPreferred|interrupt"` over `lib/` returns **no** hold-tap matches (only unrelated “balanced curve” for pointing stick and README “intercepted” for stick middle-button). The only configurable timing is `tappingTerm` (`keyboard_action.dart:77,84,91`; `key_press_session.dart:328`; `sensor_key_press.dart:43-47`).

### Inferences
- Versus ZMK/QMK hold-tap: this is the simplest “tap if released before term, else hold” behavior with no flavor tuning; rolling a chord (pressing a second key while hold-tap is pending) does **not** force either outcome — the second key simply resolves on its own, and the hold-tap still decides by its own timer.

### Gaps
- None; the two implementations (key session, sensor key press) were both read in full.

## 3. Layers: momentary, to, toggle, sticky, transparent, conditional

### Takeaway
Five layer actions plus conditional (tri-layer) rules, stacked in a fixed precedence: base < toggled < sticky < momentary (most-recent on top) < conditional. Missing bindings in the top layer are **blank**, not fallthrough — fallthrough happens only via an explicit transparent binding.

### Cited Findings
- Stack order and construction — `layered_keyboard_controller.dart:388-438`: 1) base, 2) toggled layers in keymap declaration order, 3) sticky, 4) momentary stack (remove+re-add so most recent is top), 5) conditional layers appended by an iterative closure. Duplicates suppressed; nonexistent layer names ignored.
- `layerTo`: sets `_baseLayerName`, **clears toggled and sticky**, invalidates cache; does not touch the momentary stack — `layered_keyboard_controller.dart:1006-1012`. Programmatic twin `switchLayer` — `:2193-2205`.
- `layerToggle`: toggles membership in `_toggledLayers`; special case — toggling the current base layer when base ≠ keymap default resets base to the default instead — `:694-708,1013-1017`.
- `layerMomentary`: pushed on `pressKey` if the layer exists, de-duplicated by key identity; popped on `releaseKey`/`releaseHold` — `:1177-1194,1304-1306,1339-1342`. Also reachable as a hold-tap hold (`_momentaryLayerNameFor`) — `:375-379`.
- `layerSticky` (one-shot): tapping toggles it (tap again disarms) — `:1018-1022`. It is consumed (popped) after the next tap **unless** the action is in the keep-list: Shift, CapsLock, Modifier, LayerTo, LayerMomentary, LayerToggle, LayerSticky, Transparent, OpenPanel, ClosePanel, Noop — `:887-898,1123-1128`. Device-output taps consume it on release via a per-press record — `:116,1324,1383-1404`.
- `transparent()` by position: rows-built slots are `auto:<row>:<column>` (splits append `:<part>`), and a transparent key with no `KeyId` resolves to the same slot id in lower active layers — `lib/src/models/keyboard_layer.dart:43-49`; `layered_keyboard_controller.dart:2151-2174`.
- Transparent by `KeyId`: with an id (e.g. built-ins `space`/`enter`/`backspace`/`shift` — `key_binding.dart:284,308,332,356`; `KeyBinding.transparent({id})` — `:212-236`), the first **real** (non-transparent) key with that id in reading order (`layout.keyIds`) of each lower layer wins; duplicates → first wins — `layered_keyboard_controller.dart:2176-2189`; `keyboard_layer.dart:51-53`. A lower transparent key with no id can redirect the search to its own id — `layered_keyboard_controller.dart:2166-2170`. Not found anywhere → `KeyBinding.noop()` — `:2173`.
- Resolution scope: only the **top** layer’s transparent bindings are resolved, and only for slots in the top layer’s layout; a slot with no binding is empty space (no fallthrough) — `layered_keyboard_controller.dart:2111-2149`; `keyboard_layer.dart:109-113`.
- `ConditionalLayer({required Set<String> ifLayers, required String thenLayer})` — `lib/src/models/conditional_layer.dart:10-18`. Semantics: fires when **every** `ifLayers` entry is in the active set (`ifLayers.isNotEmpty` guard, so an empty set never fires), `thenLayer` exists and is not already active; evaluation iterates to a fixed point (max `conditionalLayers.length` passes), so rules can chain (A+B→C, C+D→E) — `layered_keyboard_controller.dart:415-433`. Declared on the keymap as `conditionalLayers` — `lib/src/models/keyboard_keymap.dart:41,60`. No negation, no counts, no timeouts.
- Extra: `returnToDefaultLayerOnSpace` (controller opt-in, default false) resets base/toggled/sticky to default after a Space tap when no momentary layer is held — `layered_keyboard_controller.dart:62,167-177,1151-1166`.

### Inferences
- This is ZMK-complete for `&mo/&to/&tog/&sl/&trans/&none` + tri-layer, with two deliberate deviations a firmware user must note: (a) unbound slots are empty (ZMK-like) — fallthrough is opt-in per key via `transparent()`; (b) sticky-layer consumption has an explicit keep-list (modifiers/layer keys/panels don’t consume it).

### Gaps
- None.

## 4. Macros

### Takeaway
Two forms: whole-string insertion (`macro`) and ordered multi-action playback (`macroSequence`), flattened recursively to depth 16 with **no delays or timing parameters** anywhere.

### Cited Findings
- `macro(value)`: text pipeline inserts the entire string in one `replaceRange` — `lib/src/composer/input_composer.dart:488-489`; on device output it types per-rune via the host layout, all-or-nothing if a character is unmappable — `layered_keyboard_controller.dart:1740-1751,1895-1919`.
- `macroSequence(actions)`: text pipeline expands it synchronously, in order, before all other stages (`expandMacroSequence`), batching into one field update per key event — `input_composer.dart:19-22,139-143`; expansion flattens nesting, drops anything deeper than `maxMacroDepth = 16`, and preserves the originating layer name — `lib/src/composer/macro_expansion.dart:5-34`.
- Device output plays steps strictly sequentially, each held for `minimumTapDuration` (default 10 ms — `layered_keyboard_controller.dart:60`) before the next — `layered_keyboard_controller.dart:60,1615-1656`. Text steps become one keystroke-step per character — `:1628-1635`.
- No delay/wait action exists: `MacroSequenceAction` carries only `List<KeyboardAction> actions` — `keyboard_action.dart:759-775`; `rg -i "delay"` finds no macro-timing parameter (only `initialDelay` for key repeat, §6).

### Inferences
- Versus ZMK `&macro_press/release/tap` and QMK macros: comparable playback model, but there is no press/release split, no interval control, and no wait step — cadence is fixed by `minimumTapDuration` on devices and instantaneous (one batch) on the text path.

### Gaps
- None.

## 5. Multi-tap stage (character cycling)

### Takeaway
A text-only stage before the word stage: repeated presses of the **same** `MultiTapAction` key within 1 s cycle its characters by replacing the pending letter in place (as composing text); it settles on timeout or any other key. This is **not** a tap-dance — every press does the same kind of thing (type next char).

### Cited Findings
- Default timeout `InputComposer.defaultMultiTapTimeout = 1s`, configurable via `multiTapTimeout` on `InputComposer`/`TextInputHandler` — `input_composer.dart:67-83`; `lib/src/controller/text_input_handler.dart:54-68,98-103`.
- Cycling: `index = (pending.index + 1) % characters.length`, letter replaced in the composing range (plain replace in obscured fields), timer restarted — `lib/src/composer/multi_tap_stage.dart:195-229,275-281`. Case is frozen from the **first** press (`isUpperCase` captured at insert; later Shift changes don’t re-case) — `multi_tap_stage.dart:50-54,149-150,203`.
- Same-key test: identical-or-equal `KeyBinding` **and** equal `characters` list — `multi_tap_stage.dart:119-128`. The target must still exactly hold the stage’s `expectedValue`, else the press starts a new letter — `:71-76,130-136`.
- Settle conditions — `input_composer.dart:273-367`: timeout (`_onMultiTapTimeout`, `:389-407`); any other key settles it first, then processes normally (`:321-322`); `ArrowRight` settles and **consumes** the cursor move (`:301-310`; also `settleMultiTapOnArrowRight` `:208-216`); `Backspace` deletes the pending letter instead of a character (`:311-320`). Settling hands the letter to the word stage exactly once, as an ordinary character/space event — `:331-387`.
- Runs before the word stage and even in obscured/non-prose fields — `input_composer.dart:36-39,270-271`.
- Controller pre-stage: the first tap reports `characters.first` and consumes one-shot Shift like a character key — `layered_keyboard_controller.dart:946-954,1105-1108`. On **device** output, a multi-tap key instead types its **last** character (host cannot un-type) — `:1736-1739`; `keyboard_action.dart:28-30`.

### Inferences
- Firmware analogue is a phone-keypad multi-tap, not QMK tap-dance: there is one list of characters and one behavior (cycle). Per-tap-count different *actions* (e.g. tap=`,` double-tap=`?` triple-tap=layer) are not expressible — see §11.

### Gaps
- None.

## 6. Key repeat and key-gesture behaviors (backspace swipe, spacebar trackpad, alternate slide/long-press)

### Takeaway
Repeat is a hard-coded action whitelist with an accelerating cadence; three slide gestures (backspace word-swipe, spacebar trackpad, alternate slide-down) plus long-press alternates are gesture-layer behaviors with fixed thresholds.

### Cited Findings
- Repeat-eligible actions only: Backspace, Arrow×4, PageUp/PageDown, and Space **iff** the spacebar trackpad is off. Nothing else repeats (no characters, Enter, Tab, Home/End, DeleteWord) — `key_press_session.dart:987-998`.
- Cadence: `initialDelay=300ms`, `startInterval=80ms`, `intervalStep=5ms`, `rampTicks=10`, `minInterval=30ms`; gap after repeat n = `startInterval − n·intervalStep` floored at `minInterval` — `lib/src/models/keyboard_repeat_config.dart:14-63`; scheduler fires first tick after the delay, then arms `intervalForTick(tick)` — `lib/src/gestures/key_repeat_scheduler.dart:72-98`. Repeat feedback every 3rd tick — `key_press_session.dart:1000-1010`. Config is controller-level (`repeatConfig`) — `layered_keyboard_controller.dart:66,189-190`.
- Backspace word swipe: leftward delta strictly beyond −30 logical px deletes one word per crossing (anchor re-based each time), emits a synthetic `deleteWord` tap, stops repeat, suppresses the plain-backspace tap; per-key opt-out `enableBackspaceWordSwipe` (default true) — `lib/src/gestures/backspace_swipe_tracker.dart:9-45`; `key_press_session.dart:356-376`; `key_binding.dart:687-688`.
- Spacebar trackpad: activates after >15 px horizontal movement; then emits synthetic arrow taps — 1 char normally, 2 if 60 Hz-normalized velocity >8, 3 if >15 (fast tier also raises threshold ×1.5) — `lib/src/gestures/spacebar_trackpad_tracker.dart:74-163`; `key_press_session.dart:378-408`. Enabled by default (`LayeredKeyboard.enableSpacebarTrackpad = true`) — `lib/src/widgets/layered_keyboard.dart:81,186`. While active, Space does not type/repeat.
- Alternate slide-down: sliding down past `alternateSlideThreshold = 16` px (× scale factor) selects the first long-press alternate on lift; sliding back up cancels; excluded for Space, Backspace, HoldTap, LayerMomentary, repeating keys, and non-text device keys — `key_press_session.dart:122-131,727-768,453-471`. On by default (`enableAlternateSlide = true`) — `layered_keyboard.dart:80,183`.
- Long-press alternates: popup after `longPressDuration` (default 300 ms — `layered_keyboard.dart:85,207`); slide to highlight, lift to run the alternate’s action (any `KeyboardAction`); `releaseWithoutMovingTypesKey` makes a no-move release type the primary key — `key_press_session.dart:798-935`; `key_binding.dart:683-685`. A key with no alternates emits a `keyLongPress` event instead — `layered_keyboard_controller.dart:1435-1438`.

### Inferences
- Repeat/slide/trackpad semantics are fixed by action type and widget flags, not per-keymap; the only per-key knobs are `enableBackspaceWordSwipe`, `releaseWithoutMovingTypesKey`, alternates, and the controller `repeatConfig`.

### Gaps
- None.

## 7. Modifiers: Shift, Caps Lock, latching, one-shot effects, device chords

### Takeaway
Shift is a tap-toggle state machine (double-tap or long-press → Caps Lock); `ModifierAction` taps toggle latched modifiers in a set; by default modifiers auto-release after the next text-ish key, and an opt-in `latchModifiers` keeps only `ModifierAction(shift)`-originated Shift (plus other modifiers generally) latched. There is no dedicated one-shot/sticky-modifier action.

### Cited Findings
- `ShiftAction` tap logic: if Caps Lock on, or Shift on with no recent prior Shift tap → both off; else if Shift on and last Shift tap < `shiftDoubleTapTimeout` (default 300 ms) → Caps Lock **on**, Shift off; else Shift off; else Shift on. Any non-Shift tap clears the double-tap memory — `layered_keyboard_controller.dart:927-989,182-183`.
- Long-press Shift → Caps Lock after `shiftLongPressDuration` (default 600 ms; timer armed in `pressKey`, skipped in pure `emulatedDevices` output where the host owns timing) — `:63,179-180,1308-1321,1344-1350`.
- `CapsLockAction` tap toggles caps and clears Shift — `:990-993`. `setShift(true)` clears caps; `setCapsLock(true)` clears shift; automatic shift never downgrades a user shift — `:658-683`.
- `ModifierAction(type)` tap toggles `type` in `activeModifiers`; for `shift` it also drives `_isShifted` and records `_shiftFromModifierAction` — `:994-1005`. Held modifiers from hold-tap (`modTap`/hold=`ShiftAction`) are tracked per-key in `_heldModifiers` and removed on release — `:1204-1222,1238-1247,1259-1282`.
- One-shot consumption (default `latchModifiers=false`, ctor `:61`, getter/setter `:159-165`): after a text key (Character/MultiTap/Macro/MacroSequence) user-Shift is consumed unless `latchModifiers && shiftFromModifierAction`; Tab consumes Shift when not latching; when not latching, **all** pre-tap modifiers are removed after Text/Space/Enter/Tab — `:1096-1119`. With `latchModifiers=true` that removal is skipped and only ModifierAction-originated Shift survives keystrokes.
- `activeModifiers` always mirrors Shift/Caps as `ModifierType.shift` — `:561-576`.
- Device chords: `keyChord` presses keys in order, releases reversed — `keyboard_action.dart:189-195`; `_ChordInput` — `layered_keyboard_controller.dart:2331-2349`. Structural actions map to fixed device chords (e.g. SelectAll=Ctrl+A, Undo=Ctrl+Z, Redo=Ctrl+Y, Cut/Copy/Paste=Ctrl+X/C/V, DeleteWord=Ctrl+Backspace; assumed Windows/Linux host) — `:1798-1866`. Holding several device keys (incl. modifiers) composes naturally because each press is independent and refcounted per device — `lib/src/devices/emulated_devices.dart:82,201-231`.

### Inferences
- Versus QMK/ZMK sticky keys/OSM: the *effect* of a one-shot Shift exists (tap Shift → next letter capital → Shift off), and modifiers can be made sticky-ish via `latchModifiers`, but there is no `&sk`/OSM-style “arm modifier for next key” action with its own key type, and non-text keys (arrows etc.) do not consume Shift/modifiers in the text path.

### Gaps
- None.

## 8. Sensors and sensor bindings

### Takeaway
Ten concrete sensor types (plus a sealed `ValueSensor` parent), five sealed binding families, per-layer resolution with partial fill-in for Direction/Touchpad bindings, and engine-level `canSwitch` gates deciding whether a held touch may follow a layer change.

### Cited Findings
- Sensor types installed in `KeyboardKeymap.sensors` (hardware), each saying how the control feels; what it *does* is per-layer `sensorBindings` — `lib/src/models/keyboard_sensor.dart:16-32`; `lib/src/models/keyboard_layer.dart:115-119`. Concrete sensors: `TouchpadSensor` (sensitivity 1, tapTimeout 180 ms, tapSlop, landingGrace 35 ms, tap-and-drag/drag-lock/three-finger-drag flags, scrolling/edge/clickpad options, rotationStep 30°) — `keyboard_sensor.dart:96-220`; `JoystickSensor` (StickResponse/dead zone, fixed|floating origin, self-centering, 4|8 directions, optional pressKey) — `:241-304`; `PointingStickSensor` (curve, negative inertia, middle-button onDevice|byHost, direction dead zone, pulsed repeat 350→40 ms over distances 8→60 px) — `:331-455`; `DPadSensor` (4|8 sectors, diagonalAngle π/6, centerRadius 0.3, pressKey centre) — `:461-517`; `TriggerSensor` (axis, pressThreshold 0.5, hysteresis 0.05, optional pressure, self-centering, pressKey past threshold) — `:525-592`; `WheelSensor` (axis, detentPixels 12, notched flag) — `:602-642`; `RotaryEncoderSensor` (detentsPerTurn 24, motion automatic|turn|drag, pressKey) — `:673-716`; sealed `ValueSensor` (steps, initial/origin value 0..1) → `KnobSensor` (sweepAngle 270°) `:791-829` and `SliderSensor` (axis, jumpsToTouch) `:835-862`; `RadialMenuSensor` (sweep π, radius 96, deadZone 16, openThreshold 12) — `:888-964`. Engine-per-sensor mapping incl. shared `ValueEngine` for Knob/Slider — `lib/src/gestures/sensor_engines/sensor_engine_host.dart:200-241`.
- `pressKey` exists only on Joystick, PointingStick, DPad (centre), Trigger (threshold), RotaryEncoder — `keyboard_sensor.dart:268-269,383-384,486-487,558-559,689-690`. It names an ordinary `KeyBinding` id (no layout slot needed; in rows, `pressBindings`) resolved top-down with transparent fallthrough — `layered_keyboard_controller.dart:287-295`; `keyboard_layer.dart:66-67,74`. Presses go through `SensorKeyPress` → controller, so hold-tap/layer/device keys all work under a sensor switch — `sensor_key_press.dart:9-13,42-48`.
- Binding families (`lib/src/models/sensor_binding.dart`): `SensorBinding.none()` → `NoSensorBinding` (blocks lower layers) — `:49-88`; `StepBinding(increase, decrease)` — `:92-123`; `DirectionBinding` (up/down/left/right + 4 diagonals + `repeat`) with presets `.arrows()`, `.wasd()`, `.hat()` — `:145-285`; sealed `MotionBinding` with factories `.mouse(speed=1)`, `.scroll(speed=1)`, `.leftStick()`, `.rightStick()`, `.axes(x,y)`, `.leftTrigger()`, `.rightTrigger()`, `.axis(axis)` — `:292-470`; `RadialMenuBinding(items 1..8, maxItems=8)` — `:475-521`; `TouchpadBinding` (part of same file via `part`) — §9.
- Support matrix enforced at keymap validation (`KeyboardSensor.supports`): Touchpad→TouchpadBinding; Joystick→Direction + left/right stick + axes + mouse + scroll; PointingStick→Direction + mouse + scroll; DPad→Direction; Trigger→left/right trigger + axis; Wheel/Encoder→Step + scroll; Knob/Slider→axis (+Step only if `steps!=null`); Radial→RadialMenuBinding; all→`none` — `keyboard_sensor.dart:164-165,278-287,390-396,493-494,568-574,626,699,752-756,925-926`.
- Layer resolution: highest active layer binding wins; a missing sensor binding falls to the next lower active layer; same-kind bindings merge via `over()` (DirectionBinding fills per-direction, TouchpadBinding per-part — `sensor_binding.dart:64-68,234-248`; `touchpad_binding.dart:311-337`); different-kind stops the merge — `layered_keyboard_controller.dart:250-280`. `SensorBinding.none()` and `KeyboardAction.noop()` per-direction/gesture are the off switches — `sensor_binding.dart:139-140`; `lib/src/models/touchpad_binding.dart:5-10`.
- Held-touch gate `canSwitch(from,to)` (default `false` = keep the binding the touch began with): Wheel/DPad/RotaryEncoder → always `true`; Joystick → Direction→Direction only; PointingStick → mouse↔scroll or Direction→Direction; Touchpad → unless either side is `multiTouch`; Trigger/Value/Radial engines keep the default `false` — `sensor_engine.dart:192-199,223-227`; `wheel_engine.dart:30`; `dpad_engine.dart:32`; `rotary_encoder_engine.dart:44`; `joystick_engine.dart:63-64`; `pointing_stick_engine.dart:72-80`; `touchpad_engine.dart:178-180`. Sensor values for Knob/Slider are scoped per (sensorId, binding) and restored when the layer returns — `layered_keyboard_controller.dart:297-341`.
- Direction repeat modes: `DirectionRepeat.hold` (host repeats held device keys) vs `.pulsed` (re-tap; pointing-stick default) — `sensor_binding.dart:125-134,217-220`.

### Inferences
- Analogous to ZMK pointing devices/encoders but far broader (gamepad axes/triggers, values, radial menu) and with a stricter “held touch keeps its binding unless the engine opts in” rule — firmware comparison point: layer changes mid-hold are gated per engine, not universal.

### Gaps
- Per-engine inner geometry (curves, sectors) exists in `lib/src/devices/engines/` but was sampled, not exhaustively transcribed; the binding/action surface above is complete.

## 9. Device actions and emulated devices

### Takeaway
Explicit device actions always go to emulated devices regardless of output mode; structural actions route by `KeyboardOutput` (text / devices / both). Mouse wheel/motion and gamepad axes/triggers are reachable only via sensor `MotionBinding`s, not key actions (except D-pad hat via `gamepadDPad`).

### Cited Findings
- Output routing: `enum KeyboardOutput { textInput, emulatedDevices, both }`; explicit device actions bypass it — `lib/src/models/keyboard_output.dart:1-19`. Default: no devices → `textInput` (setting device modes without devices throws); with devices → `emulatedDevices` — `layered_keyboard_controller.dart:59,72-76,514-532`.
- `key(PhysicalKeyboardKey)`: validated HID usage (page 0, Flutter game-button page 5, and reserved Keyboard-page 0x70000–0x70003 rejected) — `layered_keyboard_controller.dart:1933-1934`; `lib/src/devices/emulated_devices.dart:636-656`. Label table covers letters/digits/modifiers/nav/F1–F12 — `lib/src/devices/emulated_key.dart:98-218`.
- Consumer keys (real HID Consumer page, since Flutter’s Keyboard-page ones are ignored by macOS/Windows for volume): `mute 0xE2, volumeUp 0xE9, volumeDown 0xEA, playPause 0xCD, scanNext 0xB5, scanPrevious 0xB6, stop 0xB7, brightnessUp 0x6F, brightnessDown 0x70, acBack 0x224, acHome 0x223` — `emulated_key.dart:10-49`. System keys (System Control page): `power 0x81, sleep 0x82, wakeUp 0x83` — `:55-64`. Both are used as `KeyboardAction.key(ConsumerKeys.x)`; there are no separate consumer/system action types.
- `keyChord(keys)`: ≥1 key enforced at controller construction; down in order/up reversed; synthetic tap holds `minimumTapDuration` (default 10 ms) — `keyboard_action.dart:189-195`; `layered_keyboard_controller.dart:60,99-104,1935-1943,2331-2349`.
- Mouse: `MouseButton {left,right,middle,back,forward}`; config `buttons` 3–5, `hasHorizontalWheel=false`, `countsPerPixel=1` — `lib/src/devices/emulated_mouse.dart:5-51`. `mouseButton(...)` key action requires a mouse in `EmulatedDevices` (validated up front) — `layered_keyboard_controller.dart:1944-1950`. Middle-button key actions route through the pointing-stick engine when present (on-device scrolling/click-on-release) — `:1778-1780,2444-2483`. Wheel/motion as key actions: **none** — wheel comes from `MotionBinding.scroll`/wheel sensors and touchpad scrolling.
- Gamepad: `GamepadButton` (south/east/west/north, shoulders, stick presses, select/start/home, misc1–4) — `lib/src/devices/emulated_gamepad.dart:13-58`; `GamepadAxis` (both sticks + both triggers) — `:61-79`; `AuxiliaryAxis {throttle,rudder,twist,slider,dial}` with per-axis config — `:82-147`. Key actions: `gamepadButton`, `gamepadDPad` (cardinals composed into an 8-way hat with SOCD cancellation) — `lib/src/devices/engines/hat_switch_composer.dart:11-158`. Stick/trigger/aux motion only via sensor `MotionBinding`s; missing devices/axes validated at construction — `layered_keyboard_controller.dart:1995-2069`.
- `touchpadClick()`: presses the touchpad engine’s click (left, or right in clickpad zone, or real touchpad button for multi-touch), else falls back to touchpad button / left mouse button — `layered_keyboard_controller.dart:2393-2442,1959-1966`.
- Touchpad gestures (sensor-side): `TouchpadBinding` parts — motion (`pointer|scroll|multiTouch|none`), speed, `TouchpadTapButtons` (1/2/3-finger buttons; standard L/R/M), `TouchpadZoom` (sealed: `controlWheel(detentsPerDoubling=7)`, `actions(zoomIn,zoomOut,scaleStep=1.2)`, `none`), rotate CW/CCW, one/two-finger double-tap, two-finger L/R swipe, right-edge swipe, 3-finger U/D/L/R, 4-finger U/D/L/R + pinch/spread/tap — `lib/src/models/touchpad_binding.dart:25-50,196-275`; presets `standard`, `windows`, `macos`, `gnome` — `:53-194`. Options incl. `TouchpadScrolling(detentPixels=12,isNaturalScrolling,enableCoasting)`, `EdgeScrolling(width=0.1)`, `ClickpadZone(0.5×0.2)` — `lib/src/models/touchpad_options.dart:58-240,247-382`. Gestures/lifts that bind nothing still report `SensorEvent`s to listeners — `touchpad_binding.dart:22-24`.
- Radial menu: sensor opens on flick past `openThreshold` or long-press; lift on highlighted item runs its action exactly like a key tap — `keyboard_sensor.dart:864-887`.

### Inferences
- This is an *emulated-device* model (state snapshots + `EmulatedInputSource` presses), not HID-to-host: the README itself says sending HID elsewhere “needs the planned sibling packages and does not exist yet” — `README.md:69-73`. Feature parity questions should therefore compare against ZMK/QMK *output behaviors* (which keys/axes/buttons can be driven), not transport.

### Gaps
- None for the action surface; deep engine curves (acceleration/coasting models in `lib/src/devices/engines/`) were inventoried by name only.

## 10. Text-pipeline behaviors mirroring firmware concepts

### Takeaway
`InputComposer` is a five-stage pipeline (macro expansion → multi-tap → word stage → double-space punctuation → auto-cap hint) with opt-in double-space period (default **off**) and pluggable word stage; dead keys/transliteration/CJK are explicitly unimplemented in core.

### Cited Findings
- Pipeline order and batching — `lib/src/composer/input_composer.dart:17-58,128-144`. `handle` edits text only; cursor/select/undo/field-action stay with the caller, who then applies `shiftFor` — `:41-55`.
- Auto-capitalization: `shiftFor` returns null for Shift/Caps/Modifier taps, null under `TextCapitalization.none` or Caps Lock, and for cursor moves only ever returns `false` (release an automatic capital) — `input_composer.dart:153-176`. `shouldCapitalizeAt`: `characters`→always; `words`→previous char is whitespace; `sentences`→start, after newline, or after `. ! ?` followed by spaces/tabs — `lib/src/composer/composer_rules.dart:86-116`. Automatic shift is flagged `isShiftAutomatic` and does **not** trigger `shiftedAction`/`shiftedLabel` (letters only) nor downgrade a user Shift — `key_binding.dart:719-733,789-817`; `layered_keyboard_controller.dart:461-463,658-671`; wired in `lib/src/controller/text_input_handler.dart:492-499`.
- Double-space period: `enableDoubleSpacePeriod` default **false** (opt-in) — `input_composer.dart:67-68,85-88`. When on: second space within `_doubleSpaceWindow = 300ms`, same cursor offset/text snapshot/stateKey, no selection, preceding pattern = word char + space, replaces previous space with `". "` — `:104-105,440-457`. Suppressed in obscured/non-prose fields via `allowsWordWork` (also excludes email/url/number/phone/name/streetAddress/etc. and autocorrect-off) — `:136-138`; `composer_rules.dart:70-83`.
- Word stage: `WordComposer` interface (`handle`/`reset`) is the plug point for dictionary/IME/autocorrect — `lib/src/composer/word_composer.dart:5-40`. Default `_ComposingWordComposer` only extends/shortens an active composing range (Character/Macro append, Backspace drops last grapheme), finishing composing on separators — `input_composer.dart:626-668`. Doc explicitly: “Dead keys, transliteration and CJK input are not implemented” — `:57-58`.
- Edit stage covers Character/Macro/Tab (`\t` or `tabSize` spaces, clamp 1–8)/Clear/Backspace/DeleteWord/Enter/Space; everything structural is a no-op here — `input_composer.dart:485-586`. Tab options — `:63-94`.
- Suggestions (brief, per brief): core ships `Suggestion`/`SuggestionProvider`/`SuggestionSession` and a strip widget; the host supplies the provider (no built-in dictionary) — `lib/src/suggestions/suggestion.dart:28,255`; `lib/src/suggestions/suggestion_session.dart:11`.
- Shifted symbols: `KeyBinding.char(v, shifted:)` sets `shiftedAction`/`shiftedLabel`; user Shift swaps the action, automatic Shift and Caps Lock alone do not (Caps only upper-cases single-char labels) — `key_binding.dart:358-388,636-640,719-749,789-817`.

### Inferences
- Firmware mirrors: auto-cap ≈ QMK auto-shift’s *capitalization* half only (no held-key shifting, §11); double-space period and the word stage are mobile-IME concepts with no firmware analogue; the pluggable `WordComposer` is the designated home for future dead-key/IME behavior.

### Gaps
- None.

## 11. Confirmed absences (with search evidence)

### Takeaway
None of the following exist in core `lib/` (or the example): combos, tap-dance, leader key, key sequences-as-input, key overrides, auto-shift, caps word, sticky/one-shot modifiers as an action, unicode input modes, quick-tap, or repeat-last-key. Nearest neighbors exist and are distinguished below.

### Cited Findings
- Evidence method: `rg -i` over `lib/`, `README.md`, `example/lib/` for `combo`, `tap-dance|tapDance`, `leader`, `keyOverride`, `auto-shift|autoshift`, `capsWord|caps word`, `stickyKey|sticky key`, `oneShotModifier|one-shot modifier`, `ucis`, `quickTap|quick tap`, `repeat-last`, `retro`, `priorIdle|requirePriorIdle`, `flavor|flavour` → **zero hits** in core and example for every term. The only “unicode” hits are RegExp `unicode:true` flags (`input_composer.dart:105`, `key_face.dart:260`, `suggestion.dart:145`); the only “key override” hit is a doc comment about per-key `tappingTerm` override (`keyboard_action.dart:550`); “sticky” hits are exclusively the sticky **layer** and shift-latch bookkeeping (§3, §7).
- **Combos/chords-as-input — ABSENT.** `keyChord(key list)` is a single key *emitting* simultaneous HID keys; there is no “press A+B together → C” detector anywhere (no combo state machine in controller/gestures; `KeyPressOwner` only binds pointers to already-resolved keys — `key_press_owner.dart:7-37`).
- **Tap-dance — ABSENT.** `MultiTapAction` cycles characters only (§5); hold-tap is binary timeout (§2). No per-count action lists exist in the model.
- **Leader key — ABSENT.** No leader state/key type; `leader` search is empty.
- **Sequences (input) — ABSENT.** `macroSequence` is an *output* sequence from one key (§4); there is no “type A then B within timeout → action” input matcher.
- **Key overrides (QMK `&os`/override maps) — ABSENT.** Shift-based substitution exists only as per-key `shiftedAction` (§10), not as modifier-conditioned global remaps.
- **Auto-shift — ABSENT.** Shift is only ever entered by tapping/holding Shift, modifiers, hold-tap hold, double-tap/long-press Caps paths, or the auto-capitalization hint (§7, §10); no held-letter auto-capitalization.
- **Caps word — ABSENT.** Only one-shot Shift consumption, Caps Lock toggle, and double-tap/long-press Shift→Caps (§7); no “capitalize until non-letter” mode.
- **Sticky keys / one-shot modifiers — ABSENT as an action.** Emergent equivalents only: `ShiftAction` tap is consumed by the next text key by default, and `latchModifiers` opt-in keeps modifiers latched (§7). `CharacterAction` docs even call it “a one-shot Shift” descriptively (`layered_keyboard_controller.dart:947`) — code behavior, not a sticky-key feature with its own binding type.
- **Unicode input modes (UCIS/hex) — ABSENT.** `ucis` search empty; text entry is literal strings/`character`/`macro` only.
- **Quick-tap / repeat-last-key — ABSENT.** Neither term nor concept appears; repeat is hold-to-repeat of the same key (§6), and hold-tap has no quick-repeat window (§2).

### Inferences
- A feature-parity table vs ZMK/QMK/Kanata should mark all of the above “not implemented,” with the documented nearest neighbors (keyChord, MultiTap, macroSequence, shiftedAction, one-shot Shift/latchModifiers) listed as partial analogues rather than equivalents.

### Gaps
- Absence is established by exhaustive term search plus full reads of the action model, controller, and gesture session; an exotic spelling not containing any searched term cannot be 100% excluded, but the sealed `KeyboardAction` hierarchy (§1) bounds what a key can do, and no combo/leader/dance fields exist on it or on `KeyBinding`.

## 12. README/doc claims vs code; example-only behaviors

### Takeaway
README claims match the code at HEAD (layers table, hold-tap/macros, sensors, device output); the only material simplifications are the held-touch sensor rule and the pre-1.0/emulated-transport caveats, which the README itself states.

### Cited Findings
- Claimed: “Layers: switch, hold, toggle, one-shot, transparent and conditional” + ZMK mapping table `&to/&mo/&tog/&sl/&trans/&none`, `&lt/&mt`, macro, tri-layer — all present (§1, §3) — `README.md:46,340-362`; package doc repeats ZMK naming — `keyboard_action.dart:12-13`.
- Claimed: hold-tap, macros, shifted symbols, press previews, long-press alternates, key repeat, backspace swipe, spacebar slide, auto-capitalization, pluggable word stage — all present (§2, §4, §6, §10) — `README.md:49-53,270-312`.
- Claimed sensor list (joystick, D-pad, trigger, wheel, touchpad, pointing stick, radial menu, rotary encoder, knob, slider) and binding matrix — matches §8/§9 exactly, including the validation rejection of unsupported pairs — `README.md:58-60,1506-1517`; `keyboard_sensor.dart:53-57`.
- Simplification to note: README “Held touches. Every detent and gesture does what the layer says at that moment” (`README.md:1528-1531`) is qualified in code by per-engine `canSwitch` gates (§8) — default engines keep the held binding.
- Transport caveat is explicit in README, not a doc/code mismatch: emulated devices are in-app state; HID egress “does not exist yet” — `README.md:69-73,1340-1348`.
- Example-only (not core features): `MathWordComposer implements WordComposer` (math editor word handling) — `example/lib/math_word_composer.dart:74`; example keymaps/scenes (`layers_keymap.dart`, `letters_keymap.dart`, `gamepad_scene.dart`, `knobs_example.dart`, `radial_menu_example.dart`, `pointing_stick_example.dart`, etc. — `example/lib/` listing) merely *use* core actions/sensors. The pluggable `WordComposer` hook itself is core (§10); its math implementation and the test-only dictionary composer (`test/input/word_composer.dart:8`) are not shipped behavior.

### Inferences
- No doc-vs-code feature mismatch was found; treat README §“What it does” (`README.md:42-67`) as an accurate inventory, with the `canSwitch` qualification above.

### Gaps
- Inventory is from source audit at HEAD `00fe873`; runtime behavior (web/desktop) was not exercised — no contradiction with docs is expected, but goldens/tests were not re-run for this audit.
