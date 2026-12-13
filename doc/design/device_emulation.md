# Design: device emulation

How `flutter_layered_keyboard` emulates real input devices (keyboard, mouse,
touchpad, pointing stick, gamepad) so that apps can build on-screen
controllers, and a later HID package can turn them into real HID reports.

Status: implemented in 0.4.0-dev.1, except the HID package and the transports.
Names and signatures may still change before 1.0.

> **Update (API cleanup, phase 2):** the stateful device models described
> below (`EmulatedDevices`, `EmulatedInputSource`, the keyboard, mouse,
> gamepad and touchpad models, their events and the emulation clock and
> scheduler) now live in `flutter_layered_keyboard_devices`. The core keeps
> the device vocabulary, the sensors and their engines, and the new
> `DeviceOutput` interface that an attached source implements and a
> controller drives. Read the type names below with that split in mind.

## 0. Scope and use cases

- **Covers `flutter_layered_keyboard` only.** Its keys, sensors and
  controller drive device models that behave like real hardware and map 1:1
  onto HID later.
- **Later, as sibling packages in the same pub workspace:** a pure Dart HID
  package and the transport packages. These appear in ROADMAP.md only (§8).
- **No backward compatibility** with earlier versions is needed for regions:
  no published version has them.

**Target use cases:**
- A phone app that acts as a gamepad, keyboard, mouse or touchpad for a PC,
  console or tablet:
  - directly as a Bluetooth HID device (Android)
  - through a receiver over Bluetooth or the local network
- An emergency keyboard or touchpad when the real one breaks.
- Custom remotes, such as an RC car, that read device state without HID.

## 1. Principles

1. **Copy the device boundary.**
   - **What the device does itself, we do:** TrackPoint transfer, legacy
     touchpad gestures, stick shaping, hat sectors and wheel detents.
   - **What the host does, we don't:** key repeat and pointer acceleration.
   - **Exception:** where a real device relies on a host driver that will not
     recognise a simulated device, we do it on the device, document it, and
     offer a raw mode. TrackPoint middle-button scrolling is the main case.
2. **Device state is the truth.**
   - Keys and sensors drive device models.
   - Apps and future adapters read device snapshots and events.
   - Sensor events report only what no device has: steps, values and gestures.
3. **Portable engines.**
   - **Allowed imports:** `lib/src/devices/engines/` imports only
     `dart:core`, `dart:math`, `dart:async` and `package:collection`.
   - **Plain data at the edges:** engines take plain records in (contacts,
     key edges) and emit plain outputs. They never see `KeyboardAction`,
     `PhysicalKeyboardKey`, `Offset` or annotations from Flutter.
   - The glue outside `engines/` maps those outputs to actions and keys.
   - A boundary test enforces the imports.
4. **Deterministic time.**
   - A monotonic `EmulationClock` and an injectable `EmulationScheduler`:
     `Stopwatch` and `Timer` in production, `FakeEmulationScheduler.advance()`
     in tests.
   - Never a `Ticker`.
   - Engines integrate over the actual elapsed time, clamped to at most 50 ms
     per step.
5. **Never leave anything held.** `releaseAll()` runs on app pause, inactive
   and hidden, on controller dispose and on source detach. It emits release
   edges and resets all axes to neutral, non-centering throttles included.
6. **Unscaled physical travel.**
   - These are in logical pixels and are **not** multiplied by the keyboard's
     scale factor, so the same finger travel gives the same output at any
     keyboard width:
     - `countsPerPixel`
     - `detentPixels`
     - TrackPoint displacement
     - touchpad distances

## 2. Device model (`lib/src/devices/`)

### EmulatedDevices

```dart
final devices = EmulatedDevices(
  keyboard: const EmulatedKeyboardConfig(),
  mouse: const EmulatedMouseConfig(buttons: 5, hasHorizontalWheel: true),
  gamepad: const EmulatedGamepadConfig(auxiliaryAxes: {...}),  // null = none
  touchpad: const EmulatedTouchpadConfig(
      widthMm: 100, heightMm: 65, maxContacts: 5, isClickpad: true),
  rumble: myRumbleFeedback,          // RumbleFeedback, no-op default
  clock: ..., scheduler: ...,
);
final controller = LayeredKeyboardController(keymap: k, devices: devices);
```

- **Sources:**
  - `devices.attach()` returns an `EmulatedInputSource`. Every controller and standalone
    control gets one.
  - Presses are reference-counted per source.
  - Analog axes are **owned** by the source that last moved them.
- **Detaching a source** releases only its own presses and zeroes only its
  own axes, so the two halves of a split gamepad stay independent.
- **The controller detaches its source synchronously in `dispose()`.** A
  controller never disposes `EmulatedDevices`.
- **One device per kind in 0.4:**
  - Devices are addressed by kind, not by id.
  - Several devices of a kind, and choosing one per action or region, come
    with the multi-device work, as a breaking change before 1.0. A reserved
    `deviceId` that always fails would only be dead weight for users.
  - A missing device fails loudly in debug mode. Input is never silently
    dropped.
- **Reading state:**
  - **Snapshots:** a `ValueListenable` per device.
  - **`devices.events`:** synchronous and strictly FIFO.
    - Carries key, button and hat edges, mouse motion and wheel, and
      touchpad frames.
    - Before any button edge, running engines (TrackPoint, coasting) are
      stepped up to `clock.now`.
- **`devices.releaseAll()`:** emits release edges and neutral axes before
  returning, so a pause flushes before the OS suspends the app.

### Keyboard device

- **Key identity is Flutter's `PhysicalKeyboardKey`.** Its `usbHidUsage` is
  `page << 16 | usage`.
- **Validation rejects keys that are not real HID usages:**
  - page 0x0000
  - Flutter's game-button page 0x0005
  - Keyboard page error codes 0x0007:0000 to 0x0007:0003
- **`ConsumerKeys` and `SystemKeys` adds const aliases for real consumer and system usages,**
  because Flutter puts volume and power on the Keyboard page, which macOS and
  Windows ignore for volume:
  - `ConsumerKeys.mute` = 0x000C00E2
  - `ConsumerKeys.volumeUp` = 0x000C00E9
  - `ConsumerKeys.volumeDown` = 0x000C00EA
  - `SystemKeys.power` = 0x00010081
  - and others
- **Labels and semantics come from a package-owned table**, because
  `PhysicalKeyboardKey.debugName` is null in release builds.
- **State:** held keys **in press order**. A future adapter uses that order
  for the one-slot consumer stack. The 8 modifiers are ordinary members.
- **Host LEDs:**
  - `KeyboardLeds?`, set through `setHostLeds(...)`; `null` means unknown or
    disconnected.
  - The controller listens to it and drives the Caps Lock and modifier
    indicators from host LEDs when they are known, and from local state
    otherwise.
  - It never changes the controller's local Caps Lock, and device output
    never adds Shift because of Caps Lock.

### Mouse device

- **State:** held buttons (left, right, middle, back, forward).
- **Events:**
  - `MouseMotion(dx, dy)` in fractional counts.
  - `MouseWheel(vertical, horizontal)` in fractional detents.
- **Signs follow HID:** Y positive is down, wheel positive is up, pan
  positive is right.
- **Left to the adapter:** quantising, splitting, rate limiting, boot
  downgrades and the Resolution Multiplier.
- **Ordering:** a button edge flushes pending motion first.

### Gamepad device

- **Buttons:**
  - Named by position: south, east, west, north, leftShoulder,
    rightShoulder, leftStickPress, rightStickPress, select, start, home.
  - Plus extras `misc1` to `misc4`.
- **Sticks and triggers:**
  - `leftStick` and `rightStick` as records, each axis from -1 to 1, Y
    positive down.
  - `leftTrigger` and `rightTrigger`, each from 0 to 1.
- **`auxiliaryAxes`:** throttle, rudder, twist, slider and dial. They are
  declared in `EmulatedGamepadConfig` with a range (bipolar from -1 to 1, or
  unipolar from 0 to 1) and a resting value.
- **Hat:**
  - Every hat input is broken into reference-counted cardinal directions
    (up, down, left and right): 4-way `gamepadDPad` keys, the 8-way
    D-pad and digital stick output.
  - Opposite directions cancel each other (SOCD neutral).
  - The result is eight directions clockwise from up, or neutral.
- **Rumble:**
  - `RumbleState(lowFrequency, highFrequency, leftTrigger?, rightTrigger?,
    duration?)`, with values from 0 to 1.
  - It is set by an adapter or the app, auto-stops through the scheduler,
    and is forwarded to `RumbleFeedback`.

### Touchpad contacts device

- **Static config, as a digitizer declares at connect time:** `widthMm`,
  `heightMm`, `maxContacts` and `isClickpad`. Flutter exposes no physical
  DPI, so the app supplies these.
- **Frames:** `TouchpadFrame(scanTime, contacts, isButtonPressed)`, where
  `scanTime` comes from the monotonic clock.
- **Each contact has:**
  - an `id`, a recycled slot from 0 to `maxContacts - 1`
  - `isTouching`
  - `isConfident`, false on cancel
  - a normalised position from 0 to 1
  - optional pressure (only when the platform's pressure range is real)
  - optional radius
- **Lift frame:**
  - A lift emits one final frame with `isTouching: false` and the same id.
  - A cancel does the same with `isConfident: false`, so a host aborts a
    pending tap.
- **`touchpadClick()`** sets `isButtonPressed` in multi-touch mode.

## 3. Keys

### Actions

```dart
KeyboardAction.key(PhysicalKeyboardKey.keyA)     // or ConsumerKeys.volumeUp
KeyboardAction.keyChord([controlLeft, metaLeft, arrowLeft]) // simultaneous
KeyboardAction.mouseButton(MouseButton.left)
KeyboardAction.gamepadButton(GamepadButton.south)
KeyboardAction.gamepadDPad(DPadDirection.up)  // 4-way, feeds the hat
KeyboardAction.touchpadClick()     // clickpad: left, or right in soft zone
```

- **`keyChord`:**
  - Bound to a key: presses in order on down, releases in reverse order on
    up.
  - Fired as a tap (from a swipe or a macro): holds for
    `minimumTapDuration`, which defaults to 10 ms.

### Routing

- **Explicit device actions always go to the device.** They fail validation
  when `EmulatedDevices` lacks that device.
- **`controller.output` (`KeyboardOutput`) (`textInput`, `emulatedDevices` or `both`)** decides only where
  text-capable actions go. It defaults to `textInput` without emulated devices and
  to `emulatedDevices` with them.
- **Emulated-device output:**
  - **A fixed table maps structural actions:**
    - enter, backspace, tab, space
    - the arrows, home, end, pageUp, pageDown
    - capsLock
    - `ShiftAction` to `shiftLeft`. It has no 600 ms or double-tap Caps Lock
      behaviour in emulated-device output; the host's Caps Lock key does that.
    - `ModifierType` to the left-side modifier keys
  - **Text goes through the host layout bridge:**
    - `EmulatedKeyboardConfig.hostLayout` gives the layout the host is set to;
      `HostKeyboardLayout.us` is the one built in.
    - `character` and `MacroAction` become the key strokes that type them, one
      character at a time, with Shift around a character that needs it.
    - Text without a layout, or with a character the layout cannot type, is
      dropped with a debug-mode warning. A macro goes whole or not at all.
    - Case is the host's to decide: hold Shift to type capitals, and the local
      one-shot Shift is added for a character key because a Shift tap holds no
      key. Caps Lock never adds Shift, since the host already flips the letter.
      In `both`, a Shift gesture that changes the local Caps Lock taps the
      host's as well, so the field and the host agree. Macros are literal.
    - A device Shift latches only when it was tapped: not after it applied to a
      key, was held long or was cancelled.
    - A character key keeps the gestures of a text key (press preview,
      alternates, slide) rather than the raw device ones, because it types.
  - **Dropped with a debug-mode warning:** panels, dismiss and clear.
  - `macroSequence` of device actions is allowed.
- **Both:**
  - The text handler acts on keyTap and keyRepeat.
  - The device acts only on keyDown and keyUp, never on repeat.
  - A text action types on the devices in its tap, once.
- **The text path ignores device-only output.** A `LayeredKeyboardInput` whose
  controller is in `KeyboardOutput.emulatedDevices` does not edit the field:
  the keys belong to another computer. `both` edits the field as well. Panels
  keep typing into their own search box.

### Press semantics for device keys

- **Pointer handling:**
  - Device keys bypass `TapGestureRecognizer` and `LongPressGestureRecognizer`.
  - They press on down and release on up, from raw pointer events.
  - No drag-off cancel, no repeat and no long-press haptics. A moved finger
    still releases normally.
  - No press preview by default.
  - **A character key is the exception:** with a host layout it types text, so
    it keeps the tap, preview, alternates and slide of a text key and types
    when it is lifted. Nothing goes to the host on down, so a press neither
    types twice nor makes the host repeat.
- **Press tokens:**
  - Each press records a token holding the device action resolved at down.
  - Release uses the token, so Shift, layer, output mode or clickpad-zone
    changes mid-hold release exactly what went down.
  - `activateHold`/`releaseHold` and hold-tap work with device actions
    through the same tokens.
- **Hold-tap:**
  - Nothing is sent on down.
  - An early lift, even a moved one, sends a synthetic tap: press, then
    release after `minimumTapDuration`.
  - A hold sends the hold action until lift.
- **Macros:** keys are pressed and released in sequence with
  `minimumTapDuration`. A repeated key gets an empty state between presses.
- **Semantics activation** of a device key sends a tap of
  `minimumTapDuration`.

### Feedback

- **Breaking change:** `KeyboardFeedback.perform(type, {KeyBinding? key})`.
- **New type:** `KeyboardFeedbackType.wheelDetent` for wheel ticks.

## 4. Regions and their sensors

### Infrastructure

- **Engines live on the controller**, in `SensorEngineHost`, keyed by sensor id,
  and survive touch sequences. One controller is one input source, so the
  source is not part of the key.
- **Registration:**
  - Every sensor of the keymap has an engine from the start.
  - This matters for the TrackPoint middle-button interceptor and the
    clickpad zone, because the button can be pressed before the region is
    touched.
- **`RegionPressSession` only captures and routes pointers.**
  - It forwards **every** finger's down, move, up and cancel.
  - Each event carries position, timestamp, pressure with min and max, and
    radius.
- **A sensor is hardware, a binding is what a layer makes of it**, as with the
  encoders of ZMK:
  - `KeyboardKeymap.sensors` installs a `KeyboardSensor` at a region id. Its
    options are physical: size of a detent, dead zones, curves.
  - `KeyboardLayer.sensorBindings` gives it a `SensorBinding` per layer.
  - A layer without a binding falls through to the next lower active layer.
    Touchpad gestures and directions do so one by one.
  - `SensorBinding.none()` switches a sensor off on a layer.
- **Presses are keys.** `pressKey` names a `KeyId` without a slot that layers
  bind in `bindings`, so a press can tap, hold or switch layers.
- **A layer change during a touch:**
  - Steps and gestures use the layer that is active when they happen.
  - What is held ends as it began: a direction, a button, an axis, a value, an
    open menu. Handing a deflected stick to another axis would make it jump.
- **Values belong to what they drive.** A knob keeps one value per binding, so
  the volume stays where it was while another layer uses the same knob.
- **`KeyboardRegionSurface`** renders from the engine state, not from the
  session.
- **Accessibility:**
  - Every region has semantics.
  - Triggers, wheels and non-centering sticks have a value plus increase and
    decrease actions.
  - Spring-back visuals honour reduced motion.
- **Validation:** `KeyboardKeymap.validate()` checks every sensor's
  options and that it supports what the layers bind to it.

### JoystickSensor

```dart
JoystickSensor(
  response: StickResponse(deadZone: 0.1, deadZoneShape: DeadZoneShape.radial,
      antiDeadZone: 0, outerDeadZone: 0.95, exponent: 1.0),
  origin: StickOrigin.fixed,                  // or .floating
  isSelfCentering: true,                      // false: stays put (throttle)
  directions: 8,                              // for a DirectionBinding
  pressKey: KeyId('l3'),
)
MotionBinding.leftStick()   // .rightStick() | .axes(x: AuxiliaryAxis.twist)
                            // | .mouse() | .scroll() | DirectionBinding
```

The dead zone is removed before rescaling, so output rises from 0 at its edge.

### DPadSensor

```dart
DPadSensor(directions: 8, diagonalAngle: pi / 6, pressKey: null)
DirectionBinding.hat()      // .arrows() | .wasd() | any actions
```

- **Directions:**
  - Hold their keys in emulated-device output.
  - Type and repeat in text mode.
  - A diagonal holds two, or runs its own action.

### TriggerSensor

```dart
TriggerSensor(axis: Axis.vertical, pressThreshold: 0.5, hysteresis: 0.05,
    pressKey: null, usesPressure: false)
MotionBinding.leftTrigger() // .rightTrigger() | .axis(AuxiliaryAxis.throttle)
```

- `usesPressure` takes effect only when `pressureMax > pressureMin`.
- A throttle combines `isSelfCentering: false` behaviour with a 1D extra
  axis.

### WheelSensor

```dart
WheelSensor(axis: Axis.vertical, detentPixels: 12, isNotched: false)
MotionBinding.scroll()                        // mouse wheel or pan
StepBinding(                                  // like a ZMK encoder
    increase: KeyboardAction.key(ConsumerKeys.volumeUp),
    decrease: KeyboardAction.key(ConsumerKeys.volumeDown))
```

`StepBinding` taps one action per whole detent, through the same
press-token path as keys.

- **Default:** fractional detents, so a later Resolution Multiplier gives
  smooth scrolling.
- **`isNotched: true`:** emits whole detents only.
- **Feedback:** a `wheelDetent` feedback fires on every whole-detent
  crossing in both modes.

### TouchpadSensor

The pad's options are on the sensor, its gestures in `TouchpadBinding`.

**`TouchpadMotion.pointer`:**
- **Pointer:** `countsPerPixel`. Acceleration is off by default.
- **Fingers landing and lifting:**
  - A landing grace window of about 35 ms.
  - After a gesture with two or more fingers, single-finger motion stays
    locked until every finger has lifted.
- **Taps:** 1, 2 and 3 fingers give left, right and middle, each
  configurable. About 180 ms plus a slop.
- **Tap-and-drag:** opt-in, with drag lock. It is documented that it delays
  taps.
- **Two-finger scrolling:**
  - Becomes fractional detents.
  - Dominant-axis lock with hysteresis.
  - `isNaturalScrolling` option.
  - Coasting is off by default.
- **Edge scrolling:** optional.
- **Swipes:**
  - Each 3- and 4-finger swipe direction binds to a `KeyboardAction`,
    usually a `keyChord`.
  - Unbound by default.
  - Presets: `TouchpadBinding.windows`, `.macos` and `.gnome`.
- **Pinch and turn:** a two-finger pinch zooms with Ctrl and the wheel by
  default. A turn and the gestures of four fingers bind to actions.
- **Clickpad:** `touchpadClick()` gives a right click when a finger rests in
  the optional bottom-right zone. Motion inside the zone is suppressed.

**`TouchpadMotion.scroll`:** one finger scrolls both axes as fractional
detents, with the same axis lock and natural-scrolling option. Taps and the
gestures of more fingers stay.

**`TouchpadMotion.multiTouch`** feeds the touchpad contacts device.

### RotaryEncoderSensor, KnobSensor and SliderSensor

- **`RotaryEncoderSensor`** is an endless knob with detents. It takes the
  bindings of a wheel and can be pressed.
- **`KnobSensor` and `SliderSensor`** are a rotary and a linear potentiometer
  with a value from 0 to 1, smooth or in `steps`.

### PointingStickSensor

```dart
PointingStickSensor(
    curve: PointingStickCurve.standard,  // dead zone, plateau, ramp, cap
    negativeInertia: 0.0,             // F + k·dF/dt on EMA-filtered input,
                                      // clamped so it never flips sign
    pressKey: null,                   // pressed by a short tap
    middleButton: MiddleButtonScrolling.onDevice)    // or .byHost
MotionBinding.mouse()       // .scroll()
DirectionBinding.arrows(repeat: DirectionRepeat.pulsed)     // or .hold
```

- **Force proxy:** displacement from the down point. Pressure is never used.
- **Velocity:** integrated over elapsed time, and emitted as mouse motion.
- **Mouse output has no arrow-pad overlay and no dimming.**
- **`onDevice`:**
  - The interceptor sits between the middle-button key and the mouse.
  - Middle held plus stick motion gives wheel and pan.
  - Middle released without motion gives a middle click on release.
  - Documented costs: click latency, and no middle-drag.

### Unchanged and removed

- **`RadialMenuSensor`** stays an app-level control that runs actions.
- **There is no event channel for regions.** Devices report what sensors do to
  them, and `addSensorEventListener` the steps, values and gestures.

## 5. Layout of the code

- **`lib/src/devices/`:** `EmulatedDevices`, sources, device models, `ConsumerKeys` and `SystemKeys` and
  the label table, clock and scheduler (the fake exported for tests),
  routing glue and lifecycle.
- **`lib/src/devices/engines/`:** the pure engines, behind the boundary
  test.
- **`lib/src/gestures/`:** pointer capture and routing only.

## 6. Testing

- **Engine tests in pure Dart, with the fake scheduler.**
- **Session tests:**
  - press tokens across layer, Shift and output-mode changes
  - no drag-off cancel and no recognizer haptics on device keys
  - hold-tap synthetic taps
  - reference counts and axis ownership per source
  - SOCD hat composition
  - `releaseAll` on lifecycle changes
- **Widget tests:**
  - each region's gestures produce the expected snapshots and events
  - individual finger lifts and cancels
  - hold preservation across layer changes
- **Example:** a device inspector (snapshots and event log) arrives in phase
  3A. Each later phase adds its demo, so feel can be tried on a phone.

## 7. Phases (one PR each, `main` stays green)

| # | Phase | Status | Size |
|---|---|---|---|
| 1 | Device core: `EmulatedDevices`, `EmulatedInputSource` reference counts and axis ownership, keyboard, mouse, gamepad and touchpad-multi-touch models, `ConsumerKeys` and `SystemKeys`, the label table and key validation, clock and scheduler with the fake, FIFO events and snapshots, `releaseAll`, `RumbleFeedback`, engine boundary test | Done (#32) | M |
| 2 | Controller and device keys: `devices` and `output`, lifecycle wiring to `releaseAll`, the new actions, `KeyPressSession` device semantics and press tokens, hold-tap, macros and chords, structural table including Shift, host LED indicators, feedback API change | Done (#33) | M |
| 3A | Region infrastructure: persistent engines keyed by region id, eager registration, per-finger forwarding with full contact data, non-destructive detach and hold preservation, surface rendering from engine state, example device inspector. Existing regions are ported onto it, with their events still in place | Done (#34) | M–L |
| 3B | Gamepad and wheel regions: Joystick, DPad, Trigger, ScrollWheel, semantics, gamepad demos switched to device state | Done (#35) | M |
| 4 | Touchpad: mouse, scroll and multi-touch modes, clickpad, swipe presets; the old trackpad and region events removed; demo | Done (#37) | M–L |
| 5 | TrackPoint: mouse output, curve, negative inertia, press-to-select, middle-button modes, arrow outputs; ThinkPad-style demo | Done (#38) | M |
| 6 | Docs, ROADMAP, CHANGELOG, release prep for 0.4.0-dev.1 | Done (#39) | S |
| 7 | Redesigned controls: caps, wells, sliding grips and feedback at the limits | Done (#41) | M |
| 8 | Regions as keys and between keys, with the pointing stick inside `UsEnKeymap` | Done (#42) | M |
| 9 | Touchpad gestures: pinch, turn, edge swipe and four fingers | Done (#43) | M |
| 10 | Rotary encoder, knob and slider, and sensor events | Done (#44) | M |
| 11 | Sensors with a binding per layer, replacing the region bindings of phases 3A to 10 | Done (#45) | L |
| 12 | `HostKeyboardLayout`: characters and macros as key strokes | Done (#46) | M |

## 8. ROADMAP additions (later, sibling packages)

- **HID package (pure Dart):**
  - **Devices and transport:** `Hid*` devices and descriptors (composite
    with report ids, or per USB interface), and a bidirectional
    `HidTransport` (input; output and feature; synchronous Get_Report;
    protocol mode; connect and disconnect).
  - **Report shapes:**
    - boot downgrades (USB without a report id, Bluetooth with ids 1 and 2)
    - an NKRO bitmap from 0x00 to 0x9F or 0xDF, not overlapping the
      modifiers
    - ErrorRollOver in 6KRO
    - a consumer stack
    - System Control
  - **Gamepad profiles:** standard (Rx/Ry) and xboxStyle (Z/Rz), a
    null-state hat (0x0F neutral), and symmetric signed axes.
  - **Mouse:** a leading-edge plus trailing-coalesce rate limiter, and the
    Resolution Multiplier defaulting to 1.
  - **Validation:** a Linux `/dev/uhid` smoke harness validates descriptors
    on a real OS before any transport ships.
- **Transports:**
  - **Android `BluetoothHidDevice` first.** The phone pairs as a real
    gamepad, keyboard or mouse, with no server. Constraints:
    - descriptor under ~500 bytes
    - mandatory `onGetReport` reply
    - a foreground service on API 34+
    - one app at a time, and OEM probing
    - about 60–90 Hz
  - **Linux USB gadget:** `f_hid` Get_Report limits, a worker isolate. The
    only path that works in the BIOS.
  - **Network bridge with a reference receiver app:**
    - a Linux `uhid` receiver first, for full fidelity
    - Windows and macOS user-mode receivers limited to keyboard and mouse
    - virtual gamepad drivers on Windows and macOS researched separately
      (ViGEmBus is archived; VHF and DriverKit need signing or entitlements)
    - TLS with QR/PIN pairing, and TCP
  - **Every transport has a dead-man release:** on a link drop or heartbeat
    timeout the receiver releases everything.
  - **A BLE-to-USB-HID dongle firmware (ESP32-S3 or nRF52840)** for iOS,
    which cannot be a HID peripheral.
- **Precision Touchpad descriptors:** physical units, input mode, contact
  count max, a placeholder 0xC5 blob. Windows 10/11 and Linux only.
- **Rumble:** a PID (0x0F) subset. Documented: Windows XInput games ignore
  generic HID gamepads unless Steam Input or a virtual Xbox driver sits in
  between.

## 9. Naming

The rule is to use the correct term, avoid ambiguity, and use no trademarks.

| Name | Why |
|---|---|
| `EmulatedDevices`, `EmulatedKeyboard`, `EmulatedMouse`, `EmulatedGamepad`, `EmulatedTouchpad` (+ `*Config`) | "Emulated" is the term for software standing in for hardware. It cannot be confused with the on-screen `LayeredKeyboard`, nor with the future wire-level `Hid*` types. Not "Virtual", which already means an on-screen keyboard; not "Hub", which is a USB device class |
| `EmulatedInputSource` | One attached controller or control. Presses and axes are owned per source |
| `EmulationClock`, `EmulationScheduler`, `FakeEmulationScheduler` | Time for the emulation only |
| `KeyboardOutput.textInput / .emulatedDevices / .both` | Where text-capable actions go |
| `ConsumerKeys`, `SystemKeys` | The HID Consumer Control and System Control usage names |
| `TouchpadSensor`, `TouchpadMotion.pointer / .scroll / .multiTouch` | "Touchpad" is the HID usage name ("Touch Pad"); "trackpad" is Apple's term. The pointer and multi-touch (digitizer) modes are the Windows terms |
| `PointingStickSensor`, `PointingStickCurve`, `MiddleButtonScrolling.onDevice / .byHost` | "Pointing stick" is the generic term; TrackPoint is Lenovo's trademark and appears in docs only. On-button scrolling, either emulated on the device or left to the host driver |
| `KeyboardSensor`, `SensorBinding`, `KeyboardLayer.sensorBindings` | ZMK's terms for encoders: a sensor is installed once and each layer binds it. "Region" stays the place in a layout |
| `HatSwitchPosition` (eight directions and neutral), `DPadDirection` (four buttons) | "Hat switch" is the HID usage; the D-pad buttons feed it |
| `GamepadButton.south / east / west / north / ...` | Positional names, as in SDL and the W3C standard gamepad, not brand letters |
| `AuxiliaryAxis.throttle / rudder / twist / slider / dial` | HID axis names beyond the two sticks and triggers |
| `StickResponse(deadZone, antiDeadZone, outerDeadZone, exponent)`, `DeadZoneShape.radial / .axial` | Standard gamepad tuning terms |
| `WheelSensor`, `StepBinding`, `KeyboardFeedbackType.wheelDetent` | The mouse "wheel" usage and its detents |
| `RumbleState`, `RumbleFeedback` | Standard gamepad term. Force feedback (HID PID) comes later |

## 10. Decisions taken

1. Sensors take part in layers fully: per-layer bindings that fall through, and
   held outputs that end as they began (§4).
2. Names follow §9.
