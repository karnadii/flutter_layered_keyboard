# flutter_layered_keyboard_devices

[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

The emulated input devices for
[`flutter_layered_keyboard`](https://github.com/karnadii/flutter_layered_keyboard):
a keyboard, a mouse, a gamepad and a touchpad modelled as stateful hardware
that on-screen controls drive. An attached `EmulatedInputSource` implements
the core's `DeviceOutput`; pass it to a controller as its `deviceOutput` and
read the device snapshots and edges here.

> **Pre-1.0.** The API may still change in breaking ways. This package is
> developed beside the core and depends on a pre-release of it.

## Install

```sh
flutter pub add flutter_layered_keyboard_devices:^0.1.0-dev.1
```

## Use

```dart
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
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

The core keeps the device vocabulary — the device actions, `MouseButton`,
`GamepadButton`, `GamepadAxis`, `AuxiliaryAxis`, `DPadDirection`,
`HatSwitchPosition`, `ConsumerKeys`, `SystemKeys`, `EmulatedKeyLabel`,
`KeyboardLeds`, `TargetKeyboardLayout` and `KeyboardOutput` — and the sensors
that drive an output. This package keeps the models those sensors and keys
drive.

## The devices

`EmulatedDevices` models a keyboard, and optionally a mouse, a gamepad and a
multi-touch touchpad, as real hardware: each keeps a state, emits an edge only
on a real change, and maps onto a HID report later. A null config leaves that
device out; the keyboard is always present.

- `EmulatedKeyboard` — the held keys in press order, and the target LEDs
  the target last reported (`setTargetLeds`, or null while they are
  unknown). With a
  `targetLayout` in its config, character keys and text macros reach the devices
  as the key presses that type them; without one they are dropped from device
  output (see "Typing on the target" in the core README).
- `EmulatedMouse` — a mouse of 3 to 5 buttons, optionally with a horizontal
  wheel, reporting motion in counts (`countsPerPixel` scales logical pixels).
- `EmulatedGamepad` — buttons, two sticks, two triggers, a composed hat
  switch from the D-pad cardinals, auxiliary axes declared in its config with
  a range and resting value each, and rumble (below).
- `EmulatedTouchpad` — multi-touch digitizer frames: contacts normalised to
  the pad's active area in millimetres, recycled slots, a lift frame per
  contact (a cancel frame is not confident), and the pad's button.

Read a snapshot from `devices.keyboard.state`, `devices.mouse!.state`,
`devices.gamepad!.state` and `devices.touchpad!.state`. The states are
immutable values that notify only when they change, so a host UI can rebuild
from them directly.

## Sources

Input comes from `EmulatedInputSource`s, which `attach()` creates. Every
controller or standalone control gets its own source, so detaching one does
not disturb the other. Presses are reference counted per source — two sources
holding the same key keep it held until both release it — and analog axes are
owned by the source that moved them last. A source implements the core's
`DeviceOutput`, including the capability getters the controller validates
against (`targetLayout`, `keyboardLeds`, `mouseButtonCount`,
`hasHorizontalWheel`, `hasGamepad`, `hasTouchpad`, `auxiliaryAxis`) and
`releaseAll()`, which releases everything that source holds without
detaching it, so it stays usable.

`EmulatedInputSource` handles the four standard HID devices and leaves
`DeviceOutput.handleCustomAction` as a no-op; hosts that use
`CustomAction(isDeviceAction: true)` can wrap or subclass `DeviceOutput` or
listen to the controller's events.

`detach()` releases only what its source holds and stops it from driving the
devices. `devices.releaseAll()` does the same for every source at once —
every held key and button up, every axis back to its resting value, every
touchpad contact lifted, rumble stopped — such as when the app is paused.
`devices.dispose()` releases everything, detaches every source and frees the
device state; input from a detached source is ignored afterwards.

## Events

Listen to every edge with `devices.addEventListener`. Events are delivered
synchronously, in the order they happened (`EmulatedDeviceEvent` and its
subclasses):

| Event | What it reports |
| --- | --- |
| `EmulatedKeyEvent` | A keyboard key went down or up |
| `EmulatedMouseButtonEvent` | A mouse button went down or up |
| `MouseMotionEvent` | Mouse motion in counts |
| `MouseWheelEvent` | Wheel detents, vertical and horizontal |
| `EmulatedGamepadButtonEvent` | A gamepad button went down or up |
| `GamepadAxisEvent` | A fixed axis (stick or trigger) changed |
| `GamepadAuxiliaryAxisEvent` | An auxiliary axis changed |
| `HatSwitchEvent` | The composed hat position changed |
| `TouchpadFrameEvent` | A digitizer frame: contacts, button, scan time |

An event emitted from inside a listener is queued and delivered after the
current one, so a listener can safely drive input.

## Rumble

A gamepad's rumble is a `RumbleState` of motor strengths (0 to 1) with an
optional duration, sent to a `RumbleFeedback` sink the host provides — a
phone's vibration motor, say. `RumbleFeedback.none` (the default) discards
it. A state with a duration stops itself through the devices' scheduler when
the duration ends; `releaseAll` and `dispose` stop it at once.

## Time in tests

Time-based behaviour (rumble timeouts, touchpad frame timestamps) runs on an
`EmulationClock` and an `EmulationScheduler` — `SystemEmulationClock` and
`SystemEmulationScheduler` in production. Tests can pass one
`FakeEmulationScheduler` as both, from the testing library, and move time by
hand with `advance`:

```dart
import 'package:flutter_layered_keyboard_devices/testing.dart';

final time = FakeEmulationScheduler();
final devices = EmulatedDevices(clock: time, scheduler: time);
// ...
time.advance(const Duration(milliseconds: 100));
```

`testing.dart` exports only `FakeEmulationScheduler`.

## Example

[`example/`](https://github.com/karnadii/flutter_layered_keyboard/tree/main/packages/flutter_layered_keyboard_devices/example)
is a keyboard whose keys drive the emulated keyboard, mouse and
gamepad, with what each device holds shown as text above the keys.
