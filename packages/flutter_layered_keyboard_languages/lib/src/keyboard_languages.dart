import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

import 'arabic/arabic_language.dart';
import 'balinese/balinese_language.dart';
import 'bengali/bengali_language.dart';
import 'burmese/burmese_language.dart';
import 'chinese/chinese_language.dart';
import 'filipino/filipino_language.dart';
import 'french/french_language.dart';
import 'german/german_language.dart';
import 'greek/greek_language.dart';
import 'hausa/hausa_language.dart';
import 'hebrew/hebrew_language.dart';
import 'hindi/hindi_language.dart';
import 'indonesian/indonesian_language.dart';
import 'italian/italian_language.dart';
import 'japanese/japanese_language.dart';
import 'javanese/javanese_language.dart';
import 'khmer/khmer_language.dart';
import 'korean/korean_language.dart';
import 'lao/lao_language.dart';
import 'malay/malay_language.dart';
import 'marathi/marathi_language.dart';
import 'persian/persian_language.dart';
import 'polish/polish_language.dart';
import 'portuguese/portuguese_language.dart';
import 'punjabi/punjabi_language.dart';
import 'russian/russian_language.dart';
import 'spanish/spanish_language.dart';
import 'sundanese/sundanese_language.dart';
import 'swahili/swahili_language.dart';
import 'tamil/tamil_language.dart';
import 'telugu/telugu_language.dart';
import 'thai/thai_language.dart';
import 'turkish/turkish_language.dart';
import 'ukrainian/ukrainian_language.dart';
import 'urdu/urdu_language.dart';
import 'vietnamese/vietnamese_language.dart';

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

  /// Malay: US QWERTY with loanword accents.
  static final KeyboardLanguage malay = malayLanguage;

  /// Filipino: US QWERTY with `ñ` and accented vowels.
  static final KeyboardLanguage filipino = filipinoLanguage;

  /// Spanish: QWERTY with `ñ` and accented vowels.
  static final KeyboardLanguage spanish = spanishLanguage;

  /// French: AZERTY letters with accented vowels and `ç`.
  static final KeyboardLanguage french = frenchLanguage;

  /// German: QWERTZ letters with `ü`, `ö`, `ä` and `ß`.
  static final KeyboardLanguage german = germanLanguage;

  /// Portuguese: QWERTY with `ç` and accented vowels.
  static final KeyboardLanguage portuguese = portugueseLanguage;

  /// Italian: QWERTY with accented vowels.
  static final KeyboardLanguage italian = italianLanguage;

  /// Swahili: US QWERTY with accented vowels.
  static final KeyboardLanguage swahili = swahiliLanguage;

  /// Hausa: US QWERTY with the hooked Boko letters `ɓ`, `ɗ`, `ƙ` and `ƴ`.
  static final KeyboardLanguage hausa = hausaLanguage;

  /// Arabic: right-to-left Arabic letters without Shift.
  static final KeyboardLanguage arabic = arabicLanguage;

  /// Korean: two-set Hangul jamo with the Hangul composing stage.
  static final KeyboardLanguage korean = koreanLanguage;

  /// Russian: ЙЦУКЕН Cyrillic with `ё` and `ъ` on a long press.
  static final KeyboardLanguage russian = russianLanguage;

  /// Ukrainian: ЙЦУКЕН Cyrillic with `ї`, `є` in place and `ґ` on a long press.
  static final KeyboardLanguage ukrainian = ukrainianLanguage;

  /// Greek: the standard Greek rows with tonos and diaeresis on a long press.
  static final KeyboardLanguage greek = greekLanguage;

  /// Hebrew: right-to-left Hebrew letters without Shift.
  static final KeyboardLanguage hebrew = hebrewLanguage;

  /// Turkish: Turkish QWERTY with Turkish casing.
  static final KeyboardLanguage turkish = turkishLanguage;

  /// Polish: QWERTY with the Polish diacritics on a long press.
  static final KeyboardLanguage polish = polishLanguage;

  /// Persian: right-to-left Persian letters without Shift.
  static final KeyboardLanguage persian = persianLanguage;

  /// Urdu: right-to-left Urdu letters without Shift.
  static final KeyboardLanguage urdu = urduLanguage;

  /// Vietnamese: QWERTY with Vietnamese letters on a long press and a Telex
  /// composing stage.
  static final KeyboardLanguage vietnamese = vietnameseLanguage;

  /// Japanese: romaji QWERTY with a kana composing stage.
  static final KeyboardLanguage japanese = japaneseLanguage;

  /// Hindi: the Devanagari rows, typed directly.
  static final KeyboardLanguage hindi = hindiLanguage;

  /// Marathi: the Devanagari InScript rows with the Marathi letters, typed
  /// directly.
  static final KeyboardLanguage marathi = marathiLanguage;

  /// Punjabi: the Gurmukhi InScript rows, typed directly.
  static final KeyboardLanguage punjabi = punjabiLanguage;

  /// Bengali: the Bangla InScript rows, typed directly.
  static final KeyboardLanguage bengali = bengaliLanguage;

  /// Tamil: the Tamil InScript rows, typed directly.
  static final KeyboardLanguage tamil = tamilLanguage;

  /// Telugu: the Telugu InScript rows, typed directly.
  static final KeyboardLanguage telugu = teluguLanguage;

  /// Thai: the Kedmanee rows, typed directly.
  static final KeyboardLanguage thai = thaiLanguage;

  /// Lao: the Kedmanee rows, typed directly.
  static final KeyboardLanguage lao = laoLanguage;

  /// Khmer: the NiDA rows, typed directly.
  static final KeyboardLanguage khmer = khmerLanguage;

  /// Burmese: the Myanmar3 rows, typed directly.
  static final KeyboardLanguage burmese = burmeseLanguage;

  /// Chinese: pinyin QWERTY with a tone-mark composing stage.
  static final KeyboardLanguage chinese = chineseLanguage;

  /// Sundanese: the Aksara Sunda Baku rows, typed directly.
  static final KeyboardLanguage sundanese = sundaneseLanguage;

  /// Javanese: the Aksara Jawa rows, typed directly.
  static final KeyboardLanguage javanese = javaneseLanguage;

  /// Balinese: the Aksara Bali rows, typed directly.
  static final KeyboardLanguage balinese = balineseLanguage;

  /// Every language in picker order, US English first.
  static List<KeyboardLanguage> get all => [
    english,
    indonesian,
    malay,
    filipino,
    spanish,
    french,
    german,
    portuguese,
    italian,
    swahili,
    hausa,
    arabic,
    korean,
    russian,
    ukrainian,
    greek,
    hebrew,
    turkish,
    polish,
    persian,
    urdu,
    vietnamese,
    japanese,
    hindi,
    marathi,
    punjabi,
    bengali,
    tamil,
    telugu,
    thai,
    lao,
    khmer,
    burmese,
    chinese,
    sundanese,
    javanese,
    balinese,
  ];

  /// A registry of [all], falling back to US English.
  static KeyboardLanguageRegistry get registry => KeyboardLanguageRegistry(all);
}
