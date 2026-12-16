# flutter_layered_keyboard_languages

[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

Language definitions for
[`flutter_layered_keyboard`](https://github.com/karnadii/flutter_layered_keyboard):
letter layouts, localized keyboard strings and input stages for Indonesian,
Spanish, French, German, Portuguese, Arabic and Korean. Core ships US English
as its safe fallback; this package adds the rest of the catalog.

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

| Language | Id | Letters | Notes |
| --- | --- | --- | --- |
| English (US) | `en` | QWERTY | Core's fallback |
| Indonesian | `id` | QWERTY | Loanword accents |
| Spanish | `es` | QWERTY | `ñ`, accented vowels |
| French | `fr` | AZERTY | Accented vowels, `ç` |
| German | `de` | QWERTZ | `ü`, `ö`, `ä`, `ß` |
| Portuguese | `pt` | QWERTY | `ç`, `ã`, `õ` |
| Arabic | `ar` | Arabic | Right to left, no Shift |
| Korean | `ko` | 두벌식 | Hangul stage composes syllables |

Latin languages also carry email, URL and password layouts derived from
their letters with `EmailKeymap.from`, `UrlKeymap.from` and
`PasswordKeymap.from`.

Korean brings `HangulStage`, a script composer that turns jamo into syllables
and decomposes them on Backspace. It is exported here, so a host can add one to
its own `InputComposer`:

```dart
final composer = InputComposer(stages: [HangulStage()]);
```

## Example

[`example/`](https://github.com/karnadii/flutter_layered_keyboard/tree/main/packages/flutter_layered_keyboard_languages/example)
switches a `LayeredKeyboardInput` between the catalog's languages.
