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
  deviceOutput: devices.attach(),
);
```

Each device keeps a snapshot (`devices.keyboard.state`,
`devices.mouse!.state`, `devices.gamepad!.state`,
`devices.touchpad!.state`) and emits an edge only on a real change, delivered
to `devices.addEventListener` listeners. Presses are reference counted per
source and analog axes are owned by the source that moved them last, so two
controls do not disturb each other. `devices.releaseAll()` releases
everything every source holds and recentres every axis.

Tests that need to move time by hand can take a `FakeEmulationScheduler`
from `package:flutter_layered_keyboard_devices/testing.dart` as an
`EmulatedDevices` clock and scheduler, then call `advance`.
