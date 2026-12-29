import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show Locale;
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_languages.dart';

TextInputConfiguration configuration({
  TextInputType inputType = TextInputType.text,
  bool obscureText = false,
  List<String> hints = const [],
}) => TextInputConfiguration(
  inputType: inputType,
  obscureText: obscureText,
  autofillConfiguration: AutofillConfiguration(
    uniqueIdentifier: 'field',
    autofillHints: hints,
    currentEditingValue: TextEditingValue.empty,
  ),
);

/// The label bound at [slot] of [keymap]'s default layer.
String? labelAt(Keymap keymap, String slot) =>
    keymap.layer('default')!.bindings[slot]?.label;

/// Whether [keymap]'s default layer types [char] somewhere.
bool typesChar(Keymap keymap, String char) => keymap
    .layer('default')!
    .bindings
    .values
    .any(
      (binding) =>
          binding.action is CharacterAction &&
          (binding.action as CharacterAction).character == char,
    );

/// The alternates of the key typing [char] in [keymap]'s default layer.
List<String?> alternatesOf(Keymap keymap, String char) {
  final binding = keymap
      .layer('default')!
      .bindings
      .values
      .firstWhere(
        (binding) =>
            binding.action is CharacterAction &&
            (binding.action as CharacterAction).character == char,
      );
  return [for (final alternate in binding.alternates) alternate.label];
}

void main() {
  group('KeyboardLanguage', () {
    test('letters and textKeymap are mutually exclusive', () {
      expect(
        () => KeyboardLanguage(
          id: 'x',
          name: 'X',
          letters: const LetterKeymap(
            name: 'x',
            rows: [
              [LetterKey('a')],
            ],
          ),
          textKeymap: UsEnKeymap.standard,
        ),
        throwsAssertionError,
      );
    });

    test('resolvedTextKeymap is textKeymap, else letters built, else null', () {
      const letters = LetterKeymap(
        name: 'X',
        rows: [
          [LetterKey('a')],
        ],
      );
      const fromLetters = KeyboardLanguage(
        id: 'x',
        name: 'X',
        letters: letters,
      );
      expect(fromLetters.resolvedTextKeymap, letters.build());

      final fromText = KeyboardLanguage(
        id: 'x',
        name: 'X',
        textKeymap: UsEnKeymap.standard,
      );
      expect(fromText.resolvedTextKeymap, same(UsEnKeymap.standard));

      expect(
        const KeyboardLanguage(id: 'x', name: 'X').resolvedTextKeymap,
        isNull,
      );
    });

    test('copyWith replaces fields and clears nullable ones with null', () {
      final language = KeyboardLanguage(
        id: 'x',
        name: 'X',
        nativeName: 'Xs',
        textKeymap: UsEnKeymap.standard,
        signedKeymap: NumericKeymap.signed,
        dateTimeKeymap: DateTimeKeymap.standard,
        strings: KeyboardStrings.english,
      );
      expect(language.copyWith(), language);
      expect(language.copyWith(name: 'Y').name, 'Y');
      expect(language.copyWith(locales: const ['x-XX']).locales, ['x-XX']);
      expect(language.copyWith(nativeName: null).nativeName, isNull);
      expect(language.copyWith(textKeymap: null).textKeymap, isNull);
      expect(language.copyWith(strings: null).strings, isNull);
      expect(language.copyWith(signedKeymap: null).signedKeymap, isNull);
      expect(language.copyWith(dateTimeKeymap: null).dateTimeKeymap, isNull);
      expect(
        language.copyWith(nativeName: 'Z').nativeName,
        'Z',
        reason: 'omitted fields keep their value',
      );
    });

    test('copyWith can swap letters for a textKeymap and back', () {
      const letters = LetterKeymap(
        name: 'X',
        rows: [
          [LetterKey('a')],
        ],
      );
      final withText = KeyboardLanguage(
        id: 'x',
        name: 'X',
        textKeymap: UsEnKeymap.standard,
      );
      final withLetters = withText.copyWith(letters: letters, textKeymap: null);
      expect(withLetters.letters, letters);
      expect(withLetters.textKeymap, isNull);
      expect(withLetters.resolvedTextKeymap, letters.build());

      final backToText = withLetters.copyWith(
        letters: null,
        textKeymap: UsEnKeymap.standard,
      );
      expect(backToText.letters, isNull);
      expect(backToText.textKeymap, same(UsEnKeymap.standard));
    });

    test('signedKeymap and dateTimeKeymap hold their pads', () {
      final language = KeyboardLanguage(
        id: 'x',
        name: 'X',
        signedKeymap: NumericKeymap.signed,
        dateTimeKeymap: DateTimeKeymap.standard,
      );
      expect(language.signedKeymap, NumericKeymap.signed);
      expect(language.dateTimeKeymap, DateTimeKeymap.standard);
    });

    test('usEnglish is US QWERTY with English strings', () {
      final english = KeyboardLanguage.usEnglish;
      expect(english.id, 'en');
      expect(english.name, 'English (US)');
      expect(english.letters, isNotNull);
      expect(english.textKeymap, isNull);
      expect(english.strings, KeyboardStrings.english);
      expect(english.resolvedTextKeymap!.validate, returnsNormally);
      expect(english.resolvedTextKeymap!.layer('default'), isNotNull);
    });

    test('usEnglish letters match UsEnKeymap in every variant', () {
      final letters = KeyboardLanguage.usEnglish.letters!;
      for (final (name, hasEmojiKey, hasNumberRow, expected) in [
        ('plain', false, false, UsEnKeymap.standard),
        ('emoji key', true, false, UsEnKeymap.build(hasEmojiKey: true)),
        ('number row', false, true, UsEnKeymap.build(hasNumberRow: true)),
        (
          'emoji key and number row',
          true,
          true,
          UsEnKeymap.build(hasEmojiKey: true, hasNumberRow: true),
        ),
      ]) {
        final actual = letters.build(
          hasEmojiKey: hasEmojiKey,
          hasNumberRow: hasNumberRow,
        );
        expect(
          actual.layer(actual.defaultLayerName)!.bindings,
          expected.layer(expected.defaultLayerName)!.bindings,
          reason: name,
        );
        expect(
          [for (final layout in actual.layouts) layout.id],
          [for (final layout in expected.layouts) layout.id],
          reason: name,
        );
      }
    });

    test('usEnglish keys keep their punctuation, in its order', () {
      expect(alternatesOf(UsEnKeymap.standard, 'a'), contains('@'));
      expect(alternatesOf(UsEnKeymap.standard, 's'), contains('#'));
      expect(alternatesOf(UsEnKeymap.standard, 'a').first, '@');
    });

    test('usEnglish collections are unmodifiable', () {
      final english = KeyboardLanguage.usEnglish;
      final rows = english.letters!.rows;
      final alternateKey = rows
          .expand((row) => row)
          .firstWhere((key) => key.alternates.isNotEmpty);

      expect(() => rows.add(const []), throwsUnsupportedError);
      expect(
        () => rows.first.add(const LetterKey('x')),
        throwsUnsupportedError,
      );
      expect(() => alternateKey.alternates.add('x'), throwsUnsupportedError);
      expect(
        () => english.locales.add('x'),
        throwsUnsupportedError,
        reason: 'the shared statics are immutable too',
      );
    });
  });

  group('KeyboardLanguageRegistry', () {
    test('holds the languages in order and defaults to US English', () {
      final registry = KeyboardLanguageRegistry(testLanguages);
      expect(registry.languages, testLanguages);
      expect(registry.languages, isNot(same(testLanguages)));
      expect(registry.fallback, same(KeyboardLanguage.usEnglish));
      expect(
        () => registry.languages.add(KeyboardLanguage.usEnglish),
        throwsUnsupportedError,
        reason: 'the registry is immutable',
      );
    });

    test('takes a fallback of its own', () {
      const custom = KeyboardLanguage(id: 'xx', name: 'Custom');
      final registry = KeyboardLanguageRegistry(
        testLanguages,
        fallback: custom,
      );
      expect(registry.fallback, custom);
    });

    test(
      'a later language replaces an earlier one of the same id in place',
      () {
        const first = KeyboardLanguage(id: 'fr', name: 'French');
        const other = KeyboardLanguage(id: 'de', name: 'German');
        const replacement = KeyboardLanguage(id: 'fr', name: 'Custom French');
        final registry = KeyboardLanguageRegistry([first, other, replacement]);
        expect(registry.languages, [replacement, other]);
        expect(registry.byId('fr'), replacement);
      },
    );

    test('byId takes a nullable id', () {
      final registry = KeyboardLanguageRegistry(testLanguages);
      expect(registry.byId(null), isNull);
      expect(registry.byId('fr')?.name, 'French');
      expect(registry.byId('xx'), isNull);
    });

    test('match returns null on a miss', () {
      final registry = KeyboardLanguageRegistry(testLanguages);
      expect(registry.match(const [Locale('xx', 'YY')]), isNull);
      expect(registry.match(const []), isNull);
    });

    test('resolve falls back to the fallback, or US English', () {
      final registry = KeyboardLanguageRegistry(testLanguages);
      expect(registry.resolve(const [Locale('xx')]), same(registry.fallback));
      expect(registry.resolve(const [Locale('xx')]).id, 'en');
      expect(
        KeyboardLanguageRegistry(const []).resolve(const [Locale('xx')]).id,
        'en',
      );
      const custom = KeyboardLanguage(id: 'xx', name: 'Custom');
      final withFallback = KeyboardLanguageRegistry(const [], fallback: custom);
      expect(withFallback.resolve(const [Locale('fr')]), custom);
    });

    test('tries the preferred locales in order', () {
      final registry = KeyboardLanguageRegistry([
        testLanguages.firstWhere((l) => l.id == 'es'),
        testLanguages.firstWhere((l) => l.id == 'fr'),
      ]);
      expect(registry.match(const [Locale('fr'), Locale('es')])?.id, 'fr');
      expect(registry.match(const [Locale('es'), Locale('fr')])?.id, 'es');
      expect(
        registry.match(const [Locale('xx'), Locale('fr')])?.id,
        'fr',
        reason: 'an unmatched first locale falls through to the next',
      );
    });

    test('matches a language by language, region or script', () {
      final registry = KeyboardLanguageRegistry(testLanguages);
      expect(registry.match(const [Locale('fr', 'CA')])?.id, 'fr');
      expect(registry.match(const [Locale('fr')])?.id, 'fr');
      expect(registry.match(const [Locale('en', 'GB')])?.id, 'en');
    });

    test('an exact tag wins over country, script and language', () {
      const plain = KeyboardLanguage(id: 'zh', name: 'Chinese');
      const script = KeyboardLanguage(
        id: 'zh-hans',
        name: 'Chinese (Simplified)',
        locales: ['zh-Hans'],
      );
      const country = KeyboardLanguage(
        id: 'zh-cn',
        name: 'Chinese (China)',
        locales: ['zh-CN'],
      );
      const exact = KeyboardLanguage(
        id: 'zh-hans-cn',
        name: 'Chinese (Simplified, China)',
        locales: ['zh-Hans-CN'],
      );
      final registry = KeyboardLanguageRegistry([
        plain,
        script,
        country,
        exact,
      ]);
      expect(
        registry.match(const [
          Locale.fromSubtags(
            languageCode: 'zh',
            scriptCode: 'Hans',
            countryCode: 'CN',
          ),
        ]),
        exact,
      );
      expect(
        registry.match(const [
          Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hans'),
        ]),
        script,
      );
      expect(registry.match(const [Locale('zh', 'CN')]), country);
      expect(registry.match(const [Locale('zh')]), plain);
    });

    test('script is tried before country', () {
      const script = KeyboardLanguage(
        id: 'zh-hans',
        name: 'Chinese (Simplified)',
        locales: ['zh-Hans'],
      );
      const country = KeyboardLanguage(
        id: 'zh-cn',
        name: 'Chinese (China)',
        locales: ['zh-CN'],
      );
      final registry = KeyboardLanguageRegistry([country, script]);
      expect(
        registry.match(const [
          Locale.fromSubtags(
            languageCode: 'zh',
            scriptCode: 'Hans',
            countryCode: 'CN',
          ),
        ]),
        script,
      );
    });

    test('a bare locale prefers an exact bare registration', () {
      const region = KeyboardLanguage(
        id: 'fr-ca',
        name: 'French (Canada)',
        locales: ['fr-CA'],
      );
      const bare = KeyboardLanguage(id: 'fr', name: 'French', locales: ['fr']);
      final registry = KeyboardLanguageRegistry([region, bare]);
      expect(registry.match(const [Locale('fr')]), bare);
      expect(registry.match(const [Locale('fr', 'CA')]), region);
    });

    test('tags match case-insensitively with - and _ alike', () {
      const language = KeyboardLanguage(
        id: 'french',
        name: 'French',
        locales: ['FR_ca'],
      );
      final registry = KeyboardLanguageRegistry([language]);
      expect(registry.match(const [Locale('fr', 'CA')]), language);
      expect(registry.match(const [Locale('FR', 'ca')]), language);
    });

    test('a second layout answers to the tags of its language', () {
      const bepo = KeyboardLanguage(
        id: 'fr-bepo',
        name: 'French (BÉPO)',
        locales: ['fr'],
      );
      final registry = KeyboardLanguageRegistry([bepo]);
      expect(registry.match(const [Locale('fr')]), bepo);
      expect(registry.match(const [Locale('fr', 'CA')]), bepo);
    });

    test('a tag with a script answers only a locale of that script', () {
      const aksara = KeyboardLanguage(id: 'jv-Java', name: 'Javanese (Aksara)');
      const indonesian = KeyboardLanguage(id: 'id', name: 'Indonesian');
      final registry = KeyboardLanguageRegistry([aksara, indonesian]);
      const id = Locale('id', 'ID');
      Locale javanese([String? script, String? country]) => Locale.fromSubtags(
        languageCode: 'jv',
        scriptCode: script,
        countryCode: country,
      );
      expect(registry.match([javanese('Java', 'ID'), id]), aksara);
      expect(registry.match([javanese('Latn', 'ID'), id]), indonesian);
      expect(registry.match([javanese(null, 'ID'), id]), indonesian);
      expect(registry.match([javanese(), id]), indonesian);
    });

    test('a tag with a script and a country answers for the country', () {
      const taiwan = KeyboardLanguage(id: 'zh-Hant-TW', name: 'Chinese (TW)');
      final registry = KeyboardLanguageRegistry([taiwan]);
      expect(registry.match(const [Locale('zh', 'TW')]), taiwan);
      expect(registry.match(const [Locale('zh', 'CN')]), isNull);
      expect(
        registry.match(const [
          Locale.fromSubtags(
            languageCode: 'zh',
            scriptCode: 'Hans',
            countryCode: 'TW',
          ),
        ]),
        isNull,
      );
    });

    test('the plain language comes before a variant of another country', () {
      const brazilian = KeyboardLanguage(id: 'pt-BR', name: 'Portuguese (BR)');
      const plain = KeyboardLanguage(id: 'pt', name: 'Portuguese');
      const portugal = [Locale('pt', 'PT')];
      expect(
        KeyboardLanguageRegistry([brazilian, plain]).match(portugal),
        plain,
      );
      expect(KeyboardLanguageRegistry([brazilian]).match(portugal), brazilian);
    });

    test('registries with the same languages are equal', () {
      const french = KeyboardLanguage(id: 'fr', name: 'French');
      const german = KeyboardLanguage(id: 'de', name: 'German');
      final registry = KeyboardLanguageRegistry(const [french, german]);
      expect(registry, KeyboardLanguageRegistry(const [french, german]));
      expect(
        registry.hashCode,
        KeyboardLanguageRegistry(const [french, german]).hashCode,
      );
      expect(registry, isNot(KeyboardLanguageRegistry(const [german, french])));
      expect(
        registry,
        isNot(
          KeyboardLanguageRegistry(const [french, german], fallback: german),
        ),
      );
    });

    test('the letters are built once', () {
      final english = KeyboardLanguage.usEnglish;
      expect(english.resolvedTextKeymap, same(english.resolvedTextKeymap));
    });

    test('the first registered language wins a tie', () {
      const first = KeyboardLanguage(id: 'a', name: 'A', locales: ['fr']);
      const second = KeyboardLanguage(id: 'b', name: 'B', locales: ['fr']);
      expect(
        KeyboardLanguageRegistry([first, second]).match(const [Locale('fr')]),
        first,
      );
      expect(
        KeyboardLanguageRegistry([second, first]).match(const [Locale('fr')]),
        second,
      );
    });

    test('an empty locales list matches the id', () {
      const language = KeyboardLanguage(id: 'fr_CA', name: 'French (Canada)');
      final registry = KeyboardLanguageRegistry([language]);
      expect(registry.match(const [Locale('fr', 'CA')]), language);
    });
  });

  group('DefaultKeymapResolver with a language', () {
    final french = testLanguages.firstWhere((language) => language.id == 'fr');
    const resolver = DefaultKeymapResolver();

    test("the language's letters keymap serves ordinary text", () {
      expect(
        resolver(
          KeymapRequest(configuration: configuration(), language: french),
        ),
        french.resolvedTextKeymap,
      );
      expect(
        resolver(
          KeymapRequest(
            configuration: configuration(inputType: TextInputType.multiline),
            language: french,
          ),
        ),
        french.resolvedTextKeymap,
      );
    });

    test('an explicit text slot wins over the language', () {
      final slotted = DefaultKeymapResolver(
        text: UsEnKeymap.build(hasEmojiKey: true),
      );
      expect(
        slotted(
          KeymapRequest(configuration: configuration(), language: french),
        ),
        UsEnKeymap.build(hasEmojiKey: true),
      );
    });

    test('email, URL and password layouts are unchanged by language', () {
      expect(
        resolver(
          KeymapRequest(
            configuration: configuration(inputType: TextInputType.emailAddress),
            language: french,
          ),
        ),
        EmailKeymap.standard,
      );
      expect(
        resolver(
          KeymapRequest(
            configuration: configuration(inputType: TextInputType.url),
            language: french,
          ),
        ),
        UrlKeymap.standard,
      );
      expect(
        resolver(
          KeymapRequest(
            configuration: configuration(obscureText: true),
            language: french,
          ),
        ),
        PasswordKeymap.standard,
      );
    });

    test('web search keeps the URL layout for a Latin alphabet', () {
      expect(
        resolver(
          KeymapRequest(
            configuration: configuration(inputType: TextInputType.webSearch),
            language: KeyboardLanguage.usEnglish,
          ),
        ),
        UrlKeymap.standard,
      );
    });

    test('web search uses the text layout without Latin letters', () {
      final korean = KeyboardLanguage(
        id: 'ko',
        name: 'Korean',
        alphabet: 'ㄱㄴㄷㄹㅁㅂ',
        textKeymap: UsEnKeymap.build(hasEmojiKey: true),
      );
      expect(
        resolver(
          KeymapRequest(
            configuration: configuration(inputType: TextInputType.webSearch),
            language: korean,
          ),
        ),
        korean.resolvedTextKeymap,
      );
    });

    test('a URL field keeps the URL layout without Latin letters', () {
      final korean = KeyboardLanguage(
        id: 'ko',
        name: 'Korean',
        alphabet: 'ㄱㄴㄷㄹㅁㅂ',
        textKeymap: UsEnKeymap.build(hasEmojiKey: true),
      );
      expect(
        resolver(
          KeymapRequest(
            configuration: configuration(inputType: TextInputType.url),
            language: korean,
          ),
        ),
        UrlKeymap.standard,
      );
    });

    test('a host URL slot still wins for web search', () {
      final custom = UrlKeymap.from(UsEnKeymap.build(hasEmojiKey: true));
      final slotted = DefaultKeymapResolver(url: custom);
      final korean = KeyboardLanguage(
        id: 'ko',
        name: 'Korean',
        alphabet: 'ㄱㄴㄷㄹㅁㅂ',
        textKeymap: UsEnKeymap.build(hasEmojiKey: true),
      );
      expect(
        slotted(
          KeymapRequest(
            configuration: configuration(inputType: TextInputType.webSearch),
            language: korean,
          ),
        ),
        custom,
      );
    });

    test('a language with no keymap keeps the US letters keymap', () {
      const bare = KeyboardLanguage(id: 'xx', name: 'Bare');
      expect(
        resolver(KeymapRequest(configuration: configuration(), language: bare)),
        UsEnKeymap.standard,
      );
    });

    test("the language's digit pad serves numeric codes under the slot", () {
      final custom = KeyboardLanguage(
        id: 'xx',
        name: 'Custom',
        digitPadKeymap: NumericKeymap.standard,
      );

      // Plain unsigned numbers take the language digit pad (the slot
      // is unset, so normally they would get the decimal pad).
      expect(
        resolver(
          KeymapRequest(
            configuration: configuration(inputType: TextInputType.number),
            language: custom,
          ),
        ),
        NumericKeymap.standard,
      );
      expect(
        resolver(
          KeymapRequest(
            configuration: configuration(
              inputType: TextInputType.number,
              hints: [AutofillHints.oneTimeCode],
            ),
            language: custom,
          ),
        ),
        NumericKeymap.standard,
      );

      // An explicit digitPad slot wins over the language.
      final slotted = DefaultKeymapResolver(digitPad: DigitPadKeymap.standard);
      expect(
        slotted(
          KeymapRequest(
            configuration: configuration(inputType: TextInputType.number),
            language: custom,
          ),
        ),
        DigitPadKeymap.standard,
      );
    });
  });

  group('KeyboardStrings', () {
    test('defaults to English and overrides per word', () {
      expect(const KeyboardStrings().clipboard, 'Clipboard');
      expect(const KeyboardStrings(clipboard: 'X').clipboard, 'X');
      expect(
        const KeyboardStrings(clipboard: 'X').menu,
        'Menu',
        reason: 'untouched words stay English',
      );
      expect(KeyboardStrings.english, const KeyboardStrings());
    });
  });
}
