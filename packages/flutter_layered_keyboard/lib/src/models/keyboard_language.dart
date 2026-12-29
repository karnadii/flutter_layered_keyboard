import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../copy_with.dart';
import '../composer/input_stage.dart';
import '../keymaps/letter_keymap.dart';
import '../keymaps/us_en_keymap.dart';
import 'key_alternate.dart';
import 'key_binding.dart';
import 'keyboard_action.dart';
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
final class KeyboardLanguage {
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
  ///
  /// Only letter variants are listed here. Punctuation and digits a key
  /// also offers on a long press stay in the key's own alternates, so
  /// `'a'` lists its accents while the `a` key still offers `@`.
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
    letters: LetterKeymap(
      name: 'English (US)',
      // The digit hints are already alternates of the canonical rows.
      showDigitHints: false,
      rows: _usEnglishLetterRows,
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

  /// A copy with the given fields replaced.
  ///
  /// A field left out keeps its value, and null clears one that may be null.
  ///
  /// Replacing [letters] with a [textKeymap] clears one and sets the other in
  /// the same call, since a language takes only one of them.
  KeyboardLanguage Function({
    String id,
    String name,
    String? nativeName,
    List<String> locales,
    TextDirection direction,
    String alphabet,
    Map<String, String> accents,
    LetterKeymap? letters,
    Keymap? textKeymap,
    Keymap? emailKeymap,
    Keymap? urlKeymap,
    Keymap? passwordKeymap,
    Keymap? digitPadKeymap,
    Keymap? numericKeymap,
    Keymap? signedKeymap,
    Keymap? phoneKeymap,
    Keymap? dateTimeKeymap,
    KeyboardStrings? strings,
    List<InputStage> Function() createInputStages,
  })
  get copyWith => _copyWith;

  KeyboardLanguage _copyWith({
    Object? id = unset,
    Object? name = unset,
    Object? nativeName = unset,
    Object? locales = unset,
    Object? direction = unset,
    Object? alphabet = unset,
    Object? accents = unset,
    Object? letters = unset,
    Object? textKeymap = unset,
    Object? emailKeymap = unset,
    Object? urlKeymap = unset,
    Object? passwordKeymap = unset,
    Object? digitPadKeymap = unset,
    Object? numericKeymap = unset,
    Object? signedKeymap = unset,
    Object? phoneKeymap = unset,
    Object? dateTimeKeymap = unset,
    Object? strings = unset,
    Object? createInputStages = unset,
  }) {
    return KeyboardLanguage(
      id: given(id, this.id),
      name: given(name, this.name),
      nativeName: given(nativeName, this.nativeName),
      locales: given(locales, this.locales),
      direction: given(direction, this.direction),
      alphabet: given(alphabet, this.alphabet),
      accents: given(accents, this.accents),
      letters: given(letters, this.letters),
      textKeymap: given(textKeymap, this.textKeymap),
      emailKeymap: given(emailKeymap, this.emailKeymap),
      urlKeymap: given(urlKeymap, this.urlKeymap),
      passwordKeymap: given(passwordKeymap, this.passwordKeymap),
      digitPadKeymap: given(digitPadKeymap, this.digitPadKeymap),
      numericKeymap: given(numericKeymap, this.numericKeymap),
      signedKeymap: given(signedKeymap, this.signedKeymap),
      phoneKeymap: given(phoneKeymap, this.phoneKeymap),
      dateTimeKeymap: given(dateTimeKeymap, this.dateTimeKeymap),
      strings: given(strings, this.strings),
      createInputStages: given(createInputStages, this.createInputStages),
    );
  }
}

List<InputStage> _noInputStages() => const [];

/// The US English letter rows as [LetterKey]s, taken from [UsEnKeymap].
///
/// [UsEnKeymap] is the canonical English layout: its letter keys, their
/// alternates and their order are the one definition of English here, so a
/// language built from them cannot drift from the keyboard a host shows.
final List<List<LetterKey>> _usEnglishLetterRows = _letterRowsOf(
  UsEnKeymap.defaultRows,
);

List<List<LetterKey>> _letterRowsOf(List<List<RowItem>> rows) {
  final result = <List<LetterKey>>[];
  for (final row in rows) {
    // The bottom action row starts the full keymap's chrome.
    if (row.any(_isSpaceKey)) break;
    result.add(
      List.unmodifiable([
        for (final item in row)
          if (item is KeyBinding && item.action is CharacterAction)
            LetterKey(
              (item.action as CharacterAction).character,
              alternates: List.unmodifiable([
                for (final alternate in item.alternates)
                  ?_alternateText(alternate),
              ]),
            ),
      ]),
    );
  }
  return List.unmodifiable(result);
}

bool _isSpaceKey(RowItem item) => switch (item) {
  KeyBinding(action: SpaceAction()) => true,
  RowSpan(binding: KeyBinding(action: SpaceAction())) => true,
  _ => false,
};

String? _alternateText(KeyAlternate alternate) => switch (alternate.action) {
  CharacterAction(:final character) => character,
  _ => alternate.label,
};

/// [UsEnKeymap]'s long-press letter variants by base letter, in their order.
///
/// Digits and punctuation are left out: [KeyboardLanguage.accents] lists
/// letter variants, while the keys keep their full alternates.
final Map<String, String> _usEnglishAccents = Map.unmodifiable({
  for (final row in _usEnglishLetterRows)
    for (final key in row)
      if (_accentsOf(key).isNotEmpty) key.character: _accentsOf(key).join(),
});

Iterable<String> _accentsOf(LetterKey key) => key.alternates.where(
  (alternate) => RegExp(r'^\p{L}$', unicode: true).hasMatch(alternate),
);

/// The locale of text typed in [language]: the first of its tags, or
/// [appLocale] when that is a locale of the same language and script, since it
/// also knows the country.
Locale localeOfLanguage(KeyboardLanguage language, Locale? appLocale) {
  final tag = language.locales.isEmpty ? language.id : language.locales.first;
  final parts = tag.trim().split(RegExp('[-_]'));
  String? script;
  String? country;
  for (final part in parts.skip(1)) {
    // What follows a single letter is private to whoever made the tag.
    if (part.length == 1) break;
    if (script == null && country == null && _scriptTag.hasMatch(part)) {
      script = part[0].toUpperCase() + part.substring(1).toLowerCase();
    } else if (country == null && _countryTag.hasMatch(part)) {
      country = part.toUpperCase();
    }
  }
  final code = parts.first.toLowerCase();
  if (appLocale != null &&
      appLocale.languageCode == code &&
      (country == null || country == appLocale.countryCode) &&
      (script == null || script == appLocale.scriptCode)) {
    return appLocale;
  }
  return Locale.fromSubtags(
    languageCode: code.isEmpty ? 'und' : code,
    scriptCode: script,
    countryCode: country,
  );
}

final RegExp _scriptTag = RegExp(r'^[A-Za-z]{4}$');
final RegExp _countryTag = RegExp(r'^(?:[A-Za-z]{2}|[0-9]{3})$');

/// The languages a host offers, in picker order.
///
/// The registry is immutable: [languages] holds what it was created with,
/// a later language replacing an earlier one of the same id in place. The
/// host owns the instance and the selected language's id; the registry only
/// holds the choices and matches them to device locales.
@immutable
final class KeyboardLanguageRegistry {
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
  /// Each locale is tried in order, and for each, the most specific matching
  /// tag wins: an exact tag first, then one sharing the locale's script, then
  /// one sharing its country, then any tag of the same language. A
  /// language-only tag also answers a regional or variant locale (`fr`
  /// matches `fr-bepo`), but an exact bare registration beats a regional
  /// variant for a bare locale. Matching is case-insensitive, with `-` and
  /// `_` alike. The first registered language wins a tie.
  KeyboardLanguage? match(List<Locale> preferred) {
    for (final locale in preferred) {
      KeyboardLanguage? best;
      var bestRank = _noMatch;
      for (final language in languages) {
        final tags = language.locales.isEmpty
            ? [language.id]
            : language.locales;
        for (final tag in tags) {
          final rank = _matchRank(locale, _normalize(tag));
          if (rank < bestRank) {
            bestRank = rank;
            best = language;
          }
        }
      }
      if (best != null) return best;
    }
    return null;
  }

  /// The best match for [preferred], or [fallback] when none matches.
  KeyboardLanguage resolve(List<Locale> preferred) =>
      match(preferred) ?? fallback;

  static const int _noMatch = 1 << 30;

  static String _normalize(String tag) =>
      tag.trim().replaceAll('_', '-').toLowerCase();

  /// How specifically [tag] matches [locale]: lower is more specific, or
  /// [_noMatch] when the language differs.
  ///
  /// An exact tag is best, then one sharing the locale's script, then one
  /// sharing its country, then any tag of the same language. A tag with
  /// another script never counts as a country match.
  static int _matchRank(Locale locale, String tag) {
    final language = locale.languageCode.toLowerCase();
    final parts = tag.split('-');
    if (parts.first != language) return _noMatch;
    final script = locale.scriptCode?.toLowerCase();
    final country = locale.countryCode?.toLowerCase();
    final exact = [language, ?script, ?country].join('-');
    if (tag == exact) return 0;
    final tagScript = parts.length > 1 && _isScript(parts[1]) ? parts[1] : null;
    if (script != null && tagScript == script) return 1;
    if (script != null && tagScript != null) return 3;
    if (country != null && parts.contains(country)) return 2;
    return 3;
  }

  /// Whether [part] is a BCP-47 script subtag, which is four letters.
  static bool _isScript(String part) =>
      part.length == 4 && RegExp(r'^[a-z]+$').hasMatch(part);
}
