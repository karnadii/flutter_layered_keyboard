## 0.1.0-dev.1

In development and not yet published. Follows the core package to
0.6.0-dev.1.

- Initial release: the emulated device models that used to ship inside
  `flutter_layered_keyboard` — `EmulatedDevices` with its `EmulatedInputSource`
  (which implements the core's `DeviceOutput`), `EmulatedKeyboard`,
  `EmulatedMouse`, `EmulatedGamepad` and `EmulatedTouchpad` with their
  configs and states, `EmulatedDeviceEvent` and its subclasses, and the
  `EmulationClock`/`EmulationScheduler`/`EmulationTimer` time types with
  `FakeEmulationScheduler` in `testing.dart`.
