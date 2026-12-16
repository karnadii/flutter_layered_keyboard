import 'package:flutter/widgets.dart';

import '../gestures/key_press_owner.dart';
import '../gestures/sensor_press_owner.dart';

/// The press owners the keys and sensors below a keyboard share.
///
/// `LayeredKeyboard` places this beside its `LayeredKeyboardScope`, so a
/// press survives the widget of the key or sensor that started it.
/// Internal: not exported from any public library.
class KeyboardPressOwnersScope extends InheritedWidget {
  /// Creates a scope holding the shared [keyPressOwner] and
  /// [sensorPressOwner].
  const KeyboardPressOwnersScope({
    super.key,
    required this.keyPressOwner,
    required this.sensorPressOwner,
    required super.child,
  });

  /// The keyboard-level owner of key pointer bindings.
  final KeyPressOwner keyPressOwner;

  /// The keyboard-level owner of sensor pointer bindings.
  final SensorPressOwner sensorPressOwner;

  /// The scope above [context], or null.
  static KeyboardPressOwnersScope? maybeOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<KeyboardPressOwnersScope>();

  @override
  bool updateShouldNotify(KeyboardPressOwnersScope oldWidget) =>
      keyPressOwner != oldWidget.keyPressOwner ||
      sensorPressOwner != oldWidget.sensorPressOwner;
}
