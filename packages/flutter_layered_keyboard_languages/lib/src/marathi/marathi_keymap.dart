import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

/// Long-press variants by key, in display order.
///
/// The base rows follow the Devanagari InScript layout: matras on the first
/// two rows and the commonest consonants on the last. Everything else the
/// script needs is a long press away, and Marathi's own letters come first:
/// `ळ` on `ल`, `ऱ` on `र`, `ॲ` on `ॅ` and `ऑ` on `ॉ`. The standalone nukta
/// `\u093C` on the virama types the nukta letters, such as `क़` or `ज़`, that
/// have no precomposed form in NFC.
const Map<String, List<String>> marathiAlternates = {
  'ौ': ['औ'],
  'ै': ['ऐ'],
  'ा': ['आ', 'अ'],
  'ी': ['ई'],
  'ू': ['ऊ'],
  'ो': ['ओ'],
  'े': ['ए', 'ऍ', 'ॆ'],
  '्': ['ऽ', '\u093C'],
  'ि': ['इ'],
  'ु': ['उ', 'ऋ', 'ॠ', 'ृ'],
  'ॅ': ['ॲ'],
  'ॉ': ['ऑ'],
  'ं': ['ँ', 'ः', 'ॐ'],
  'ब': ['भ'],
  'ग': ['घ', 'ङ'],
  'द': ['ध'],
  'ज': ['झ', 'ञ'],
  'ड': ['ढ'],
  'प': ['फ'],
  'र': ['ऱ'],
  'क': ['ख'],
  'त': ['थ'],
  'च': ['छ'],
  'ट': ['ठ'],
  'न': ['ण'],
  'ल': ['ळ'],
  'स': ['श', 'ष'],
};

/// One row of single-character keys with their alternates.
///
/// The rows are built key by key rather than with [LetterKeymap.fromStrings]:
/// a row starting with matras would otherwise cluster the combining marks
/// together into one grapheme.
List<LetterKey> _keys(String row) => [
  for (final key in row.split(''))
    LetterKey(key, alternates: marathiAlternates[key] ?? const []),
];

/// The Marathi letters layout: the Devanagari InScript rows, left to right.
///
/// Devanagari is written left to right, and its matras are ordinary characters
/// that follow the consonant they modify, so the layout types the script
/// directly and needs no composing stage. The last row starts with Marathi's
/// `ॅ` and `ॉ` matras, each offering its independent vowel on a long press.
/// The period key types the danda `।`.
final LetterKeymap marathiKeymap = LetterKeymap(
  name: 'Marathi',
  rows: [_keys('ौैाीूबहगदजड'), _keys('ोे्िुपरकतचट'), _keys('ॅॉंमनवलसय')],
  comma: const KeyBinding(
    action: KeyboardAction.character(','),
    alternates: [
      KeyAlternate(action: KeyboardAction.character('!'), label: '!'),
      KeyAlternate(action: KeyboardAction.character('?'), label: '?'),
    ],
  ),
  period: const KeyBinding(
    action: KeyboardAction.character('।'),
    alternates: [
      KeyAlternate(action: KeyboardAction.character('.'), label: '.'),
      KeyAlternate(action: KeyboardAction.character('॥'), label: '॥'),
      KeyAlternate(action: KeyboardAction.character('?'), label: '?'),
      KeyAlternate(action: KeyboardAction.character('!'), label: '!'),
      KeyAlternate(action: KeyboardAction.character('…'), label: '…'),
    ],
  ),
  hasShiftKey: false,
  showDigitHints: false,
);
