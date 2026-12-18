import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

/// Long-press variants by key, in display order.
///
/// The base rows follow the Lao Kedmanee layout, four rows because letters
/// share the number row with the digits on a Lao keyboard. The paired
/// consonants, the vowel forms and the tone marks that do not fit on the rows
/// are a long press away.
const Map<String, List<String>> laoAlternates = {
  'ຜ': ['ຝ'],
  'ິ': ['ຶ', '໌'],
  'ຣ': ['ຼ'],
  'ໂ': ['ໃ'],
  'ຫ': ['ໜ', 'ໝ'],
  '້': ['໊', '໋'],
  'ຳ': ['ໍ'],
  'ໆ': ['ຯ', '₭'],
};

/// One row of keys with their alternates, each key spelled out so that
/// combining marks stay single keys.
List<LetterKey> _keys(List<String> keys) => [
  for (final key in keys)
    LetterKey(key, alternates: laoAlternates[key] ?? const []),
];

/// The Lao letters layout: the Kedmanee rows, left to right.
///
/// Lao is written left to right and has no letter case, so there is no Shift
/// key. Its vowel signs and tone marks are ordinary characters that follow the
/// consonant they modify, so the layout types the script directly and needs no
/// composing stage. The punctuation keys are the US ones, so Lao keeps their
/// alternates.
final LetterKeymap laoKeymap = LetterKeymap(
  name: 'Lao',
  rows: [
    _keys(['ຢ', 'ຟ', 'ໂ', 'ຍ', 'ອ', 'ຮ', 'ກ', 'ຂ', 'ຄ', 'ງ', 'ເ']),
    _keys(['ສ', 'ຊ', 'ຖ', 'ຸ', 'ີ', 'ດ', 'ຕ', 'ຈ', 'ບ', 'ລ', 'ວ']),
    _keys(['ຫ', 'ປ', 'ຜ', 'ັ', 'າ', 'ິ', 'ມ', 'ື', 'ນ', 'ແ', 'ພ']),
    _keys(['ໄ', 'ົ', '້', '່', 'ຳ', 'ູ', 'ທ', 'ຣ', 'ຽ', 'ະ', 'ໆ']),
  ],
  hasShiftKey: false,
  showDigitHints: false,
);
