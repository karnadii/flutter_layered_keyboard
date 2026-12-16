import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

import 'arabic/arabic_language.dart';
import 'french/french_language.dart';
import 'german/german_language.dart';
import 'indonesian/indonesian_language.dart';
import 'korean/korean_language.dart';
import 'portuguese/portuguese_language.dart';
import 'spanish/spanish_language.dart';

/// The languages of `flutter_layered_keyboard_languages`, as a catalog.
///
/// Each language is a static of its own, so a host that only offers one
/// imports only that one's data, and [all] collects them in picker order for
/// a [KeyboardLanguageRegistry].
///
/// ```dart
/// LayeredKeyboardInput(
///   languages: KeyboardLanguages.registry,
///   language: KeyboardLanguages.french,
///   child: child,
/// );
/// ```
abstract final class KeyboardLanguages {
  /// US English, the core package's safe fallback.
  static final KeyboardLanguage english = KeyboardLanguage.usEnglish;

  /// Indonesian: US QWERTY with loanword accents.
  static final KeyboardLanguage indonesian = indonesianLanguage;

  /// Spanish: QWERTY with `ñ` and accented vowels.
  static final KeyboardLanguage spanish = spanishLanguage;

  /// French: AZERTY letters with accented vowels and `ç`.
  static final KeyboardLanguage french = frenchLanguage;

  /// German: QWERTZ letters with `ü`, `ö`, `ä` and `ß`.
  static final KeyboardLanguage german = germanLanguage;

  /// Portuguese: QWERTY with `ç` and accented vowels.
  static final KeyboardLanguage portuguese = portugueseLanguage;

  /// Arabic: right-to-left Arabic letters without Shift.
  static final KeyboardLanguage arabic = arabicLanguage;

  /// Korean: two-set Hangul jamo with the Hangul composing stage.
  static final KeyboardLanguage korean = koreanLanguage;

  /// Every language in picker order, US English first.
  static List<KeyboardLanguage> get all => [
    english,
    indonesian,
    spanish,
    french,
    german,
    portuguese,
    arabic,
    korean,
  ];

  /// A registry of [all], falling back to US English.
  static KeyboardLanguageRegistry get registry => KeyboardLanguageRegistry(all);
}
