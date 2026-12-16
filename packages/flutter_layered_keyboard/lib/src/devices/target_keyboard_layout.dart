import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// The physical key, and whether Shift is down with it, that types one
/// character on a host.
@immutable
final class TargetKeyStroke {
  /// Creates a stroke of [key], with Shift down when [isShifted].
  const TargetKeyStroke(this.key, {this.isShifted = false});

  /// The key to press.
  final PhysicalKeyboardKey key;

  /// Whether Shift is held while [key] is pressed.
  final bool isShifted;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TargetKeyStroke &&
          other.key == key &&
          other.isShifted == isShifted;

  @override
  int get hashCode => Object.hash(key, isShifted);

  @override
  String toString() =>
      'TargetKeyStroke(${key.usbHidUsage.toRadixString(16)}'
      '${isShifted ? ', shifted' : ''})';
}

/// The keyboard layout a target is set to.
///
/// A keyboard reports key positions, not characters, so typing text through
/// the emulated devices needs to know which key the target turns into which
/// character. Set one as the `targetLayout` of a device output to let character
/// keys and text macros reach it as key presses. Without it they stay
/// on the text output, since a guess would type the wrong text on any other
/// layout.
///
/// Implement it for another layout. A character that needs more than Shift,
/// such as one behind AltGr, is one the layout cannot type yet.
abstract interface class TargetKeyboardLayout {
  /// A target set to the US QWERTY layout.
  ///
  /// It types the printable ASCII characters, space, Enter for a line break and
  /// Tab. Anything else, such as accented letters, `€` or emoji, has no key on
  /// it.
  static const TargetKeyboardLayout us = _UsTargetKeyboardLayout();

  /// The stroke that types [character], one character, or null when no key of
  /// this layout does.
  TargetKeyStroke? strokeFor(String character);
}

final class _UsTargetKeyboardLayout implements TargetKeyboardLayout {
  const _UsTargetKeyboardLayout();

  static const _letters = [
    PhysicalKeyboardKey.keyA,
    PhysicalKeyboardKey.keyB,
    PhysicalKeyboardKey.keyC,
    PhysicalKeyboardKey.keyD,
    PhysicalKeyboardKey.keyE,
    PhysicalKeyboardKey.keyF,
    PhysicalKeyboardKey.keyG,
    PhysicalKeyboardKey.keyH,
    PhysicalKeyboardKey.keyI,
    PhysicalKeyboardKey.keyJ,
    PhysicalKeyboardKey.keyK,
    PhysicalKeyboardKey.keyL,
    PhysicalKeyboardKey.keyM,
    PhysicalKeyboardKey.keyN,
    PhysicalKeyboardKey.keyO,
    PhysicalKeyboardKey.keyP,
    PhysicalKeyboardKey.keyQ,
    PhysicalKeyboardKey.keyR,
    PhysicalKeyboardKey.keyS,
    PhysicalKeyboardKey.keyT,
    PhysicalKeyboardKey.keyU,
    PhysicalKeyboardKey.keyV,
    PhysicalKeyboardKey.keyW,
    PhysicalKeyboardKey.keyX,
    PhysicalKeyboardKey.keyY,
    PhysicalKeyboardKey.keyZ,
  ];

  // In the order of the number row, so `!` to `)` line up with `1` to `0`.
  static const _digits = [
    PhysicalKeyboardKey.digit1,
    PhysicalKeyboardKey.digit2,
    PhysicalKeyboardKey.digit3,
    PhysicalKeyboardKey.digit4,
    PhysicalKeyboardKey.digit5,
    PhysicalKeyboardKey.digit6,
    PhysicalKeyboardKey.digit7,
    PhysicalKeyboardKey.digit8,
    PhysicalKeyboardKey.digit9,
    PhysicalKeyboardKey.digit0,
  ];

  static const _digitCharacters = '1234567890';
  static const _shiftedDigitCharacters = '!@#\$%^&*()';

  /// Each punctuation key with its unshifted and shifted character.
  static const _punctuation = [
    (PhysicalKeyboardKey.minus, '-', '_'),
    (PhysicalKeyboardKey.equal, '=', '+'),
    (PhysicalKeyboardKey.bracketLeft, '[', '{'),
    (PhysicalKeyboardKey.bracketRight, ']', '}'),
    (PhysicalKeyboardKey.backslash, '\\', '|'),
    (PhysicalKeyboardKey.semicolon, ';', ':'),
    (PhysicalKeyboardKey.quote, "'", '"'),
    (PhysicalKeyboardKey.backquote, '`', '~'),
    (PhysicalKeyboardKey.comma, ',', '<'),
    (PhysicalKeyboardKey.period, '.', '>'),
    (PhysicalKeyboardKey.slash, '/', '?'),
  ];

  static final Map<String, TargetKeyStroke> _strokes = _build();

  static Map<String, TargetKeyStroke> _build() {
    final strokes = <String, TargetKeyStroke>{
      ' ': const TargetKeyStroke(PhysicalKeyboardKey.space),
      '\n': const TargetKeyStroke(PhysicalKeyboardKey.enter),
      '\t': const TargetKeyStroke(PhysicalKeyboardKey.tab),
    };
    for (var i = 0; i < _letters.length; i++) {
      final lower = String.fromCharCode(0x61 + i);
      strokes[lower] = TargetKeyStroke(_letters[i]);
      strokes[lower.toUpperCase()] = TargetKeyStroke(
        _letters[i],
        isShifted: true,
      );
    }
    for (var i = 0; i < _digits.length; i++) {
      strokes[_digitCharacters[i]] = TargetKeyStroke(_digits[i]);
      strokes[_shiftedDigitCharacters[i]] = TargetKeyStroke(
        _digits[i],
        isShifted: true,
      );
    }
    for (final (key, plain, shifted) in _punctuation) {
      strokes[plain] = TargetKeyStroke(key);
      strokes[shifted] = TargetKeyStroke(key, isShifted: true);
    }
    return strokes;
  }

  @override
  TargetKeyStroke? strokeFor(String character) => _strokes[character];
}
