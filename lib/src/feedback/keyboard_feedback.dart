import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../models/key_binding.dart';
import '../models/keyboard_action.dart';

/// A moment in a key interaction that can be felt or heard.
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

  /// A wheel turned by one whole detent.
  wheelDetent,

  /// A joystick or an analog trigger reached the end of its travel.
  limit,
}

/// Haptics, sounds or other responses to touching the keyboard.
///
/// Pass an implementation to `LayeredKeyboard.feedback`. To add sound while
/// keeping the default haptics, delegate to [KeyboardHapticFeedback]:
///
/// ```dart
/// class ClickFeedback implements KeyboardFeedback {
///   const ClickFeedback();
///
///   @override
///   void perform(KeyboardFeedbackType type, {KeyBinding? key}) {
///     const KeyboardHapticFeedback().perform(type, key: key);
///     if (type == KeyboardFeedbackType.press) {
///       SystemSound.play(SystemSoundType.click);
///     }
///   }
/// }
/// ```
abstract interface class KeyboardFeedback {
  /// Feedback that does nothing.
  static const KeyboardFeedback none = _NoFeedback();

  /// Responds to [type] happening on [key].
  ///
  /// [key] is the key involved, when the interaction comes from one. Some
  /// types have none, such as a wheel detent.
  void perform(KeyboardFeedbackType type, {KeyBinding? key});
}

class _NoFeedback implements KeyboardFeedback {
  const _NoFeedback();

  @override
  void perform(KeyboardFeedbackType type, {KeyBinding? key}) {}
}

/// The strength of a haptic pulse, matching [HapticFeedback].
enum KeyboardHapticType {
  /// No pulse.
  none,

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
/// Platforms without haptics ignore the pulses. A motor cannot play the detents
/// of a fast turn one by one, so those that follow within [detentInterval] are
/// left out.
@immutable
class KeyboardHapticFeedback implements KeyboardFeedback {
  /// Creates haptic feedback with a strength for each interaction.
  const KeyboardHapticFeedback({
    this.press = KeyboardHapticType.light,
    this.modifierPress = KeyboardHapticType.heavy,
    this.longPress = KeyboardHapticType.medium,
    this.alternateHover = KeyboardHapticType.selection,
    this.cursorMove = KeyboardHapticType.selection,
    this.deleteWord = KeyboardHapticType.medium,
    this.backspaceRepeat = KeyboardHapticType.selection,
    this.wheelDetent = KeyboardHapticType.selection,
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

  /// Pulse for [KeyboardFeedbackType.wheelDetent].
  final KeyboardHapticType wheelDetent;

  /// Pulse for [KeyboardFeedbackType.limit].
  final KeyboardHapticType limit;

  /// The pulse used for [type] on [key].
  KeyboardHapticType hapticFor(KeyboardFeedbackType type, {KeyBinding? key}) {
    return switch (type) {
      KeyboardFeedbackType.press =>
        key != null && _isModifier(key) ? modifierPress : press,
      KeyboardFeedbackType.release => KeyboardHapticType.none,
      KeyboardFeedbackType.longPress => longPress,
      KeyboardFeedbackType.alternateHover => alternateHover,
      KeyboardFeedbackType.cursorMove => cursorMove,
      KeyboardFeedbackType.deleteWord => deleteWord,
      KeyboardFeedbackType.repeat =>
        key?.action is BackspaceAction ? backspaceRepeat : press,
      KeyboardFeedbackType.wheelDetent => wheelDetent,
      KeyboardFeedbackType.limit => limit,
    };
  }

  static bool _isModifier(KeyBinding key) => switch (key.action) {
    ShiftAction() ||
    CapsLockAction() ||
    ModifierAction() ||
    LayerToAction() ||
    LayerMomentaryAction() ||
    LayerToggleAction() ||
    LayerStickyAction() => true,
    _ => false,
  };

  @override
  void perform(KeyboardFeedbackType type, {KeyBinding? key}) {
    final pulse = switch (hapticFor(type, key: key)) {
      KeyboardHapticType.none => null,
      KeyboardHapticType.light => HapticFeedback.lightImpact,
      KeyboardHapticType.medium => HapticFeedback.mediumImpact,
      KeyboardHapticType.heavy => HapticFeedback.heavyImpact,
      KeyboardHapticType.selection => HapticFeedback.selectionClick,
      KeyboardHapticType.vibrate => HapticFeedback.vibrate,
    };
    if (pulse == null) return;
    if (type == KeyboardFeedbackType.wheelDetent && _isTooSoon()) return;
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
          other.wheelDetent == wheelDetent &&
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
    wheelDetent,
    limit,
  );
}
