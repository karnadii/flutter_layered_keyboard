import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

/// How [KeyboardVibrationFeedback] decides whether a pulse is played.
///
/// A minor release may add values: end a `switch` with a default case.
enum KeyboardVibrationMode {
  /// As the phone's touch vibration setting says. The default.
  followSystem,

  /// Also when the phone's touch vibration is off.
  ///
  /// On Android this is a vibration of the phone's own, which the touch
  /// setting does not govern. On iOS there is no public way around the
  /// system's own switch, so this plays the same pulses as [followSystem].
  always,

  /// No pulse, whatever the phone says.
  off,
}

const MethodChannel _channel = MethodChannel(
  'flutter_layered_keyboard_haptics',
);

/// One pulse: its [kind] over the channel, how long it lasts, and how hard
/// it hits at a strength of 1, as a fraction of the motor's full amplitude.
class _Pulse {
  const _Pulse(this.kind, this.milliseconds, this.amplitude);

  /// The effect name the platform side reads.
  final String kind;

  /// How long the motor runs, in milliseconds.
  final int milliseconds;

  /// The amplitude at strength 1, from 0 to 1.
  final double amplitude;
}

/// A [KeyboardFeedback] that vibrates with a strength of its own.
///
/// Unlike the core's haptic feedback, which follows the phone in every case,
/// [KeyboardVibrationMode.always] also vibrates where the phone's touch
/// vibration is off, and [strength] says how hard. Pass it to
/// `LayeredKeyboard.feedback` or `LayeredKeyboardInput`:
///
/// ```dart
/// LayeredKeyboardInput(
///   feedback: const KeyboardVibrationFeedback(
///     mode: KeyboardVibrationMode.always,
///     strength: 0.7,
///   ),
///   child: child,
/// );
/// ```
///
/// Detents are answered at most once per [detentInterval], as in the core:
/// a motor cannot play the detents of a fast turn one by one. Other
/// platforms, and a missing plugin, answer nothing and never throw.
@immutable
final class KeyboardVibrationFeedback implements KeyboardFeedback {
  /// Creates vibration feedback for [mode] at [strength].
  const KeyboardVibrationFeedback({
    this.mode = KeyboardVibrationMode.followSystem,
    this.strength = 0.5,
  }) : assert(
         strength >= 0 && strength <= 1,
         'strength must be between 0 and 1',
       );

  /// The shortest time between two pulses for detents.
  static const Duration detentInterval = Duration(milliseconds: 30);

  // The pulses, by meaning. A press is a short full hit, a detent or a
  // cursor move a lighter tick, and a long press, a modifier or a gesture
  // a longer one. A release has none.
  static const _Pulse _keyPulse = _Pulse('key', 20, 1.0);
  static const _Pulse _tickPulse = _Pulse('tick', 10, 0.4);
  static const _Pulse _strongPulse = _Pulse('strong', 45, 1.0);

  static final Stopwatch _watch = Stopwatch()..start();

  // There is one motor, whatever the number of keyboards.
  static Duration? _lastDetent;

  /// Replaces the clock of [detentInterval] in tests.
  @visibleForTesting
  static Duration Function()? debugClock;

  static bool _isTooSoon() {
    final now = debugClock?.call() ?? _watch.elapsed;
    final last = _lastDetent;
    final wait = last == null ? detentInterval : now - last;
    // A clock that went back is another test's.
    if (!wait.isNegative && wait < detentInterval) return true;
    _lastDetent = now;
    return false;
  }

  /// Whether pulses follow the phone, always play, or never play.
  final KeyboardVibrationMode mode;

  /// How hard a pulse hits, from 0 to 1. Zero is silent in every mode.
  ///
  /// On Android [KeyboardVibrationMode.always] scales the amplitude with
  /// it (a phone without amplitude control gets a longer pulse instead);
  /// [KeyboardVibrationMode.followSystem] uses the system intensity for
  /// positive values. On iOS, where
  /// the two modes play the same, it is the intensity in both.
  final double strength;

  /// The pulse used for [event], or null when it gets none.
  _Pulse? _pulseFor(KeyboardFeedbackEvent event) {
    final key = event.key;
    return switch (event.type) {
      KeyboardFeedbackType.press =>
        event.isModifierKey ? _strongPulse : _keyPulse,
      KeyboardFeedbackType.longPress => _strongPulse,
      KeyboardFeedbackType.alternateHover => _tickPulse,
      KeyboardFeedbackType.cursorMove => _tickPulse,
      KeyboardFeedbackType.deleteWord => _strongPulse,
      KeyboardFeedbackType.repeat =>
        key?.action is BackspaceAction ? _tickPulse : _keyPulse,
      KeyboardFeedbackType.detent => _tickPulse,
      KeyboardFeedbackType.gesture => _strongPulse,
      KeyboardFeedbackType.limit => _tickPulse,
      // A release, and any moment a newer core reports that this version
      // doesn't know.
      _ => null,
    };
  }

  @override
  void perform(KeyboardFeedbackEvent event) {
    // Not a number is silent too: the assert is off in a released app.
    if (mode == KeyboardVibrationMode.off || !(strength > 0)) return;
    final pulse = _pulseFor(event);
    if (pulse == null) return;
    if (event.type == KeyboardFeedbackType.detent && _isTooSoon()) return;
    // A phone's browser says android or iOS as well, but has no plugin.
    if (kIsWeb ||
        defaultTargetPlatform != TargetPlatform.android &&
            defaultTargetPlatform != TargetPlatform.iOS) {
      return;
    }
    final int amplitude = (pulse.amplitude * strength * 255).round().clamp(
      1,
      255,
    );
    // A platform without the plugin fails the call, which must not break
    // typing.
    _channel
        .invokeMethod<void>('vibrate', <String, Object?>{
          'mode': mode == KeyboardVibrationMode.always
              ? 'always'
              : 'followSystem',
          'effect': pulse.kind,
          'durationMs': pulse.milliseconds,
          'amplitude': amplitude,
          'strength': strength,
        })
        .catchError((Object _) {});
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is KeyboardVibrationFeedback &&
          other.mode == mode &&
          other.strength == strength;

  @override
  int get hashCode => Object.hash(mode, strength);

  @override
  String toString() =>
      'KeyboardVibrationFeedback(mode: $mode, strength: $strength)';
}

/// What this phone can do. For a settings page.
@immutable
final class KeyboardVibrationCapabilities {
  /// Creates capabilities as [load] read them.
  const KeyboardVibrationCapabilities({
    required this.hasVibrator,
    required this.hasAmplitudeControl,
    this.isTouchVibrationEnabled,
  });

  /// Whether the phone has a motor to vibrate with.
  final bool hasVibrator;

  /// Whether the motor's strength can be set.
  ///
  /// Where it cannot, [KeyboardVibrationFeedback] answers a stronger
  /// setting with a longer pulse.
  final bool hasAmplitudeControl;

  /// Whether the phone's touch vibration is on.
  ///
  /// Null where the platform does not say: on iOS, and on Android when the
  /// setting cannot be read. Newer Android versions have more switches than this
  /// one, so a phone can stay silent although it says true.
  final bool? isTouchVibrationEnabled;

  /// Reads what this phone can do.
  ///
  /// A phone without the plugin, or a platform the plugin does not serve,
  /// reports no vibrator and no setting.
  static Future<KeyboardVibrationCapabilities> load() async {
    Map<Object?, Object?>? result;
    try {
      result = await _channel.invokeMapMethod<Object?, Object?>(
        'getCapabilities',
      );
    } catch (_) {
      // No plugin answers: nothing vibrates, and no setting is known.
      return const KeyboardVibrationCapabilities(
        hasVibrator: false,
        hasAmplitudeControl: false,
      );
    }
    final touch = result?['isTouchVibrationEnabled'];
    return KeyboardVibrationCapabilities(
      hasVibrator: result?['hasVibrator'] == true,
      hasAmplitudeControl: result?['hasAmplitudeControl'] == true,
      isTouchVibrationEnabled: touch is bool ? touch : null,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is KeyboardVibrationCapabilities &&
          other.hasVibrator == hasVibrator &&
          other.hasAmplitudeControl == hasAmplitudeControl &&
          other.isTouchVibrationEnabled == isTouchVibrationEnabled;

  @override
  int get hashCode =>
      Object.hash(hasVibrator, hasAmplitudeControl, isTouchVibrationEnabled);

  @override
  String toString() =>
      'KeyboardVibrationCapabilities(hasVibrator: $hasVibrator, '
      'hasAmplitudeControl: $hasAmplitudeControl, '
      'isTouchVibrationEnabled: $isTouchVibrationEnabled)';
}
