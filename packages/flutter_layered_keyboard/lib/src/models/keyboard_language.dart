import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../composer/input_stage.dart';
import '../keymaps/letter_keymap.dart';
import 'keymap.dart';
import 'keyboard_strings.dart';

/// One language the keyboard can type in: its name, its direction, its
/// alphabet and accents, and the letters keymap that lays it out.
///
/// A host registers the languages it offers in a
/// [KeyboardLanguageRegistry] and keeps the selected one's id itself;
/// `LayeredKeyboardInput` resolves the active language and passes it to
/// the host's keymap resolver, which is what changes ordinary fields'
/// letters.
@immutable
class KeyboardLanguage {
  /// Creates a language.
  ///
  /// A language has either a configurable letters layout ([letters]) or a
  /// ready-made text keymap ([textKeymap]), never both. [locales] are the
  /// BCP-47 tags [KeyboardLanguageRegistry] matches against a device locale;
  /// when empty, [id] is matched as a tag.
  const KeyboardLanguage({
    required this.id,
    required this.name,
    this.nativeName,
    this.locales = const [],
    this.direction = TextDirection.ltr,
    this.alphabet = '',
    this.accents = const {},
    this.letters,
    this.textKeymap,
    this.emailKeymap,
    this.urlKeymap,
    this.passwordKeymap,
    this.digitPadKeymap,
    this.numericKeymap,
    this.signedKeymap,
    this.phoneKeymap,
    this.dateTimeKeymap,
    this.strings,
    this.createInputStages = _noInputStages,
  }) : assert(
         letters == null || textKeymap == null,
         'Specify either letters or textKeymap, not both.',
       );

  /// Short code naming the language (`'en'`, `'fr'`, `'ar'`, …): the
  /// registry key and the host's persistence key.
  final String id;

  /// The language's name in the app's language, shown in pickers.
  final String name;

  /// The language's name in its own script, when it differs from
  /// [name]; shown first where there is room.
  final String? nativeName;

  /// The BCP-47 tags this language answers to, such as `'fr'`,
  /// `'fr-CA'` or `'fr-bepo'`.
  ///
  /// [KeyboardLanguageRegistry] matches device locales against them,
  /// case-insensitively and with `-` and `_` alike. When empty, [id] is
  /// used as the only tag.
  final List<String> locales;

  /// The direction the language reads in. Metadata for hosts and
  /// pickers: layouts stay physical left-to-right either way.
  final TextDirection direction;

  /// The language's letters in dictionary order, or empty when the
  /// language has no letters of its own to list.
  final String alphabet;

  /// Accented variants by base letter, in long-press order: the
  /// variants a letter key offers, e.g. `'e': 'éèêë'`.
  final Map<String, String> accents;

  /// The language's configurable letters layout, or null when it has a
  /// [textKeymap] or no layout of its own.
  ///
  /// It builds the keymap with [LetterKeymap.build], so a host can ask
  /// for its emoji key or number row variants. Mutually exclusive with
  /// [textKeymap].
  final LetterKeymap? letters;

  /// The language's letters keymap, or null when it has no layout of
  /// its own and fields keep the resolver's `text:` keymap.
  final Keymap? textKeymap;

  /// The effective letters keymap: [textKeymap] or [letters] built, or
  /// null when the language has neither.
  Keymap? get resolvedTextKeymap => textKeymap ?? letters?.build();

  /// The language's email keymap, or null to keep the resolver's
  /// `email:` keymap (then the built-in). Addresses are Latin on most
  /// keyboards, so built-ins leave this null.
  final Keymap? emailKeymap;

  /// The language's URL keymap, or null to keep the resolver's
  /// `url:` keymap (then the built-in).
  final Keymap? urlKeymap;

  /// The language's password keymap, or null to keep the resolver's
  /// `password:` keymap (then the built-in).
  final Keymap? passwordKeymap;

  /// The language's digit pad — numeric passwords, one-time codes and
  /// plain unsigned numbers — or null to keep the resolver's
  /// `digitPad:` keymap (then the built-in). This is where a language
  /// whose digits are not Western (Arabic-Indic digits, say) puts its
  /// own pad.
  final Keymap? digitPadKeymap;

  /// The language's decimal number pad, or null to keep the resolver's
  /// `numeric:` keymap (then the built-in decimal pad).
  final Keymap? numericKeymap;

  /// The language's signed number pad, or null to keep the resolver's
  /// `signed:` keymap (then the built-in signed pad).
  final Keymap? signedKeymap;

  /// The language's phone pad, or null to keep the resolver's
  /// `phone:` keymap (then the built-in).
  final Keymap? phoneKeymap;

  /// The language's date and time pad, or null to keep the resolver's
  /// `dateTime:` keymap (then the built-in).
  final Keymap? dateTimeKeymap;

  /// The keyboard's own words in this language (panel titles, button
  /// labels, spoken labels), or null for the English set. Hosts pass
  /// it to the keyboard as its `strings`.
  final KeyboardStrings? strings;

  /// Creates the typing stages this language needs, fresh for each input
  /// that attaches with the language.
  ///
  /// `LayeredKeyboardInput` and `attachTarget` append them after the
  /// composer's own stages. The default is none; a language with a script to
  /// compose returns its composer here (Korean's Hangul stage lives in
  /// `flutter_layered_keyboard_languages`).
  final List<InputStage> Function() createInputStages;

  /// The safe universal fallback: US English QWERTY.
  ///
  /// It is the default fallback of a [KeyboardLanguageRegistry]. Its letters
  /// are a [LetterKeymap], so a host can build them with its own emoji key or
  /// number row.
  static final KeyboardLanguage usEnglish = KeyboardLanguage(
    id: 'en',
    name: 'English (US)',
    alphabet: 'abcdefghijklmnopqrstuvwxyz',
    accents: _usEnglishAccents,
    letters: LetterKeymap.fromStrings(
      name: 'English (US)',
      rows: const ['qwertyuiop', 'asdfghjkl', 'zxcvbnm'],
      alternates: _letterAlternates(_usEnglishAccents),
    ),
    strings: KeyboardStrings.english,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is KeyboardLanguage &&
          other.id == id &&
          other.name == name &&
          other.nativeName == nativeName &&
          listEquals(other.locales, locales) &&
          other.direction == direction &&
          other.alphabet == alphabet &&
          _mapEquals(other.accents, accents) &&
          other.letters == letters &&
          other.textKeymap == textKeymap &&
          other.emailKeymap == emailKeymap &&
          other.urlKeymap == urlKeymap &&
          other.passwordKeymap == passwordKeymap &&
          other.digitPadKeymap == digitPadKeymap &&
          other.numericKeymap == numericKeymap &&
          other.signedKeymap == signedKeymap &&
          other.phoneKeymap == phoneKeymap &&
          other.dateTimeKeymap == dateTimeKeymap &&
          other.strings == strings &&
          other.createInputStages == createInputStages;

  @override
  int get hashCode => Object.hash(
    id,
    name,
    nativeName,
    Object.hashAll(locales),
    direction,
    alphabet,
    Object.hashAllUnordered(
      accents.entries.map((entry) => Object.hash(entry.key, entry.value)),
    ),
    letters,
    textKeymap,
    emailKeymap,
    urlKeymap,
    passwordKeymap,
    digitPadKeymap,
    numericKeymap,
    signedKeymap,
    phoneKeymap,
    dateTimeKeymap,
    strings,
    createInputStages,
  );

  static bool _mapEquals(Map<String, String> a, Map<String, String> b) {
    if (identical(a, b)) return true;
    if (a.length != b.length) return false;
    for (final entry in a.entries) {
      if (b[entry.key] != entry.value) return false;
    }
    return true;
  }

  static const Object _unset = Object();

  /// Returns a copy with the given fields replaced.
  ///
  /// Nullable fields ([nativeName], [letters], [textKeymap], [signedKeymap]
  /// and the rest) take null to be cleared: omitted fields keep their value,
  /// and an explicit null removes it. Replacing [letters] with a
  /// [textKeymap] takes both in one call, as the constructor's assert
  /// requires.
  KeyboardLanguage copyWith({
    String? id,
    String? name,
    Object? nativeName = _unset,
    List<String>? locales,
    TextDirection? direction,
    String? alphabet,
    Map<String, String>? accents,
    Object? letters = _unset,
    Object? textKeymap = _unset,
    Object? emailKeymap = _unset,
    Object? urlKeymap = _unset,
    Object? passwordKeymap = _unset,
    Object? digitPadKeymap = _unset,
    Object? numericKeymap = _unset,
    Object? signedKeymap = _unset,
    Object? phoneKeymap = _unset,
    Object? dateTimeKeymap = _unset,
    Object? strings = _unset,
    List<InputStage> Function()? createInputStages,
  }) {
    return KeyboardLanguage(
      id: id ?? this.id,
      name: name ?? this.name,
      nativeName: identical(nativeName, _unset)
          ? this.nativeName
          : nativeName as String?,
      locales: locales ?? this.locales,
      direction: direction ?? this.direction,
      alphabet: alphabet ?? this.alphabet,
      accents: accents ?? this.accents,
      letters: identical(letters, _unset)
          ? this.letters
          : letters as LetterKeymap?,
      textKeymap: identical(textKeymap, _unset)
          ? this.textKeymap
          : textKeymap as Keymap?,
      emailKeymap: identical(emailKeymap, _unset)
          ? this.emailKeymap
          : emailKeymap as Keymap?,
      urlKeymap: identical(urlKeymap, _unset)
          ? this.urlKeymap
          : urlKeymap as Keymap?,
      passwordKeymap: identical(passwordKeymap, _unset)
          ? this.passwordKeymap
          : passwordKeymap as Keymap?,
      digitPadKeymap: identical(digitPadKeymap, _unset)
          ? this.digitPadKeymap
          : digitPadKeymap as Keymap?,
      numericKeymap: identical(numericKeymap, _unset)
          ? this.numericKeymap
          : numericKeymap as Keymap?,
      signedKeymap: identical(signedKeymap, _unset)
          ? this.signedKeymap
          : signedKeymap as Keymap?,
      phoneKeymap: identical(phoneKeymap, _unset)
          ? this.phoneKeymap
          : phoneKeymap as Keymap?,
      dateTimeKeymap: identical(dateTimeKeymap, _unset)
          ? this.dateTimeKeymap
          : dateTimeKeymap as Keymap?,
      strings: identical(strings, _unset)
          ? this.strings
          : strings as KeyboardStrings?,
      createInputStages: createInputStages ?? this.createInputStages,
    );
  }
}

List<InputStage> _noInputStages() => const [];

const Map<String, String> _usEnglishAccents = {
  'a': 'àáâäãå',
  'c': 'ç',
  'e': 'éèêë',
  'i': 'íìîï',
  'n': 'ñ',
  'o': 'óòôöõ',
  'u': 'úùûü',
  'y': 'ýÿ',
};

/// [accents] as letter alternates, one per grapheme of each variant string.
Map<String, List<String>> _letterAlternates(Map<String, String> accents) => {
  for (final entry in accents.entries)
    entry.key: [
      for (final rune in entry.value.runes) String.fromCharCode(rune),
    ],
};

/// The languages a host offers, in picker order.
///
/// The registry is immutable: [languages] holds what it was created with,
/// a later language replacing an earlier one of the same id in place. The
/// host owns the instance and the selected language's id; the registry only
/// holds the choices and matches them to device locales.
@immutable
class KeyboardLanguageRegistry {
  /// Creates a registry holding [languages].
  ///
  /// A later language with the same [KeyboardLanguage.id] replaces an
  /// earlier one in place, keeping its position. [fallback] is what
  /// [resolve] returns when no locale matches; it defaults to
  /// [KeyboardLanguage.usEnglish].
  KeyboardLanguageRegistry(
    Iterable<KeyboardLanguage> languages, {
    KeyboardLanguage? fallback,
  }) : languages = List.unmodifiable(_replaceById(languages)),
       fallback = fallback ?? KeyboardLanguage.usEnglish;

  /// The registered languages, in the order pickers show them.
  final List<KeyboardLanguage> languages;

  /// The language [resolve] returns when no preferred locale matches.
  final KeyboardLanguage fallback;

  static List<KeyboardLanguage> _replaceById(
    Iterable<KeyboardLanguage> languages,
  ) {
    final result = <KeyboardLanguage>[];
    final indexById = <String, int>{};
    for (final language in languages) {
      final index = indexById[language.id];
      if (index == null) {
        indexById[language.id] = result.length;
        result.add(language);
      } else {
        result[index] = language;
      }
    }
    return result;
  }

  /// The language with [id], or null when [id] is null or none is
  /// registered.
  KeyboardLanguage? byId(String? id) {
    if (id == null) return null;
    for (final language in languages) {
      if (language.id == id) return language;
    }
    return null;
  }

  /// The language matching the first of [preferred] that any language
  /// answers to, or null when none matches.
  ///
  /// Each locale is tried in order, and for each, tags by decreasing
  /// specificity: exact `language-script-country`, then `language-country`,
  /// then `language-script`, then `language`. A language's tags are its
  /// [KeyboardLanguage.locales], or its [KeyboardLanguage.id] when that list
  /// is empty. Matching is case-insensitive, with `-` and `_` alike, and a
  /// language-only candidate also matches a regional or variant tag of the
  /// same language (`fr` matches `fr-bepo`). The first registered language
  /// wins a tie.
  KeyboardLanguage? match(List<Locale> preferred) {
    for (final locale in preferred) {
      for (final candidate in _candidates(locale)) {
        for (final language in languages) {
          final tags = language.locales.isEmpty
              ? [language.id]
              : language.locales;
          for (final tag in tags) {
            if (_matches(candidate, _normalize(tag))) return language;
          }
        }
      }
    }
    return null;
  }

  /// The best match for [preferred], or [fallback] when none matches.
  KeyboardLanguage resolve(List<Locale> preferred) =>
      match(preferred) ?? fallback;

  /// The tags of [locale], most specific first.
  static Iterable<String> _candidates(Locale locale) sync* {
    final language = locale.languageCode.toLowerCase();
    final script = locale.scriptCode?.toLowerCase();
    final country = locale.countryCode?.toLowerCase();
    if (script != null && country != null) yield '$language-$script-$country';
    if (country != null) yield '$language-$country';
    if (script != null) yield '$language-$script';
    yield language;
  }

  static String _normalize(String tag) =>
      tag.trim().replaceAll('_', '-').toLowerCase();

  static bool _matches(String candidate, String tag) {
    if (tag == candidate) return true;
    if (candidate.contains('-')) return false;
    return tag.split('-').first == candidate;
  }
}
