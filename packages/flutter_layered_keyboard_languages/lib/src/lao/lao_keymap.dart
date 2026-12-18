import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

/// Long-press variants by key, in display order.
///
/// The base rows follow the Lao Kedmanee layout, four rows because letters
/// share the number row with the digits on a Lao keyboard. The paired
/// consonants, the vowel forms and the tone marks that do not fit on the rows
/// are a long press away.
const Map<String, List<String>> laoAlternates = {
  'ຸ': ['໌'],
  'ູ': ['ຼ'],
  'ຮ': ['ຣ'],
  'ນ': ['ໜ'],
  'ຍ': ['ຽ'],
  'ບ': ['ຫຼ'],
  '້': ['໊'],
  '່': ['໋'],
  'ຜ': ['₭'],
  'ແ': ['ຯ'],
  'ທ': ['ໆ'],
  'ມ': ['ໝ'],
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
    _keys(['ຢ', 'ຟ', 'ໂ', 'ຖ', 'ຸ', 'ູ', 'ຄ', 'ຕ', 'ຈ', 'ຂ', 'ຊ', 'ໍ']),
    _keys(['ົ', 'ໄ', 'ຳ', 'ພ', 'ະ', 'ິ', 'ີ', 'ຮ', 'ນ', 'ຍ', 'ບ', 'ລ']),
    _keys(['ັ', 'ຫ', 'ກ', 'ດ', 'ເ', '້', '່', 'າ', 'ສ', 'ວ', 'ງ']),
    _keys(['ຜ', 'ປ', 'ແ', 'ອ', 'ຶ', 'ື', 'ທ', 'ມ', 'ໃ', 'ຝ']),
  ],
  hasShiftKey: false,
  showDigitHints: false,
);
