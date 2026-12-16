## 0.1.0-dev.2

In development and not yet published. Follows the core package to
0.6.0-dev.1; the minimum Flutter version is now 3.44.0 (Dart 3.12.0),
down from the declared 3.47.0, and CI tests that floor.

- Make zero strength silent in every mode without throttling later detents.
- Scale pulse duration on Android without amplitude control, including API
  24–25, and use media audio attributes there.
- Report iOS haptic capabilities from the hardware.

## 0.1.0-dev.1

- Initial release. `KeyboardVibrationFeedback` answers keyboard events
  with motor pulses on Android and iOS: as the phone's touch vibration
  says, always where the phone allows it, or never, at a strength from 0
  to 1. `VibrationCapabilities.load()` reports what the phone can do.
