import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

/// Long-press variants by key, in display order.
///
/// The base rows follow the Keyman `sundanese` layout for Aksara Sunda Baku:
/// the rarangkén (vowel signs and final consonants) on the first row, then the
/// swara (independent vowels) and ngalagena (consonants). The letters that do
/// not fit on the rows are a long press away: the alternate forms of `ka`,
/// `sa` and `ba`, and the virama on the pamaéh.
const Map<String, List<String>> sundaneseAlternates = {
  'ᮊ': ['ᮮ'],
  'ᮞ': ['ᮯ'],
  'ᮘ': ['ᮽ'],
  '᮪': ['᮫'],
};

/// One row of keys with their alternates, each key spelled out so that
/// combining marks stay single keys.
List<LetterKey> _keys(List<String> keys) => [
  for (final key in keys)
    LetterKey(key, alternates: sundaneseAlternates[key] ?? const []),
];

/// The Sundanese letters layout: the Aksara Sunda Baku rows, left to right.
///
/// Sundanese is written left to right and has no letter case, so there is no
/// Shift key. Its rarangkén are ordinary characters that follow the letter
/// they modify, so the layout types the script directly and needs no composing
/// stage. The punctuation keys are the US ones, so Sundanese keeps their
/// alternates.
final LetterKeymap sundaneseKeymap = LetterKeymap(
  name: 'Sundanese',
  rows: [
    _keys(['ᮁ', 'ᮨ', 'ᮩ', 'ᮦ', 'ᮣ', 'ᮢ', 'ᮧ', 'ᮥ', 'ᮤ', 'ᮂ', 'ᮀ', 'ᮡ']),
    _keys(['ᮉ', 'ᮈ', 'ᮋ', 'ᮝ', 'ᮛ', 'ᮒ', 'ᮚ', 'ᮕ', 'ᮍ', 'ᮑ', 'ᮄ', 'ᮅ']),
    _keys(['ᮃ', 'ᮞ', 'ᮓ', 'ᮖ', 'ᮌ', 'ᮠ', 'ᮏ', 'ᮊ', 'ᮜ', '᮪', 'ᮆ', 'ᮇ']),
    _keys(['ᮐ', 'ᮟ', 'ᮎ', 'ᮗ', 'ᮘ', 'ᮔ', 'ᮙ']),
  ],
  hasShiftKey: false,
  showDigitHints: false,
);
