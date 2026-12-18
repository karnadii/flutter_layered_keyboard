import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

/// Long-press variants by key, in display order.
///
/// The base rows are the AOSP Android Hindi layout: matras on the first two
/// rows and the commonest consonants on the last. Everything else the script
/// needs (the rest of the consonants, the independent vowels, the nukta
/// forms) is a long press away.
const Map<String, List<String>> hindiAlternates = {
  'ौ': ['औ'],
  'ै': ['ऐ'],
  'ा': ['आ', 'अ'],
  'ी': ['ई'],
  'ू': ['ऊ'],
  'ो': ['ओ'],
  'े': ['ए', 'ऍ', 'ॆ', 'ॅ'],
  '्': ['ऽ', '\u093C'],
  'ि': ['इ'],
  'ु': ['उ', 'ऋ', 'ॠ', 'ृ'],
  'ॉ': ['ऑ'],
  'ं': ['ँ', 'ः', 'ॐ'],
  'ब': ['भ'],
  'ग': ['घ', 'ङ', 'ग़'],
  'द': ['ध'],
  'ज': ['झ', 'ञ', 'ज़'],
  'ड': ['ढ', 'ड़', 'ढ़'],
  'प': ['फ', 'फ़'],
  'र': ['ऱ'],
  'क': ['ख', 'क़', 'ख़'],
  'त': ['थ'],
  'च': ['छ'],
  'ट': ['ठ'],
  'न': ['ण', 'ऩ'],
  'ल': ['ळ', 'ऴ'],
  'स': ['श', 'ष'],
  'य': ['य\u093C'],
};

/// One row of single-character keys with their alternates.
///
/// The rows are built key by key rather than with [LetterKeymap.fromStrings]:
/// a row starting with matras would otherwise cluster the combining marks
/// together into one grapheme.
List<LetterKey> _keys(String row) => [
  for (final key in row.split(''))
    LetterKey(key, alternates: hindiAlternates[key] ?? const []),
];

/// The Hindi letters layout: the Devanagari rows, left to right.
///
/// Devanagari is written left to right, and its matras are ordinary characters
/// that follow the consonant they modify, so the layout types the script
/// directly and needs no composing stage. The period key types the danda `।`.
final LetterKeymap hindiKeymap = LetterKeymap(
  name: 'Hindi',
  rows: [_keys('ौैाीूबहगदजड'), _keys('ोे्िुपरकतचट'), _keys('ॉंमनवलसय')],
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
