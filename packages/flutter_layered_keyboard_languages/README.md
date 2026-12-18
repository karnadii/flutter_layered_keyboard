# flutter_layered_keyboard_languages

[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

Language definitions for
[`flutter_layered_keyboard`](https://github.com/karnadii/flutter_layered_keyboard):
letter layouts, localized keyboard strings and input stages for a growing
catalog of languages. Core ships US English as its safe fallback; this package
adds the rest of the catalog.

> **Pre-1.0.** The API may still change in breaking ways. This package is
> developed beside the core and depends on a pre-release of it.

## Install

```sh
flutter pub add flutter_layered_keyboard_languages:^0.1.0-dev.1
```

## Use

```dart
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard_languages/flutter_layered_keyboard_languages.dart';

// Every language, in picker order, with US English as the fallback.
final languages = KeyboardLanguages.registry;

LayeredKeyboardInput(
  languages: languages,
  language: KeyboardLanguages.french,
  child: child,
);
```

Each language is a `KeyboardLanguage` with its own `LetterKeymap`, so a
host can ask for a variant with an emoji key or a number row:

```dart
final letters = KeyboardLanguages.german.letters!.build(hasEmojiKey: true);
```

`KeyboardLanguages.all` lists the catalog in picker order; use
`KeyboardLanguages.registry.byId(id)` to find a language by an id a host
persisted.

## Languages

> **No native-speaker review.** Layouts, long-press alternates, composers and
> localized strings in this catalog are based on open-source references and
> have not been reviewed by fluent native speakers of each language. If you
> spot a wrong key, missing character, awkward translation or composer bug,
> please
> [open an issue](https://github.com/karnadii/flutter_layered_keyboard/issues)
> or submit a pull request.

| Language | Id | Letters | Notes |
| --- | --- | --- | --- |
| English (US) | `en` | QWERTY | Core's fallback |
| Indonesian | `id` | QWERTY | Loanword accents |
| Malay | `ms` | QWERTY | Loanword accents |
| Filipino | `fil` | QWERTY | `ñ`, accented vowels; answers to `tl` too |
| Spanish | `es` | QWERTY | `ñ`, accented vowels |
| French | `fr` | AZERTY | Accented vowels, `ç` |
| German | `de` | QWERTZ | `ü`, `ö`, `ä`, `ß` |
| Portuguese | `pt` | QWERTY | `ç`, `ã`, `õ` |
| Italian | `it` | QWERTY | Accented vowels |
| Swahili | `sw` | QWERTY | Accented vowels |
| Hausa | `ha` | QWERTY | Hooked Boko letters `ɓ`, `ɗ`, `ƙ`, `ƴ` |
| Arabic | `ar` | Arabic | Right to left, no Shift |
| Korean | `ko` | 두벌식 | Hangul stage composes syllables |
| Russian | `ru` | ЙЦУКЕН | `ё`, `ъ` on long press |
| Ukrainian | `uk` | ЙЦУКЕН | `ї`, `є` in place, `ґ`, `'` on long press |
| Greek | `el` | Greek | Tonos and diaeresis on long press |
| Hebrew | `he` | Hebrew | Right to left, no Shift |
| Turkish | `tr` | Turkish Q | Turkish casing (`i` → `İ`, `ı` → `I`) |
| Polish | `pl` | QWERTY | Polish diacritics on long press |
| Persian | `fa` | ISIRI 9147 | Right to left, no Shift, half-space on long press |
| Urdu | `ur` | Urdu | Right to left, no Shift, extra letters on long press |
| Vietnamese | `vi` | QWERTY | Telex stage composes marks and tones |
| Japanese | `ja` | Romaji QWERTY | RomajiStage composes hiragana; kanji is a host stage |
| Hindi | `hi` | Devanagari | AOSP rows, consonants and vowels on long press |
| Marathi | `mr` | Devanagari | InScript rows, Marathi letters on long press |
| Punjabi | `pa` | Gurmukhi | InScript rows, independent vowels, nukta forms and `ੴ` on long press |
| Bengali | `bn` | Bengali | InScript rows, conjuncts and vowels on long press |
| Tamil | `ta` | Tamil | InScript rows, vowels and grantha letters on long press |
| Telugu | `te` | Telugu | InScript rows, vowels and aspirated letters on long press |
| Thai | `th` | Kedmanee | Four rows, no Shift, paired letters on long press |
| Lao | `lo` | Lao | Kedmanee rows, no Shift, paired letters and marks on long press |
| Khmer | `km` | Khmer | NiDA rows, no Shift, coeng key, vowels and diacritics on long press |
| Burmese | `my` | Myanmar3 | Three rows, no Shift, medials and vowels in logical order |
| Chinese | `zh` | Pinyin QWERTY | PinyinStage marks tones; hanzi is a host stage |
| Sundanese | `su-Sund` | Aksara Sunda | Four rows, no Shift, rarangkén and swara on long press |
| Javanese | `jv-Java` | Aksara Jawa | Four rows, no Shift, murda and mahaprana on long press |
| Balinese | `ban-Bali` | Aksara Bali | Three rows, no Shift, pangangge and wayah letters on long press |

Latin languages also carry email, URL and password layouts derived from
their letters with `EmailKeymap.from`, `UrlKeymap.from` and
`PasswordKeymap.from`.

The Nusantara scripts (Sundanese, Javanese and Balinese) need a host-bundled
Unicode font such as Noto Sans Sundanese, Noto Sans Javanese and Noto Sans
Balinese on platforms without system coverage. List them in
`fontFamilyFallback` on both your app's `ThemeData` and
`KeyboardTheme.keyTextStyle`:

```dart
const nusantaraFallback = [
  'Noto Sans Javanese',
  'Noto Sans Sundanese',
  'Noto Sans Balinese',
];
```

Korean brings `HangulStage`, a script composer that turns jamo into syllables
and decomposes them on Backspace. It is exported here, so a host can add one to
its own `InputComposer`:

```dart
final composer = InputComposer(stages: [HangulStage()]);
```

The package exports all five script composers: `HangulStage` (Korean),
`TelexStage` (Vietnamese), `RomajiStage` (Japanese hiragana), `PinyinStage`
(Chinese tone-marked pinyin) and the data-driven `DeadKeyStage`. Each is an
`InputStage` a host can add on its own. For dead keys, a table maps each dead
key to the characters it composes with, and an uppercase base falls back to
its lowercase entry.

```dart
final composer = InputComposer(
  stages: [
    DeadKeyStage(
      combinations: const {
        '´': {'a': 'á', 'e': 'é', 'o': 'ó'},
        '`': {'a': 'à', 'e': 'è'},
      },
    ),
  ],
);
```

## Example

[`example/`](https://github.com/karnadii/flutter_layered_keyboard/tree/main/packages/flutter_layered_keyboard_languages/example)
switches a `LayeredKeyboardInput` between the catalog's languages.
