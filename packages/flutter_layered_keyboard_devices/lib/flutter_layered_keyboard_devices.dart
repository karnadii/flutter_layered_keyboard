/// The emulated input devices for `flutter_layered_keyboard`.
///
/// [`EmulatedDevices`] models a keyboard and, optionally, a mouse, a gamepad
/// and a touchpad as stateful hardware. Pass an attached
/// [`EmulatedInputSource`], which implements the core's `DeviceOutput`, to a
/// `LayeredKeyboardController` as its `deviceOutput`, and read the device
/// snapshots and edges here.
library;

export 'src/devices/emulated_device_event.dart';
export 'src/devices/emulated_devices.dart';
export 'src/devices/emulated_gamepad.dart';
export 'src/devices/emulated_keyboard.dart';
export 'src/devices/emulated_mouse.dart';
export 'src/devices/emulated_touchpad.dart';
export 'src/devices/emulation_time.dart';
