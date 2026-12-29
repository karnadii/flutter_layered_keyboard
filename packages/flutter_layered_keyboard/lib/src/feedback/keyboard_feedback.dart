import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../copy_with.dart';
import '../models/key_binding.dart';
import '../models/keyboard_action.dart';
import '../models/keyboard_sensor.dart';

/// A moment in a key interaction that can be felt or heard.
///
/// A minor release may add values: end a `switch` with a default case.
enum KeyboardFeedbackType {
  /// A key or toolbar button went down.
  press,

  /// A key came back up.
  release,

  /// A long press or the hold part of a hold-tap started.
  longPress,

  /// The finger moved to another alternate.
  alternateHover,

  /// The spacebar trackpad moved the cursor.
  cursorMove,

  /// A swipe on Backspace deleted a word.
  deleteWord,

  /// A held key repeated. Sent for every third repeat.
  repeat,

  /// A wheel, encoder, knob or slider turned by whole detents.
  ///
  /// A fast turn sends one event whose
  /// [KeyboardFeedbackEvent.count] is the number of detents passed.
  detent,

  /// A touchpad gesture ran its action, or a drag was locked.
  gesture,

  /// A joystick, trigger or value reached the end of its travel.
  limit,
}

/// One moment of a key interaction, as reported to a [KeyboardFeedback].
@immutable
final class KeyboardFeedbackEvent {
  /// Creates an event for [type].
  const KeyboardFeedbackEvent(
    this.type, {
    this.key,
    this.sensorId,
    this.sensor,
    this.count = 1,
    this.isObscured = false,
  });

  /// What happened.
  final KeyboardFeedbackType type;

  /// The key involved, when the interaction comes from one.
  final KeyBinding? key;

  /// The id of the sensor involved, when it comes from one.
  final String? sensorId;

  /// The sensor involved, when it comes from one.
  final KeyboardSensor? sensor;

  /// How many of [type] happened at this moment.
  ///
  /// A fast turn passes several detents at once, and reports them as one
  /// event with this as their number.
  final int count;

  /// Whether the field being typed into hides its text.
  ///
  /// A sound can then answer every key the same way, so that listening does
  /// not tell one key from another.
  final bool isObscured;

  /// A copy with the given fields replaced.
  ///
  /// A field left out keeps its value, and null clears one that may be null.
  KeyboardFeedbackEvent Function({
    KeyboardFeedbackType type,
    KeyBinding? key,
    String? sensorId,
    KeyboardSensor? sensor,
    int count,
    bool isObscured,
  })
  get copyWith => _copyWith;

  KeyboardFeedbackEvent _copyWith({
    Object? type = unset,
    Object? key = unset,
    Object? sensorId = unset,
    Object? sensor = unset,
    Object? count = unset,
    Object? isObscured = unset,
  }) => KeyboardFeedbackEvent(
    given(type, this.type),
    key: given(key, this.key),
    sensorId: given(sensorId, this.sensorId),
    sensor: given(sensor, this.sensor),
    count: given(count, this.count),
    isObscured: given(isObscured, this.isObscured),
  );

  /// Whether [key] is a Shift, Caps Lock, modifier or layer key, which a
  /// feedback may answer with a pulse or a sound of its own.
  bool get isModifierKey => switch (key?.action) {
    ShiftAction() ||
    CapsLockAction() ||
    ModifierAction() ||
    OneShotModifierAction() ||
    LayerToAction() ||
    LayerMomentaryAction() ||
    LayerToggleAction() ||
    LayerStickyAction() => true,
    _ => false,
  };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is KeyboardFeedbackEvent &&
          other.type == type &&
          other.key == key &&
          other.sensorId == sensorId &&
          other.sensor == sensor &&
          other.count == count &&
          other.isObscured == isObscured;

  @override
  int get hashCode =>
      Object.hash(type, key, sensorId, sensor, count, isObscured);

  @override
  String toString() =>
      'KeyboardFeedbackEvent($type, key: ${key?.label}, '
      'sensorId: $sensorId, sensor: ${sensor.runtimeType}, '
      'count: $count, isObscured: $isObscured)';
}

/// Haptics, sounds or other responses to touching the keyboard.
///
/// Pass an implementation to `LayeredKeyboard.feedback`. To add sound while
/// keeping the default haptics, use [KeyboardFeedback.all], or delegate to
/// [KeyboardHapticFeedback]:
///
/// ```dart
/// class ClickFeedback implements KeyboardFeedback {
///   const ClickFeedback();
///
///   @override
///   void perform(KeyboardFeedbackEvent event) {
///     const KeyboardHapticFeedback().perform(event);
///     if (event.type == KeyboardFeedbackType.press) {
///       SystemSound.play(SystemSoundType.click);
///     }
///   }
/// }
/// ```
///
/// [perform] is all it will ever have to implement: what is new about a moment
/// comes with the event.
abstract interface class KeyboardFeedback {
  /// Feedback that does nothing.
  static const KeyboardFeedback none = _NoFeedback();

  /// Feedback that calls each of [parts] in order.
  ///
  /// A part that throws does not stop the others; the error is reported
  /// through [FlutterError.reportError]. Equal lists give equal feedback.
  static KeyboardFeedback all(List<KeyboardFeedback> parts) =>
      _AllFeedback(parts);

  /// Responds to [event].
  void perform(KeyboardFeedbackEvent event);
}

class _NoFeedback implements KeyboardFeedback {
  const _NoFeedback();

  @override
  void perform(KeyboardFeedbackEvent event) {}
}

class _AllFeedback implements KeyboardFeedback {
  _AllFeedback(List<KeyboardFeedback> parts)
    : parts = List<KeyboardFeedback>.unmodifiable(parts);

  /// The parts called, in order.
  final List<KeyboardFeedback> parts;

  @override
  void perform(KeyboardFeedbackEvent event) {
    for (final part in parts) {
      try {
        part.perform(event);
      } catch (error, stack) {
        FlutterError.reportError(
          FlutterErrorDetails(
            exception: error,
            stack: stack,
            library: 'flutter_layered_keyboard',
            context: ErrorDescription('while answering a key interaction'),
          ),
        );
      }
    }
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is _AllFeedback && listEquals(other.parts, parts);

  @override
  int get hashCode => Object.hashAll(parts);
}

/// The strength of a haptic pulse, matching [HapticFeedback].
///
/// A minor release may add values: end a `switch` with a default case.
enum KeyboardHapticType {
  /// No pulse.
  none,

  /// The platform's key pulse: [HapticFeedback.mediumImpact] on Android,
  /// where that is the keyboard tap, and [HapticFeedback.lightImpact]
  /// elsewhere.
  key,

  /// [HapticFeedback.lightImpact].
  light,

  /// [HapticFeedback.mediumImpact].
  medium,

  /// [HapticFeedback.heavyImpact].
  heavy,

  /// [HapticFeedback.selectionClick].
  selection,

  /// [HapticFeedback.vibrate].
  vibrate,
}

/// The default [KeyboardFeedback]: a haptic pulse per interaction.
///
/// Platforms without haptics ignore the pulses. A motor cannot play the
/// detents of a fast turn one by one, so those that follow within
/// [detentInterval] are left out.
@immutable
final class KeyboardHapticFeedback implements KeyboardFeedback {
  /// Creates haptic feedback with a strength for each interaction.
  const KeyboardHapticFeedback({
    this.press = KeyboardHapticType.key,
    this.modifierPress = KeyboardHapticType.heavy,
    this.longPress = KeyboardHapticType.medium,
    this.alternateHover = KeyboardHapticType.selection,
    this.cursorMove = KeyboardHapticType.selection,
    this.deleteWord = KeyboardHapticType.medium,
    this.backspaceRepeat = KeyboardHapticType.selection,
    this.detent = KeyboardHapticType.selection,
    this.gesture = KeyboardHapticType.medium,
    this.limit = KeyboardHapticType.selection,
  });

  /// The shortest time between two pulses for detents.
  static const Duration detentInterval = Duration(milliseconds: 30);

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

  /// Pulse when a key goes down, and when a key other than Backspace repeats.
  final KeyboardHapticType press;

  /// Pulse when a Shift, Caps Lock, modifier or layer key goes down.
  final KeyboardHapticType modifierPress;

  /// Pulse for [KeyboardFeedbackType.longPress].
  final KeyboardHapticType longPress;

  /// Pulse for [KeyboardFeedbackType.alternateHover].
  final KeyboardHapticType alternateHover;

  /// Pulse for [KeyboardFeedbackType.cursorMove].
  final KeyboardHapticType cursorMove;

  /// Pulse for [KeyboardFeedbackType.deleteWord].
  final KeyboardHapticType deleteWord;

  /// Pulse while a held Backspace repeats.
  final KeyboardHapticType backspaceRepeat;

  /// Pulse for [KeyboardFeedbackType.detent].
  final KeyboardHapticType detent;

  /// Pulse for [KeyboardFeedbackType.gesture].
  final KeyboardHapticType gesture;

  /// Pulse for [KeyboardFeedbackType.limit].
  final KeyboardHapticType limit;

  /// The pulse used for [event].
  KeyboardHapticType hapticFor(KeyboardFeedbackEvent event) {
    final key = event.key;
    return switch (event.type) {
      KeyboardFeedbackType.press => event.isModifierKey ? modifierPress : press,
      KeyboardFeedbackType.release => KeyboardHapticType.none,
      KeyboardFeedbackType.longPress => longPress,
      KeyboardFeedbackType.alternateHover => alternateHover,
      KeyboardFeedbackType.cursorMove => cursorMove,
      KeyboardFeedbackType.deleteWord => deleteWord,
      KeyboardFeedbackType.repeat =>
        key?.action is BackspaceAction ? backspaceRepeat : press,
      KeyboardFeedbackType.detent => detent,
      KeyboardFeedbackType.gesture => gesture,
      KeyboardFeedbackType.limit => limit,
    };
  }

  @override
  void perform(KeyboardFeedbackEvent event) {
    final pulse = switch (hapticFor(event)) {
      KeyboardHapticType.none => null,
      KeyboardHapticType.key =>
        defaultTargetPlatform == TargetPlatform.android
            ? HapticFeedback.mediumImpact
            : HapticFeedback.lightImpact,
      KeyboardHapticType.light => HapticFeedback.lightImpact,
      KeyboardHapticType.medium => HapticFeedback.mediumImpact,
      KeyboardHapticType.heavy => HapticFeedback.heavyImpact,
      KeyboardHapticType.selection => HapticFeedback.selectionClick,
      KeyboardHapticType.vibrate => HapticFeedback.vibrate,
    };
    if (pulse == null) return;
    if (event.type == KeyboardFeedbackType.detent && _isTooSoon()) return;
    // A platform without haptics fails the call, which must not break typing.
    pulse().catchError((Object _) {});
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is KeyboardHapticFeedback &&
          other.press == press &&
          other.modifierPress == modifierPress &&
          other.longPress == longPress &&
          other.alternateHover == alternateHover &&
          other.cursorMove == cursorMove &&
          other.deleteWord == deleteWord &&
          other.backspaceRepeat == backspaceRepeat &&
          other.detent == detent &&
          other.gesture == gesture &&
          other.limit == limit;

  @override
  int get hashCode => Object.hash(
    press,
    modifierPress,
    longPress,
    alternateHover,
    cursorMove,
    deleteWord,
    backspaceRepeat,
    detent,
    gesture,
    limit,
  );
}

/// Plays the system's click. Silent on the web and on desktops.
@immutable
final class SystemSoundFeedback implements KeyboardFeedback {
  /// Creates system sound feedback.
  const SystemSoundFeedback({this.shouldPlayDetents = false});

  /// Whether a detent also plays [SystemSoundType.tick].
  ///
  /// Only iOS has that sound; elsewhere the call does nothing.
  final bool shouldPlayDetents;

  @override
  void perform(KeyboardFeedbackEvent event) {
    final type = switch (event.type) {
      KeyboardFeedbackType.press ||
      KeyboardFeedbackType.repeat => SystemSoundType.click,
      KeyboardFeedbackType.detent when shouldPlayDetents =>
        SystemSoundType.tick,
      _ => null,
    };
    if (type == null) return;
    // A platform without the sound fails the call, which must not break typing.
    SystemSound.play(type).catchError((Object _) {});
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SystemSoundFeedback &&
          other.shouldPlayDetents == shouldPlayDetents;

  @override
  int get hashCode => shouldPlayDetents.hashCode;
}

/// Drops events that come from a sensor, and passes the rest on.
class _WithoutSensorFeedback implements KeyboardFeedback {
  const _WithoutSensorFeedback(this._wrapped);

  final KeyboardFeedback _wrapped;

  @override
  void perform(KeyboardFeedbackEvent event) {
    if (event.sensorId != null) return;
    _wrapped.perform(event);
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is _WithoutSensorFeedback && other._wrapped == _wrapped;

  @override
  int get hashCode => _wrapped.hashCode;
}

/// What a settings page offers.
@immutable
final class KeyboardFeedbackSettings {
  /// Creates feedback settings.
  const KeyboardFeedbackSettings({
    this.enableHaptics = true,
    this.enableSounds = false,
    this.enableSensorFeedback = true,
  });

  /// Settings from [json], as [toJson] made it.
  ///
  /// Unknown keys are ignored, and a value that is not a bool falls back to
  /// its default. It never throws.
  factory KeyboardFeedbackSettings.fromJson(Map<String, Object?> json) {
    bool value(String key, bool fallback) =>
        json[key] is bool ? json[key]! as bool : fallback;
    return KeyboardFeedbackSettings(
      enableHaptics: value('enableHaptics', true),
      enableSounds: value('enableSounds', false),
      enableSensorFeedback: value('enableSensorFeedback', true),
    );
  }

  /// Whether haptic pulses answer touches.
  final bool enableHaptics;

  /// Whether the system's click answers touches.
  final bool enableSounds;

  /// Whether sensors answer touches.
  ///
  /// Off drops every event that comes from a sensor, a sensor's own press
  /// with its detents.
  final bool enableSensorFeedback;

  /// The feedback these settings ask for.
  KeyboardFeedback toFeedback({
    KeyboardFeedback haptics = const KeyboardHapticFeedback(),
    KeyboardFeedback sounds = const SystemSoundFeedback(),
  }) {
    final parts = <KeyboardFeedback>[
      if (enableHaptics) haptics,
      if (enableSounds) sounds,
    ];
    final KeyboardFeedback feedback = switch (parts.length) {
      0 => KeyboardFeedback.none,
      1 => parts.single,
      _ => KeyboardFeedback.all(parts),
    };
    return enableSensorFeedback ? feedback : _WithoutSensorFeedback(feedback);
  }

  /// The settings as JSON, for a store of the app's own.
  Map<String, Object?> toJson() => <String, Object?>{
    'enableHaptics': enableHaptics,
    'enableSounds': enableSounds,
    'enableSensorFeedback': enableSensorFeedback,
  };

  /// A copy with the given fields replaced.
  ///
  /// A field left out keeps its value, and null clears one that may be null.
  KeyboardFeedbackSettings Function({
    bool enableHaptics,
    bool enableSounds,
    bool enableSensorFeedback,
  })
  get copyWith => _copyWith;

  KeyboardFeedbackSettings _copyWith({
    Object? enableHaptics = unset,
    Object? enableSounds = unset,
    Object? enableSensorFeedback = unset,
  }) => KeyboardFeedbackSettings(
    enableHaptics: given(enableHaptics, this.enableHaptics),
    enableSounds: given(enableSounds, this.enableSounds),
    enableSensorFeedback: given(
      enableSensorFeedback,
      this.enableSensorFeedback,
    ),
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is KeyboardFeedbackSettings &&
          other.enableHaptics == enableHaptics &&
          other.enableSounds == enableSounds &&
          other.enableSensorFeedback == enableSensorFeedback;

  @override
  int get hashCode =>
      Object.hash(enableHaptics, enableSounds, enableSensorFeedback);
}
