import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show Locale;
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';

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
  });

  group('KeyboardLanguage.builtIns', () {
    test('US English comes first, with a keymap for every language', () {
      expect(KeyboardLanguage.builtIns.map((language) => language.id), [
        'en',
        'id',
        'es',
        'fr',
        'de',
        'pt',
        'ar',
        'ko',
      ]);
      expect(KeyboardLanguage.builtIns.first, same(KeyboardLanguage.usEnglish));
      for (final language in KeyboardLanguage.builtIns) {
        expect(
          language.resolvedTextKeymap,
          isNotNull,
          reason: '${language.id} has a letters keymap',
        );
        expect(
          language.resolvedTextKeymap!.validate,
          returnsNormally,
          reason: '${language.id} keymap validates',
        );
      }
    });

    test('Arabic reads right to left, the rest left to right', () {
      for (final language in KeyboardLanguage.builtIns) {
        expect(
          language.direction,
          language.id == 'ar' ? TextDirection.rtl : TextDirection.ltr,
          reason: language.id,
        );
      }
      expect(
        KeyboardLanguage.builtIns
            .firstWhere((language) => language.id == 'ar')
            .nativeName,
        'العربية',
      );
    });
  });

  group('KeyboardLanguageRegistry', () {
    test('holds the languages in order and defaults to US English', () {
      final registry = KeyboardLanguageRegistry(KeyboardLanguage.builtIns);
      expect(registry.languages, KeyboardLanguage.builtIns);
      expect(registry.languages, isNot(same(KeyboardLanguage.builtIns)));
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
        KeyboardLanguage.builtIns,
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
      final registry = KeyboardLanguageRegistry(KeyboardLanguage.builtIns);
      expect(registry.byId(null), isNull);
      expect(registry.byId('fr')?.name, 'French');
      expect(registry.byId('xx'), isNull);
    });

    test('match returns null on a miss', () {
      final registry = KeyboardLanguageRegistry(KeyboardLanguage.builtIns);
      expect(registry.match(const [Locale('xx', 'YY')]), isNull);
      expect(registry.match(const []), isNull);
    });

    test('resolve falls back to the fallback, or US English', () {
      final registry = KeyboardLanguageRegistry(KeyboardLanguage.builtIns);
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
        KeyboardLanguage.builtIns.firstWhere((l) => l.id == 'es'),
        KeyboardLanguage.builtIns.firstWhere((l) => l.id == 'fr'),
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
      final registry = KeyboardLanguageRegistry(KeyboardLanguage.builtIns);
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

    test('country is tried before script', () {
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
      final registry = KeyboardLanguageRegistry([script, country]);
      expect(
        registry.match(const [
          Locale.fromSubtags(
            languageCode: 'zh',
            scriptCode: 'Hans',
            countryCode: 'CN',
          ),
        ]),
        country,
      );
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

    test('a variant tag matches its bare language', () {
      const bepo = KeyboardLanguage(
        id: 'fr-bepo',
        name: 'French (BÉPO)',
        locales: ['fr-bepo'],
      );
      final registry = KeyboardLanguageRegistry([bepo]);
      expect(registry.match(const [Locale('fr')]), bepo);
      expect(registry.match(const [Locale('fr', 'CA')]), bepo);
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

  group('built-in language keymaps', () {
    test('French is AZERTY with accents on long press', () {
      final keymap = FrenchKeymap.standard;
      expect(labelAt(keymap, 'auto:0:0'), 'a');
      expect(labelAt(keymap, 'auto:0:1'), 'z');
      // The home row's leading gap takes the first slot.
      expect(labelAt(keymap, 'auto:1:1'), 'q');
      expect(alternatesOf(keymap, 'e'), containsAll(['é', 'è', 'ê', 'ë']));
      expect(alternatesOf(keymap, 'a'), contains('à'));
      // AZERTY's bottom row ends on the apostrophe key, after n.
      expect(typesChar(keymap, "'"), isTrue);
      expect(labelAt(keymap, 'auto:2:7'), "'");
      // The top row keeps its digit hints ahead of the accents.
      expect(alternatesOf(keymap, 'e').first, '3');
    });

    test('German is QWERTZ with ü, ö, ä and ß keys', () {
      final keymap = GermanKeymap.standard;
      expect(labelAt(keymap, 'auto:0:0'), 'q');
      expect(labelAt(keymap, 'auto:0:5'), 'z');
      expect(typesChar(keymap, 'ü'), isTrue);
      expect(typesChar(keymap, 'ö'), isTrue);
      expect(typesChar(keymap, 'ä'), isTrue);
      expect(typesChar(keymap, 'ß'), isTrue);
      expect(alternatesOf(keymap, 'u'), contains('ü'));
    });

    test('Spanish and Portuguese add ñ and ç home-row keys', () {
      expect(typesChar(SpanishKeymap.standard, 'ñ'), isTrue);
      expect(alternatesOf(SpanishKeymap.standard, 'a'), contains('á'));
      expect(typesChar(PortugueseKeymap.standard, 'ç'), isTrue);
      expect(alternatesOf(PortugueseKeymap.standard, 'a'), contains('ã'));
      expect(alternatesOf(PortugueseKeymap.standard, 'o'), contains('õ'));
    });

    test('Korean lays jamo out in two-set positions, doubled on Shift', () {
      final keymap = KoreanKeymap.standard;
      expect(labelAt(keymap, 'auto:0:0'), 'ㅂ');
      // Leading gap, then ㅁ: the home row starts at the second slot.
      expect(labelAt(keymap, 'auto:1:1'), 'ㅁ');
      expect(typesChar(keymap, 'ㅎ'), isTrue);
      final shifted = keymap
          .layer('default')!
          .bindings['auto:0:0']!
          .resolveTapAction(isShifted: true);
      expect(shifted, const KeyboardAction.character('ㅃ'));
      // Shift stays: it is how the double jamo are typed.
      expect(
        keymap
            .layer('default')!
            .bindings
            .values
            .any((binding) => binding.action is ShiftAction),
        isTrue,
      );
      // The vowel keys double too, and the top row keeps digit hints.
      expect(alternatesOf(keymap, 'ㅂ'), contains('1'));
    });

    test('Indonesian keeps QWERTY positions with loanword accents', () {
      final keymap = IndonesianKeymap.standard;
      expect(labelAt(keymap, 'auto:0:0'), 'q');
      expect(alternatesOf(keymap, 'e'), containsAll(['é', 'è']));
    });

    test('Arabic lays its letters out in visual order', () {
      final keymap = ArabicKeymap.standard;
      expect(labelAt(keymap, 'auto:0:0'), 'ض');
      // Leading gap, then ش س ي ب ل ا: alif is sixth.
      expect(labelAt(keymap, 'auto:1:6'), 'ا');
      // The standard rows end the home row on ط and the bottom row
      // on ذ … د, with no Shift key before them: Arabic has no case.
      expect(labelAt(keymap, 'auto:1:11'), 'ط');
      expect(labelAt(keymap, 'auto:2:0'), 'ذ');
      expect(labelAt(keymap, 'auto:2:9'), 'د');
      expect(
        keymap
            .layer('default')!
            .bindings
            .values
            .any((binding) => binding.action is ShiftAction),
        isFalse,
      );
      expect(typesChar(keymap, 'ة'), isTrue);
      expect(alternatesOf(keymap, 'ا'), containsAll(['أ', 'إ', 'آ']));
      expect(alternatesOf(keymap, 'ي'), containsAll(['ئ', 'ى']));
      // No Western digit alternates (or corner hints) on the top row.
      expect(alternatesOf(keymap, 'ض'), isEmpty);
      // The symbols layer is the US English one.
      expect(
        keymap.layer('symbols'),
        same(UsEnKeymap.standard.layer('symbols')),
      );
    });
  });

  group('DefaultKeymapResolver with a language', () {
    final french = KeyboardLanguage.builtIns.firstWhere(
      (language) => language.id == 'fr',
    );

    test("the language's letters keymap serves ordinary text", () {
      final resolver = DefaultKeymapResolver(language: french);
      expect(resolver(configuration()), FrenchKeymap.standard);
      expect(
        resolver(configuration(inputType: TextInputType.multiline)),
        FrenchKeymap.standard,
      );
    });

    test('an explicit text slot wins over the language', () {
      final resolver = DefaultKeymapResolver(
        text: UsEnKeymap.build(hasEmojiKey: true),
        language: french,
      );
      expect(resolver(configuration()), UsEnKeymap.build(hasEmojiKey: true));
    });

    test('email, URL and password layouts are unchanged by language', () {
      final resolver = DefaultKeymapResolver(language: french);
      expect(
        resolver(configuration(inputType: TextInputType.emailAddress)),
        EmailKeymap.standard,
      );
      expect(
        resolver(configuration(inputType: TextInputType.url)),
        UrlKeymap.standard,
      );
      expect(
        resolver(configuration(obscureText: true)),
        PasswordKeymap.standard,
      );
    });

    test('no language keeps the US letters keymap', () {
      const resolver = DefaultKeymapResolver();
      expect(resolver(configuration()), UsEnKeymap.standard);
    });

    testWidgets('system language follows the system locale', (tester) async {
      tester.platformDispatcher.localeTestValue = const Locale('fr', 'CA');
      addTearDown(tester.platformDispatcher.clearLocaleTestValue);

      final resolver = DefaultKeymapResolver(
        languages: KeyboardLanguageRegistry(KeyboardLanguage.builtIns),
        useSystemLanguage: true,
      );
      expect(resolver(configuration()), FrenchKeymap.standard);
    });

    testWidgets('an explicit language beats the system language', (
      tester,
    ) async {
      tester.platformDispatcher.localeTestValue = const Locale('fr');
      addTearDown(tester.platformDispatcher.clearLocaleTestValue);

      final spanish = KeyboardLanguage.builtIns.firstWhere(
        (language) => language.id == 'es',
      );
      final resolver = DefaultKeymapResolver(
        languages: KeyboardLanguageRegistry(KeyboardLanguage.builtIns),
        useSystemLanguage: true,
        language: spanish,
      );
      expect(resolver(configuration()), SpanishKeymap.standard);
    });

    test("the language's digit pad serves numeric codes under the slot", () {
      final custom = KeyboardLanguage(
        id: 'xx',
        name: 'Custom',
        digitPadKeymap: NumericKeymap.standard,
      );
      final resolver = DefaultKeymapResolver(language: custom);

      // Plain unsigned numbers take the language digit pad (the slot
      // is unset, so normally they would get the decimal pad).
      expect(
        resolver(configuration(inputType: TextInputType.number)),
        NumericKeymap.standard,
      );
      expect(
        resolver(
          configuration(
            inputType: TextInputType.number,
            hints: [AutofillHints.oneTimeCode],
          ),
        ),
        NumericKeymap.standard,
      );

      // An explicit digitPad slot wins over the language.
      final slotted = DefaultKeymapResolver(
        digitPad: DigitPadKeymap.standard,
        language: custom,
      );
      expect(
        slotted(configuration(inputType: TextInputType.number)),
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

    test('built-in languages carry their strings', () {
      String field(String id, String Function(KeyboardStrings) pick) => pick(
        KeyboardLanguage.builtIns
            .firstWhere((language) => language.id == id)
            .strings!,
      );
      expect(field('fr', (s) => s.clipboard), 'Presse-papiers');
      expect(field('es', (s) => s.clipboard), 'Portapapeles');
      expect(field('de', (s) => s.clipboard), 'Zwischenablage');
      expect(field('pt', (s) => s.clipboard), 'Área de transferência');
      expect(field('id', (s) => s.clipboard), 'Papan klip');
      expect(field('ar', (s) => s.clipboard), 'الحافظة');
      expect(field('ar', (s) => s.languages), 'اللغات');
      expect(field('ko', (s) => s.clipboard), '클립보드');
      expect(field('ko', (s) => s.languages), '언어');
      expect(field('fr', (s) => s.tested), 'testé');
      expect(field('fr', (s) => s.selectGroup), 'Sélectionner le groupe');
      expect(field('es', (s) => s.warning), 'advertencia');
      expect(field('de', (s) => s.muted), 'abgedunkelt');
    });
  });
}
