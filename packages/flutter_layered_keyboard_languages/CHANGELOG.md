## 0.1.0-dev.1

In development and not yet published. Follows the core package to
0.7.0-dev.1.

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
