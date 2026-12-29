import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show TextEditingValue, TextRange;

import '../input/text_target.dart';
import '../input/text_target_edits.dart';
import '../models/key_binding.dart';
import '../models/keyboard_action.dart';
import '../models/layered_keyboard_event.dart';
import '../models/text_case.dart';

/// The letter a [MultiTapStage] is holding for a running cycle.
///
/// The stage updates it on each press of the same key; the composer reads it
/// once, when the letter settles.
final class MultiTapPending {
  /// Creates the pending letter the stage is holding.
  MultiTapPending({
    required this.key,
    required this.characters,
    required this.index,
    required this.letter,
    required this.range,
    required this.isUpperCase,
    required this.isShifted,
    required this.isCapsLocked,
    required this.isObscured,
    required this.target,
    required this.expectedValue,
    required this.layerName,
    required this.stateKey,
    required this.allowPeriod,
  });

  /// The key that was pressed.
  final KeyBinding key;

  /// The characters of the key's action, in cycle order.
  final List<String> characters;

  /// Which of [characters] the pending letter came from.
  int index;

  /// The pending letter as it stands in [target], with its case applied.
  String letter;

  /// Where the pending letter sits in the target's text.
  TextRange range;

  /// Whether the first press decided on capitals.
  ///
  /// Kept for the whole cycle, so neither a used-up one-shot Shift nor an
  /// automatic capital synced after an earlier press can change it.
  final bool isUpperCase;

  /// Whether Shift was on for the first press.
  final bool isShifted;

  /// Whether Caps Lock was on for the first press.
  final bool isCapsLocked;

  /// Whether the target hides its text.
  ///
  /// A pending letter there is ordinary text, replaced in place, and never
  /// marked as composing.
  final bool isObscured;

  /// The target the letter was typed into.
  final TextTarget target;

  /// The value the stage left in [target] after the last press.
  ///
  /// The letter may only be replaced while the target still holds exactly
  /// this value; anything else means the text or the cursor changed from
  /// outside, and the press starts a new letter instead.
  TextEditingValue expectedValue;

  /// The layer the first press happened on.
  final String layerName;

  /// The composer's state key for the field, kept for the settled letter.
  Object? stateKey;

  /// Whether the double-space period applies in the field.
  bool allowPeriod;
}

/// Holds the pending letter of a [MultiTapAction] key between its presses.
///
/// The stage belongs to the input composer and runs before its stages,
/// also in obscured and non-prose fields. It owns the key, the position in
/// its characters, the case of the first press, the range of the pending
/// letter and the timer that settles it. Settling itself, which hands the
/// letter to the stages, stays with the composer.
final class MultiTapStage {
  /// Creates a stage that settles a letter after [timeout] of no press.
  ///
  /// [onTimeout] runs when the timer fires; the composer decides there
  /// whether its target is still the one the letter belongs to.
  MultiTapStage({required this.timeout, required this.onTimeout});

  /// How long a press of the same key may follow the previous one.
  final Duration timeout;

  /// Runs when the settle timer fires.
  final void Function() onTimeout;

  MultiTapPending? _pending;
  Timer? _timer;

  /// Whether a letter is waiting to settle.
  bool get hasPending => _pending != null;

  /// The pending letter, or null.
  MultiTapPending? get pending => _pending;

  /// Whether [event] presses the key the pending letter came from.
  bool isSameKey(LayeredKeyboardEvent event) {
    final pending = _pending;
    if (pending == null) return false;
    if (!identical(event.binding, pending.key) &&
        event.binding != pending.key) {
      return false;
    }
    final action = event.effectiveAction;
    return action is MultiTapAction &&
        listEquals(action.characters, pending.characters);
  }

  /// Whether [target] still holds exactly what the stage left in it.
  bool matches(TextTarget target) {
    final pending = _pending;
    return pending != null &&
        identical(pending.target, target) &&
        target.value == pending.expectedValue;
  }

  /// Takes over what a formatter of the field made of the pending letter, such
  /// as a capital in a field for codes, so the next press still replaces it.
  void followFormatter(TextTarget target) {
    final pending = _pending;
    if (pending == null || !identical(pending.target, target)) return;
    final value = target.value;
    if (isReformatted(pending.expectedValue, value)) {
      pending.expectedValue = value;
    }
  }

  /// Whether [value] is [written] with other characters in the same places.
  static bool isReformatted(TextEditingValue written, TextEditingValue value) =>
      value != written &&
      value.text.length == written.text.length &&
      value.selection == written.selection;

  /// Types the first character of [event]'s action into [target].
  ///
  /// The letter is composing text, at the end of the composing word when
  /// there is one, and plain replaced text in an obscured field.
  void insert(
    LayeredKeyboardEvent event,
    TextTarget target, {
    required Object? stateKey,
    required bool allowPeriod,
  }) {
    final action = event.effectiveAction as MultiTapAction;
    final isUpperCase = event.isShifted || event.isCapsLocked;
    final letter = _casedText(action.characters.first, isUpperCase);
    final value = target.value;
    final isObscured = target.hints.isObscured;
    final TextRange range;
    if (isObscured) {
      final span = editingSpan(value);
      target.replaceRange(span, letter);
      range = TextRange(start: span.start, end: span.start + letter.length);
    } else if (_isAtComposingEnd(value)) {
      final composing = value.composing;
      final word = value.text.substring(composing.start, composing.end);
      target.setComposing('$word$letter');
      range = TextRange(
        start: composing.end,
        end: composing.end + letter.length,
      );
    } else {
      if (hasComposing(value)) target.finishComposing();
      final span = editingSpan(target.value);
      target.setComposing(letter);
      range = TextRange(start: span.start, end: span.start + letter.length);
    }
    _pending = MultiTapPending(
      key: event.binding,
      characters: action.characters,
      index: 0,
      letter: letter,
      range: range,
      isUpperCase: isUpperCase,
      isShifted: event.isShifted,
      isCapsLocked: event.isCapsLocked,
      isObscured: isObscured,
      target: target,
      expectedValue: target.value,
      layerName: event.layerName,
      stateKey: stateKey,
      allowPeriod: allowPeriod,
    );
    _restartTimer();
  }

  /// Replaces the pending letter with the next character of its key.
  ///
  /// The caller has checked that the key is the same and that [target] still
  /// holds what the stage left.
  void cycle(
    LayeredKeyboardEvent event,
    TextTarget target, {
    required Object? stateKey,
    required bool allowPeriod,
  }) {
    final pending = _pending!;
    final index = (pending.index + 1) % pending.characters.length;
    final letter = _casedText(pending.characters[index], pending.isUpperCase);
    final value = target.value;
    final composing = value.composing;
    // A formatter may have dropped the composing range.
    final isComposing =
        composing.isValid &&
        composing.end == pending.range.end &&
        composing.start <= pending.range.start;
    if (pending.isObscured || !isComposing) {
      target.replaceRange(pending.range, letter);
    } else {
      final prefix = value.text.substring(composing.start, pending.range.start);
      target.setComposing('$prefix$letter');
    }
    final range = TextRange(
      start: pending.range.start,
      end: pending.range.start + letter.length,
    );
    pending
      ..index = index
      ..letter = letter
      ..range = range
      ..expectedValue = target.value
      ..stateKey = stateKey
      ..allowPeriod = allowPeriod;
    _restartTimer();
  }

  /// Deletes the pending letter from [target] and forgets it.
  ///
  /// The caller has checked that [target] still holds what the stage left.
  void deletePending(TextTarget target) {
    final pending = _pending!;
    _clear();
    if (pending.isObscured) {
      target.replaceRange(pending.range, '');
      return;
    }
    final value = target.value;
    final composing = value.composing;
    if (composing.isValid &&
        composing.end == pending.range.end &&
        composing.start <= pending.range.start) {
      final prefix = value.text.substring(composing.start, pending.range.start);
      target.setComposing(prefix);
    } else {
      target.replaceRange(pending.range, '');
    }
  }

  /// Forgets the pending letter without touching any target, and returns it.
  ///
  /// The letter stays in its target's text. The composer settles it from
  /// there, or lets a later press find it changed from outside.
  MultiTapPending? takePending() {
    final pending = _pending;
    _clear();
    return pending;
  }

  /// Forgets the pending letter and stops its timer.
  void dropPending() => _clear();

  /// Forgets the pending letter and stops its timer, as on [reset].
  void reset() => _clear();

  /// Forgets the pending letter and stops its timer, for good.
  void dispose() => _clear();

  void _clear() {
    _timer?.cancel();
    _timer = null;
    _pending = null;
  }

  void _restartTimer() {
    _timer?.cancel();
    _timer = Timer(timeout, () {
      _timer = null;
      onTimeout();
    });
  }

  static bool _isAtComposingEnd(TextEditingValue value) {
    final composing = value.composing;
    if (!composing.isValid || composing.isCollapsed) return false;
    final selection = value.selection;
    return selection.isValid &&
        selection.isCollapsed &&
        selection.extentOffset == composing.end;
  }

  static String _casedText(String value, bool isUpperCase) =>
      isUpperCase ? upperCaseSingleGrapheme(value) : value;
}
