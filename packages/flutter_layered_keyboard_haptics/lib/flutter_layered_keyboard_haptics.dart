/// Haptic pulses for a `LayeredKeyboard` with a switch and a strength of
/// their own.
///
/// [KeyboardVibrationFeedback] is a `KeyboardFeedback` for Android and iOS.
/// In [KeyboardVibrationMode.always] it vibrates on Android also where the
/// phone's touch vibration is off, and [KeyboardVibrationFeedback.strength]
/// says how hard. [KeyboardVibrationCapabilities] reports what a phone can do, for
/// a settings page.
library;

import 'src/keyboard_vibration_feedback.dart';

export 'src/keyboard_vibration_feedback.dart';
