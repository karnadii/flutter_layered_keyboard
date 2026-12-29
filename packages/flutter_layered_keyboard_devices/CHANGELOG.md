## 0.2.0-dev.1

Targets `flutter_layered_keyboard` `^0.8.0-dev.1`.

Breaking changes since 0.1.0-dev.2, with what to do about each:

- **`EmulatedInputSource.touchDown` and `touchMove` take a
  `TouchpadContactDetails`** from the core, with the `pointerId`, `x`, `y`,
  `pressure` and `radius` they had as parameters.

- **`EmulatedInputSource.auxiliaryAxis` returns an `AuxiliaryAxisRange`** in
  place of a record, with the same fields.

The device types this package takes from the core are marked `@experimental`
there, so the analyzer warns where you use them. See the core's changelog.

## 0.1.0-dev.2

Targets `flutter_layered_keyboard` `^0.7.0-dev.1`. No API or behavior changes
of its own.

## 0.1.0-dev.1

Targets `flutter_layered_keyboard` `^0.6.0-dev.1`.

- Initial release: the emulated device models that used to ship inside
  `flutter_layered_keyboard` — `EmulatedDevices` with its `EmulatedInputSource`
  (which implements the core's `DeviceOutput`), `EmulatedKeyboard`,
  `EmulatedMouse`, `EmulatedGamepad` and `EmulatedTouchpad` with their
  configs and states, `EmulatedDeviceEvent` and its subclasses, and the
  `EmulationClock`/`EmulationScheduler`/`EmulationTimer` time types with
  `FakeEmulationScheduler` in `testing.dart`.
- Guarded re-entrant `EmulatedDevices.dispose()`, post-dispose `setTargetLeds` /
  `setRumble` / `stopRumble` calls, and non-finite inputs and config values.
- Documented `moveMouse` logical-pixel units and the `CustomAction`
  (`isDeviceAction: true`) boundary on `EmulatedInputSource`.
