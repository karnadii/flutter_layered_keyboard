import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

import '../letters.dart';

/// Accented variants by letter, in long-press order.
const Map<String, String> frenchAccents = {
  'a': 'àâæä',
  'c': 'ç',
  'e': 'éèêë',
  'i': 'îï',
  'o': 'ôœöòó',
  'u': 'ùûü',
  'y': 'ÿ',
};

/// The French letters layout: AZERTY letter order with accented vowels and
/// `ç` on a long press.
///
/// Punctuation keys keep their US positions in this first version; French
/// hardware moves several of them (the comma key above all), which a native
/// review should settle.
final LetterKeymap frenchKeymap = LetterKeymap.fromStrings(
  name: 'French (AZERTY)',
  rows: const ['azertyuiop', 'qsdfghjklm', "wxcvbn'"],
  alternates: {
    ...letterAlternates(frenchAccents),
    // Punctuation stays on the key's alternates; the language's accents hold
    // only letter variants.
    "'": const ['‚', '‘', '’', '‹', '›'],
  },
);
