import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

import '../letters.dart';

/// Accented variants by letter, in long-press order.
const Map<String, String> greekAccents = {
  'α': 'ά',
  'ε': 'έ',
  'η': 'ή',
  'ι': 'ίϊΐ',
  'ο': 'ό',
  'υ': 'ύϋΰ',
  'ω': 'ώ',
};

/// The Greek letters layout: the standard Greek rows with tonos and
/// diaeresis on a long press.
final LetterKeymap greekKeymap = LetterKeymap.fromStrings(
  name: 'Greek',
  rows: const ['ςερτυθιοπ', 'ασδφγηξκλ', 'ζχψωβνμ'],
  alternates: letterAlternates(greekAccents),
  period: const KeyBinding(
    action: KeyboardAction.character('.'),
    alternates: [
      KeyAlternate(action: KeyboardAction.character(';'), label: ';'),
      KeyAlternate(action: KeyboardAction.character('·'), label: '·'),
      KeyAlternate(action: KeyboardAction.character('?'), label: '?'),
      KeyAlternate(action: KeyboardAction.character('!'), label: '!'),
      KeyAlternate(action: KeyboardAction.character('…'), label: '…'),
      KeyAlternate(action: KeyboardAction.character(','), label: ','),
    ],
  ),
);
