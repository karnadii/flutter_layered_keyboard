/// The building blocks of a sensor of a host's own making.
///
/// The main library, `flutter_layered_keyboard.dart`, is what a host builds its
/// keyboard with. This third public library holds what a sensor of your own is
/// made of: the engine base class and the context it works through, the contacts
/// and visuals of a touch, the direction and motion helpers, and the palette and
/// outline a custom face draws with.
///
/// ```dart
/// import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
/// import 'package:flutter_layered_keyboard/sensor_kit.dart';
/// ```
///
/// This library is experimental, and so are `CustomSensor`,
/// `CustomSensorBinding` and `CustomSensorEvent`: a minor release may change
/// them. A package that ships a sensor should accept one minor version of this
/// one, such as `>=0.8.0 <0.9.0`.
library;

export 'src/devices/engines/hat_switch_composer.dart' show DPadSectors;
export 'src/gestures/sensor_direction.dart';
export 'src/gestures/sensor_engines/direction_output.dart' show DirectionOutput;
export 'src/gestures/sensor_engines/motion_ticker.dart';
export 'src/gestures/sensor_engines/sensor_contact.dart';
export 'src/gestures/sensor_engines/sensor_engine.dart'
    show SensorEngine, SensorEnvironment, SensorPressVisuals;
export 'src/gestures/sensor_engines/sensor_engine_context.dart'
    show SensorEngineContext;
export 'src/gestures/sensor_engines/sensor_face_details.dart';
export 'src/gestures/sensor_engines/sensor_key_press.dart';
export 'src/widgets/sensor_painters.dart' show SensorOutline, SensorPalette;
