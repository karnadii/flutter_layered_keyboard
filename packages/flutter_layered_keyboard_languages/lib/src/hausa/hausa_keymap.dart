import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

import '../letters.dart';

/// Accented variants by letter, in long-press order.
///
/// Hausa types on the US layout; these are the hooked Boko letters it
/// writes with, which Shift uppercases to `Ɓ`, `Ɗ`, `Ƙ` and `Ƴ`.
const Map<String, String> hausaAccents = {
  'b': 'ɓ',
  'd': 'ɗ',
  'k': 'ƙ',
  'y': 'ƴ',
};

/// The Hausa letters layout: US QWERTY with the hooked Boko letters on a
/// long press.
final LetterKeymap hausaKeymap = LetterKeymap.fromStrings(
  name: 'Hausa',
  rows: const ['qwertyuiop', 'asdfghjkl', 'zxcvbnm'],
  alternates: letterAlternates(hausaAccents),
);
