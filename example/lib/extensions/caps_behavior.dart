import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

/// A behaviour for a letter key, written against the public API only:
///
/// - tap types the [letter],
/// - holding past the tapping term types [alternate] (or the letter when no
///   alternate is given), and
/// - double tapping turns Caps Lock on.
final class CapsLetterBehavior extends KeyBehavior {
  /// Creates the behaviour for [letter] with its held [alternate].
  const CapsLetterBehavior({
    required this.letter,
    this.alternate,
    this.tappingTerm,
  });

  /// The letter a tap types.
  final String letter;

  /// The character a hold types, or null for [letter] itself.
  final String? alternate;

  /// How long a hold and a double tap may take, or null for the
  /// controller's tapping term.
  final Duration? tappingTerm;

  @override
  String get semanticLabel =>
      '$letter key: tap for $letter, hold for ${alternate ?? letter}, '
      'double tap for Caps Lock';

  @override
  KeyBehaviorState createState() => _CapsLetterState(this);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CapsLetterBehavior &&
          other.letter == letter &&
          other.alternate == alternate &&
          other.tappingTerm == tappingTerm;

  @override
  int get hashCode => Object.hash(letter, alternate, tappingTerm);
}

final class _CapsLetterState extends KeyBehaviorState {
  _CapsLetterState(this._behavior);

  final CapsLetterBehavior _behavior;
  bool _isDown = false;
  bool _holdFired = false;

  Duration _term(KeyBehaviorContext context) =>
      _behavior.tappingTerm ?? context.tappingTerm;

  int _count(KeyBehaviorContext context) =>
      (context.sharedState['count'] as int?) ?? 0;

  void _typeLetter(KeyBehaviorContext context) {
    context.resetShared();
    context.tap(KeyboardAction.character(_behavior.letter));
    context.finish();
  }

  @override
  void onPress(KeyBehaviorContext context) {
    _isDown = true;
    _holdFired = false;
    context.cancelTimer('second');
    context.startTimer('hold', _term(context));
  }

  @override
  void onRelease(KeyBehaviorContext context) {
    _isDown = false;
    context.cancelTimer('hold');
    if (_holdFired) {
      context.resetShared();
      context.finish();
      return;
    }
    final count = _count(context) + 1;
    context.sharedState['count'] = count;
    if (count >= 2) {
      context.resetShared();
      context.tap(const KeyboardAction.capsLock());
      context.finish();
      return;
    }
    context.startTimer('second', _term(context));
  }

  @override
  void onTimer(KeyBehaviorContext context, Object timerId) {
    if (timerId == 'hold' && _isDown) {
      _holdFired = true;
      context.tap(
        KeyboardAction.character(_behavior.alternate ?? _behavior.letter),
      );
      return;
    }
    if (timerId == 'second' && !_isDown) _typeLetter(context);
  }

  @override
  void onOtherKeyPress(KeyBehaviorContext context, KeyBinding other) {
    if (_isDown || _count(context) == 0) return;
    context.cancelTimer('second');
    _typeLetter(context);
  }

  @override
  void onCancel(KeyBehaviorContext context) {
    context.resetShared();
  }
}
