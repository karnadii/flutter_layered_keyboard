import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

/// Listens to [devices] and returns the list the events collect in.
List<EmulatedDeviceEvent> recordEvents(EmulatedDevices devices) {
  final events = <EmulatedDeviceEvent>[];
  devices.addEventListener(events.add);
  return events;
}
