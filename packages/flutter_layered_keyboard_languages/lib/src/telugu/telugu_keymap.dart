import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

/// Long-press variants by key, in display order.
///
/// The base rows follow the Telugu InScript layout. The independent vowels,
/// the rest of the consonants and the aspirated letters are a long press away.
const Map<String, List<String>> teluguAlternates = {
  'ౌ': ['ఔ'],
  'ై': ['ఐ'],
  'ా': ['ఆ'],
  'ీ': ['ఈ'],
  'ూ': ['ఊ'],
  'ో': ['ఓ', 'ఒ', 'ొ'],
  'ే': ['ఏ'],
  '్': ['అ'],
  'ి': ['ఇ'],
  'ు': ['ఉ', 'ఋ', 'ృ'],
  'ె': ['ఎ'],
  'ం': ['ఁ', 'ః'],
  'బ': ['భ'],
  'హ': ['ఙ'],
  'గ': ['ఘ'],
  'ద': ['ధ'],
  'జ': ['ఝ', 'ఞ'],
  'డ': ['ఢ'],
  'ప': ['ఫ'],
  'ర': ['ఱ'],
  'క': ['ఖ'],
  'త': ['థ'],
  'చ': ['ఛ'],
  'ట': ['ఠ'],
  'మ': ['ణ'],
  'వ': ['ళ'],
  'ల': ['శ'],
  'స': ['ష'],
};

/// One row of keys with their alternates, each key spelled out so that
/// combining marks stay single keys.
List<LetterKey> _keys(List<String> keys) => [
  for (final key in keys)
    LetterKey(key, alternates: teluguAlternates[key] ?? const []),
];

/// The Telugu letters layout: the InScript rows, left to right.
///
/// Telugu is written left to right, and its vowel signs are ordinary
/// characters that follow the consonant they modify, so the layout types the
/// script directly and needs no composing stage.
final LetterKeymap teluguKeymap = LetterKeymap(
  name: 'Telugu',
  rows: [
    _keys(['ౌ', 'ై', 'ా', 'ీ', 'ూ', 'బ', 'హ', 'గ', 'ద', 'జ', 'డ']),
    _keys(['ో', 'ే', '్', 'ి', 'ు', 'ప', 'ర', 'క', 'త', 'చ', 'ట']),
    _keys(['ె', 'ం', 'మ', 'న', 'వ', 'ల', 'స', 'య']),
  ],
  comma: const KeyBinding(action: KeyboardAction.character(',')),
  period: const KeyBinding(action: KeyboardAction.character('.')),
  hasShiftKey: false,
  showDigitHints: false,
);
