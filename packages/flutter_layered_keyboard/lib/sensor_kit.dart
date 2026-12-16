/// The building blocks of a sensor of a host's own making.
///
/// The main library, `flutter_layered_keyboard.dart`, is what a host
/// builds its keyboard with. This third public library holds what a
/// package that ships its own sensors builds those sensors with: the
/// engine base class and the context it works through, the contacts and
/// visuals of a touch, the direction and motion helpers, the palette
/// and outline a custom face draws with, and the pure response engines
/// the built-in sensors use.
///
/// ```dart
/// import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
/// import 'package:flutter_layered_keyboard/sensor_kit.dart';
/// ```
library;

export 'src/devices/engines/finger_transform.dart' hide classifyTwoFingers;
export 'src/devices/engines/hat_switch_composer.dart';
export 'src/devices/engines/knob_turn.dart';
export 'src/devices/engines/pointer_acceleration.dart';
export 'src/devices/engines/pointing_stick_transfer.dart';
export 'src/devices/engines/scroll_axis_lock.dart';
export 'src/devices/engines/scroll_coasting.dart';
export 'src/devices/engines/stick_response.dart';
export 'src/devices/engines/swipe_detector.dart';
export 'src/devices/engines/trigger_threshold.dart';
export 'src/devices/engines/wheel_detents.dart';
export 'src/gestures/sensor_direction.dart';
export 'src/gestures/sensor_engines/direction_output.dart';
export 'src/gestures/sensor_engines/motion_ticker.dart';
export 'src/gestures/sensor_engines/sensor_contact.dart';
export 'src/gestures/sensor_engines/sensor_engine.dart'
    show SensorEngine, SensorEnvironment, SensorPressVisuals;
export 'src/gestures/sensor_engines/sensor_engine_context.dart'
    show SensorEngineContext;
export 'src/gestures/sensor_engines/sensor_face_details.dart';
export 'src/gestures/sensor_engines/sensor_key_press.dart';
export 'src/widgets/sensor_painters.dart' show SensorOutline, SensorPalette;
