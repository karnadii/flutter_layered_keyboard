import 'package:flutter/foundation.dart' show immutable;

import '../models/key_binding.dart';
import '../models/keyboard_action.dart';
import 'key_behavior.dart';

/// A tap-dance behaviour (ZMK `&td`): repeated taps in quick succession
/// count, and the count decides the action.
///
/// Each tap within the tapping term of the last advances the count. When the
/// term runs out with no further tap, the behaviour taps
/// `taps[count - 1]`; a tap past the end taps the last action again. Holding
/// a tap past the term presses [hold] until the key is released — on any tap
/// of the dance. With no [hold], a held tap counts as a tap and resolves at
/// once. Another key pressed during a dance resolves the dance first, then
/// goes through.
///
/// While a dance is pending the key shows the next tap's character as its
/// corner hint when the taps are characters.
///
/// Built only on the main library's public types, like a host's own
/// behaviour.
@immutable
final class TapDanceBehavior extends KeyBehavior {
  /// Creates a tap-dance over [taps], optionally with a [hold] action.
  ///
  /// [tappingTerm] overrides the controller's for the dance; without it the
  /// context's term applies. [taps] must not be empty.
  const TapDanceBehavior({required this.taps, this.hold, this.tappingTerm});

  /// The actions tapped for the first, second and later taps.
  final List<KeyboardAction> taps;

  /// The action held while any tap is held past the term, or null when a
  /// held tap simply counts as a tap.
  final KeyboardAction? hold;

  /// How long taps may be apart, and how long a tap must be held to hold.
  final Duration? tappingTerm;

  /// The shared-state key holding the pending tap count.
  static const String countKey = 'count';

  /// The next tap's label after [pendingCount] taps, or null when the next
  /// tap has no character label to hint.
  ///
  /// The key widget reads the pending count from the shared state and shows
  /// this as its corner hint.
  String? hintLabelForCount(int pendingCount) {
    if (taps.isEmpty) return null;
    final index = pendingCount.clamp(0, taps.length - 1);
    final next = taps[index];
    return next is CharacterAction ? next.character : null;
  }

  @override
  KeyBehaviorState createState() {
    assert(taps.isNotEmpty, 'TapDanceBehavior needs at least one tap.');
    return _TapDanceState(this);
  }

  @override
  Iterable<KeyboardAction> get emittedActions => [...taps, ?hold];

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TapDanceBehavior &&
          _actionsEqual(other.taps, taps) &&
          other.hold == hold &&
          other.tappingTerm == tappingTerm;

  @override
  int get hashCode => Object.hash(_actionsHash(taps), hold, tappingTerm);
}

bool _actionsEqual(List<KeyboardAction> first, List<KeyboardAction> second) {
  if (first.length != second.length) return false;
  for (var i = 0; i < first.length; i++) {
    if (first[i] != second[i]) return false;
  }
  return true;
}

int _actionsHash(List<KeyboardAction> actions) {
  var hash = 0;
  for (final action in actions) {
    hash = Object.hash(hash, action);
  }
  return hash;
}

final class _TapDanceState extends KeyBehaviorState {
  _TapDanceState(this._behavior);

  final TapDanceBehavior _behavior;
  bool _isDown = false;
  bool _holdFired = false;

  Duration _term(KeyBehaviorContext context) =>
      _behavior.tappingTerm ?? context.tappingTerm;

  int _count(KeyBehaviorContext context) =>
      (context.sharedState[TapDanceBehavior.countKey] as int?) ?? 0;

  @override
  void onPress(KeyBehaviorContext context) {
    _isDown = true;
    _holdFired = false;
    context.cancelTimer('dance');
    context.startTimer('hold', _term(context));
  }

  @override
  void onRelease(KeyBehaviorContext context) {
    _isDown = false;
    context.cancelTimer('hold');
    if (_holdFired) {
      final hold = _behavior.hold;
      if (hold != null) context.release(hold);
      context.resetShared();
      context.finish();
      return;
    }
    context.sharedState[TapDanceBehavior.countKey] = _count(context) + 1;
    context.startTimer('dance', _term(context));
  }

  @override
  void onTimer(KeyBehaviorContext context, Object timerId) {
    if (timerId == 'hold' && _isDown) {
      _holdFired = true;
      final hold = _behavior.hold;
      if (hold != null) {
        context.press(hold);
      } else {
        _resolve(context, _count(context));
      }
      return;
    }
    if (timerId == 'dance' && !_isDown) {
      _resolve(context, _count(context) - 1);
    }
  }

  @override
  void onOtherKeyPress(KeyBehaviorContext context, KeyBinding other) {
    if (_isDown || _count(context) == 0) return;
    context.cancelTimer('dance');
    _resolve(context, _count(context) - 1);
  }

  @override
  void onCancel(KeyBehaviorContext context) {
    context.resetShared();
  }

  /// Taps the action for the tap numbered [index] (zero-based) and ends the
  /// dance, past the end repeating the last action.
  void _resolve(KeyBehaviorContext context, int index) {
    final taps = _behavior.taps;
    if (taps.isEmpty) {
      context.finish();
      return;
    }
    final action = taps[index.clamp(0, taps.length - 1)];
    context.resetShared();
    context.tap(action);
    context.finish();
  }
}
