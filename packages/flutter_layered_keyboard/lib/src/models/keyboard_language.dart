import 'package:flutter/widgets.dart';

import '../keymaps/arabic_keymap.dart';
import '../keymaps/french_keymap.dart';
import '../keymaps/german_keymap.dart';
import '../keymaps/indonesian_keymap.dart';
import '../keymaps/portuguese_keymap.dart';
import '../keymaps/spanish_keymap.dart';
import '../keymaps/us_en_keymap.dart';
import 'keyboard_keymap.dart';

/// One language the keyboard can type in: its name, its direction, its
/// alphabet and accents, and the letters keymap that lays it out.
///
/// A host registers the languages it offers in a
/// [KeyboardLanguageRegistry] and keeps the selected one's id itself;
/// passing the language to a `DefaultKeymapResolver` (its `language`
/// slot) is what changes ordinary fields' letters.
@immutable
class KeyboardLanguage {
  /// Creates a language.
  const KeyboardLanguage({
    required this.id,
    required this.name,
    this.nativeName,
    this.direction = TextDirection.ltr,
    this.alphabet = '',
    this.accents = const {},
    this.textKeymap,
    this.emailKeymap,
    this.urlKeymap,
    this.passwordKeymap,
    this.digitPadKeymap,
    this.numericKeymap,
    this.signedKeymap,
    this.phoneKeymap,
  });

  /// Short code naming the language (`'en'`, `'fr'`, `'ar'`, …): the
  /// registry key and the host's persistence key.
  final String id;

  /// The language's name in the app's language, shown in pickers.
  final String name;

  /// The language's name in its own script, when it differs from
  /// [name]; shown first where there is room.
  final String? nativeName;

  /// The direction the language reads in. Metadata for hosts and
  /// pickers: layouts stay physical left-to-right either way.
  final TextDirection direction;

  /// The language's letters in dictionary order, or empty when the
  /// language has no letters of its own to list.
  final String alphabet;

  /// Accented variants by base letter, in long-press order: the
  /// variants a letter key offers, e.g. `'e': 'éèêë'`.
  final Map<String, String> accents;

  /// The language's letters keymap, or null when it has no layout of
  /// its own and fields keep the resolver's `text:` keymap.
  final KeyboardKeymap? textKeymap;

  /// The language's email keymap, or null to keep the resolver's
  /// `email:` keymap (then the built-in). Addresses are Latin on most
  /// keyboards, so built-ins leave this null.
  final KeyboardKeymap? emailKeymap;

  /// The language's URL keymap, or null to keep the resolver's
  /// `url:` keymap (then the built-in).
  final KeyboardKeymap? urlKeymap;

  /// The language's password keymap, or null to keep the resolver's
  /// `password:` keymap (then the built-in).
  final KeyboardKeymap? passwordKeymap;

  /// The language's digit pad — numeric passwords, one-time codes and
  /// plain unsigned numbers — or null to keep the resolver's
  /// `digitPad:` keymap (then the built-in). This is where a language
  /// whose digits are not Western (Arabic-Indic digits, say) puts its
  /// own pad.
  final KeyboardKeymap? digitPadKeymap;

  /// The language's decimal number pad, or null to keep the resolver's
  /// `numeric:` keymap (then the built-in decimal pad).
  final KeyboardKeymap? numericKeymap;

  /// The language's signed number pad, or null to keep the resolver's
  /// `signed:` keymap (then the built-in signed pad).
  final KeyboardKeymap? signedKeymap;

  /// The language's phone pad, or null to keep the resolver's
  /// `phone:` keymap (then the built-in).
  final KeyboardKeymap? phoneKeymap;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is KeyboardLanguage &&
          other.id == id &&
          other.name == name &&
          other.nativeName == nativeName &&
          other.direction == direction &&
          other.alphabet == alphabet &&
          _mapEquals(other.accents, accents) &&
          other.textKeymap == textKeymap &&
          other.emailKeymap == emailKeymap &&
          other.urlKeymap == urlKeymap &&
          other.passwordKeymap == passwordKeymap &&
          other.digitPadKeymap == digitPadKeymap &&
          other.numericKeymap == numericKeymap &&
          other.signedKeymap == signedKeymap &&
          other.phoneKeymap == phoneKeymap;

  @override
  int get hashCode => Object.hash(
    id,
    name,
    nativeName,
    direction,
    alphabet,
    Object.hashAllUnordered(
      accents.entries.map((entry) => Object.hash(entry.key, entry.value)),
    ),
    textKeymap,
    emailKeymap,
    urlKeymap,
    passwordKeymap,
    digitPadKeymap,
    numericKeymap,
    signedKeymap,
    phoneKeymap,
  );

  static bool _mapEquals(Map<String, String> a, Map<String, String> b) {
    if (identical(a, b)) return true;
    if (a.length != b.length) return false;
    for (final entry in a.entries) {
      if (b[entry.key] != entry.value) return false;
    }
    return true;
  }
}

/// The languages the package ships, in picker order: US English first,
/// then the languages of the 0.6 set.
abstract final class KeyboardLanguages {
  /// Every built-in language.
  static final List<KeyboardLanguage> builtIns = [
    KeyboardLanguage(
      id: 'en',
      name: 'English (US)',
      alphabet: 'abcdefghijklmnopqrstuvwxyz',
      accents: const {
        'a': 'àáâäãå',
        'c': 'ç',
        'e': 'éèêë',
        'i': 'íìîï',
        'n': 'ñ',
        'o': 'óòôöõ',
        'u': 'úùûü',
        'y': 'ýÿ',
      },
      textKeymap: UsEnKeymap.defaultKeymap,
    ),
    KeyboardLanguage(
      id: 'id',
      name: 'Indonesian',
      nativeName: 'Bahasa Indonesia',
      alphabet: 'abcdefghijklmnopqrstuvwxyz',
      accents: IndonesianKeymap.accents,
      textKeymap: IndonesianKeymap.defaultKeymap,
    ),
    KeyboardLanguage(
      id: 'es',
      name: 'Spanish',
      nativeName: 'Español',
      alphabet: 'abcdefghijklmnñopqrstuvwxyz',
      accents: SpanishKeymap.accents,
      textKeymap: SpanishKeymap.defaultKeymap,
    ),
    KeyboardLanguage(
      id: 'fr',
      name: 'French',
      nativeName: 'Français',
      alphabet: 'abcdefghijklmnopqrstuvwxyz',
      accents: FrenchKeymap.accents,
      textKeymap: FrenchKeymap.defaultKeymap,
    ),
    KeyboardLanguage(
      id: 'de',
      name: 'German',
      nativeName: 'Deutsch',
      alphabet: 'abcdefghijklmnopqrstuvwxyzäöüß',
      accents: GermanKeymap.accents,
      textKeymap: GermanKeymap.defaultKeymap,
    ),
    KeyboardLanguage(
      id: 'pt',
      name: 'Portuguese',
      nativeName: 'Português',
      alphabet: 'abcdefghijklmnopqrstuvwxyzç',
      accents: PortugueseKeymap.accents,
      textKeymap: PortugueseKeymap.defaultKeymap,
    ),
    KeyboardLanguage(
      id: 'ar',
      name: 'Arabic',
      nativeName: 'العربية',
      direction: TextDirection.rtl,
      alphabet: 'ابتثجحخدذرزسشصضطظعغفقكلمنهويةؤئءآأإ',
      accents: ArabicKeymap.accents,
      textKeymap: ArabicKeymap.defaultKeymap,
    ),
  ];
}

/// The languages a host offers, in picker order.
///
/// Starts from [KeyboardLanguages.builtIns] unless given its own list.
/// [register] adds a language or replaces the one with its id (keeping
/// its place), so a host can override a built-in layout. The host
/// owns the instance and the selected language's id; the registry
/// only holds the choices.
class KeyboardLanguageRegistry {
  /// Creates a registry holding [languages], or the built-ins.
  KeyboardLanguageRegistry([Iterable<KeyboardLanguage>? languages])
    : _languages = [...(languages ?? KeyboardLanguages.builtIns)];

  final List<KeyboardLanguage> _languages;

  /// The registered languages, in the order pickers show them.
  List<KeyboardLanguage> get languages => List.unmodifiable(_languages);

  /// The language that best matches the system [locale], or null
  /// when the registry is empty.
  ///
  /// Matching is by decreasing specificity: an exact id (`'fr_CA'`
  /// when registered), then language and script (`'zh_Hans'`), then
  /// the language alone (`'fr'` for `fr_CA` and `fr_BE` alike), then
  /// [fallbackId], then `'en'` when registered, then the first
  /// registered language.
  KeyboardLanguage? resolve(Locale locale, {String? fallbackId}) {
    final script = locale.scriptCode;
    final candidates = [
      locale.toString(),
      locale.toLanguageTag(),
      if (script != null) '${locale.languageCode}_$script',
      locale.languageCode,
    ];
    for (final candidate in candidates) {
      final language = byId(candidate);
      if (language != null) return language;
    }
    if (fallbackId != null) {
      final fallback = byId(fallbackId);
      if (fallback != null) return fallback;
    }
    return byId('en') ?? (_languages.isEmpty ? null : _languages.first);
  }

  /// The language with [id], or null when none is registered.
  KeyboardLanguage? byId(String id) {
    for (final language in _languages) {
      if (language.id == id) return language;
    }
    return null;
  }

  /// Adds [language], replacing any registered one with its id in
  /// place.
  void register(KeyboardLanguage language) {
    final index = _languages.indexWhere((other) => other.id == language.id);
    if (index >= 0) {
      _languages[index] = language;
    } else {
      _languages.add(language);
    }
  }
}
