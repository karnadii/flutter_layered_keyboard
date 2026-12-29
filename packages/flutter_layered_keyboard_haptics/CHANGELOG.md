## 0.2.0-dev.1

Targets `flutter_layered_keyboard` `^0.8.0-dev.1`.

Breaking changes since 0.1.0-dev.3, with what to do about each:

- **`VibrationCapabilities` is now `KeyboardVibrationCapabilities`,** like the
  names beside it. Rename it.

- **Both classes are `final`.** Keep one in a field instead of extending it.

Fixed:

- A feedback type that a newer core adds plays no pulse instead of stopping the
  package from compiling.
- Apps for iOS 13 and 14 can use the package. It asked for iOS 15 and needed
  nothing of it.
- A `strength` that is not a number is silent. In a released app it threw on
  every key press.
- No call goes out in a phone's browser, where no plugin answers it.

## 0.1.0-dev.3

Targets `flutter_layered_keyboard` `^0.7.0-dev.1`. No API or behavior changes
of its own.

## 0.1.0-dev.2

Targets `flutter_layered_keyboard` `^0.6.0-dev.1` and Flutter `>=3.44.0` (Dart `^3.12.0`).

- Make zero strength silent in every mode without throttling later detents.
- Scale pulse duration on Android without amplitude control, including API
  24–25, and use media audio attributes there.
- Report iOS haptic capabilities from the hardware.

## 0.1.0-dev.1

- Initial release. `KeyboardVibrationFeedback` answers keyboard events
  with motor pulses on Android and iOS: as the phone's touch vibration
  says, always where the phone allows it, or never, at a strength from 0
  to 1. `VibrationCapabilities.load()` reports what the phone can do.
