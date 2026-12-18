import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

import '../letters.dart';

/// Accented variants by letter, in long-press order.
const Map<String, String> spanishAccents = {
  'a': 'áàäâ',
  'c': 'ç',
  'e': 'éèëê',
  'i': 'íìïî',
  'n': 'ñ',
  'o': 'óòöô',
  'u': 'úüùû',
  'y': 'ýÿ',
};

/// The Spanish letters layout: QWERTY with `ñ` at the end of the home row
/// and accented vowels on a long press.
final LetterKeymap spanishKeymap = LetterKeymap.fromStrings(
  name: 'Spanish',
  rows: const ['qwertyuiop', 'asdfghjklñ', 'zxcvbnm'],
  alternates: letterAlternates(spanishAccents),
  period: const KeyBinding(
    action: KeyboardAction.character('.'),
    alternates: [
      KeyAlternate(action: KeyboardAction.character('¿'), label: '¿'),
      KeyAlternate(action: KeyboardAction.character('¡'), label: '¡'),
      KeyAlternate(action: KeyboardAction.character('?'), label: '?'),
      KeyAlternate(action: KeyboardAction.character('!'), label: '!'),
      KeyAlternate(action: KeyboardAction.character('…'), label: '…'),
      KeyAlternate(action: KeyboardAction.character(','), label: ','),
    ],
  ),
);
