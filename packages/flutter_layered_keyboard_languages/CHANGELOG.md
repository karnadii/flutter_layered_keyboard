## 0.2.0-dev.1

Targets `flutter_layered_keyboard` `^0.8.0-dev.1`.

## 0.1.0-dev.1

Targets `flutter_layered_keyboard` `^0.7.0-dev.1`.

- Initial release: the language catalog extracted from
  `flutter_layered_keyboard`.
- `KeyboardLanguages` with `english` (core's `KeyboardLanguage.usEnglish`),
  `indonesian`, `spanish`, `french`, `german`, `portuguese`, `arabic`,
  `korean`, `all` and `registry`.
- Letter layouts for each language, built with the core's public
  `LetterKeymap`: Indonesian, Spanish, French (AZERTY), German (QWERTZ),
  Portuguese, Arabic (right to left, no Shift) and Korean (two-set jamo).
- Email, URL and password layouts for the Latin languages, derived with
  `EmailKeymap.from`, `UrlKeymap.from` and `PasswordKeymap.from`.
- Localized `KeyboardStrings` for every language, including the language
  picker's follow-system row (`followSystem`).
- `HangulStage` moved here from core, composing Korean jamo into syllables.
- More languages: Russian, Ukrainian, Greek, Hebrew (right to left, no
  Shift), Turkish (Turkish casing), Polish, Persian and Urdu (both right to
  left, no Shift), each with its letter layout, localized strings and Latin
  field layouts where the script is Latin.
- `DeadKeyStage`, a data-driven composer for dead keys, exported for hosts
  and languages that need one.
- Vietnamese with `TelexStage`, composing Vietnamese marks and tones from
  ASCII keystrokes.
- Japanese with `RomajiStage`, composing hiragana from romaji (kanji
  conversion stays a host word stage).
- Hindi, a direct Devanagari layout on the AOSP Android rows, with the rest
  of the script's letters on long press.
- Bengali, a direct Bengali InScript layout with the remaining letters,
  nukta forms and common conjuncts on long press.
- Tamil and Telugu, direct InScript layouts, and Thai, a direct Kedmanee
  layout across four rows, each with its remaining letters on long press.
- Chinese with `PinyinStage`, composing tone-marked pinyin from digits or
  direct marks; hanzi conversion stays a host word stage.
- Malay and Filipino, Latin layouts with loanword accents (`ñ` for
  Filipino) and derived email, URL and password layouts. Filipino answers to
  both `fil` and the older `tl` tag.
- Marathi, a direct Devanagari InScript layout with Marathi's `ळ`, `ऱ`,
  `ॅ`, `ॉ`, `ॲ` and `ऑ` on the layout and a standalone nukta on the virama.
- Lao, Khmer and Burmese, direct layouts of their scripts (the Lao Kedmanee,
  Khmer NiDA and Burmese Myanmar3 rows) with the rest of each script's
  letters, vowels and marks on long press.
- Swahili and Hausa, Latin layouts with accented vowels and Hausa's hooked
  Boko letters, plus derived email, URL and password layouts.
- Punjabi, a direct Gurmukhi InScript layout with the independent vowels on
  their matras, the nukta forms, and `ੴ` on long press.
- Italian, a Latin layout with accented vowels and derived email, URL and
  password layouts.
- Sundanese (`su-Sund`), Javanese (`jv-Java`) and Balinese (`ban-Bali`),
  direct Aksara layouts in Unicode logical order (based on the Keyman layouts
  and SNI 9048:2021), with the rest of each script's letters, vowel signs and
  punctuation on long press.
