import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show Align, Alignment, Locale;
import 'package:material_ui/material_ui.dart' show MaterialApp, Scaffold;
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
String? labelAt(KeyboardKeymap keymap, String slot) =>
    keymap.layers['default']!.bindings[KeyId(slot)]?.label;

/// Whether [keymap]'s default layer types [char] somewhere.
bool typesChar(KeyboardKeymap keymap, String char) =>
    keymap.layers['default']!.bindings.values.any(
      (binding) =>
          binding.action is CharacterAction &&
          (binding.action as CharacterAction).value == char,
    );

/// The alternates of the key typing [char] in [keymap]'s default layer.
List<String?> alternatesOf(KeyboardKeymap keymap, String char) {
  final binding = keymap.layers['default']!.bindings.values.firstWhere(
    (binding) =>
        binding.action is CharacterAction &&
        (binding.action as CharacterAction).value == char,
  );
  return [for (final alternate in binding.alternates) alternate.label];
}

void main() {
  group('KeyboardLanguages.builtIns', () {
    test('the built-in languages follow US English, with keymaps', () {
      expect(KeyboardLanguages.builtIns.map((language) => language.id), [
        'en',
        'id',
        'es',
        'fr',
        'de',
        'pt',
        'ar',
        'ko',
      ]);
      for (final language in KeyboardLanguages.builtIns) {
        expect(
          language.textKeymap,
          isNotNull,
          reason: '${language.id} has a letters keymap',
        );
        expect(
          language.textKeymap!.validate,
          returnsNormally,
          reason: '${language.id} keymap validates',
        );
      }
    });

    test('Arabic reads right to left, the rest left to right', () {
      for (final language in KeyboardLanguages.builtIns) {
        expect(
          language.direction,
          language.id == 'ar' ? TextDirection.rtl : TextDirection.ltr,
          reason: language.id,
        );
      }
      expect(
        KeyboardLanguages.builtIns
            .firstWhere((language) => language.id == 'ar')
            .nativeName,
        'العربية',
      );
    });
  });

  group('KeyboardLanguageRegistry', () {
    test('starts from the built-ins and finds by id', () {
      final registry = KeyboardLanguageRegistry();
      expect(registry.languages, KeyboardLanguages.builtIns);
      expect(registry.byId('fr')?.name, 'French');
      expect(registry.byId('xx'), isNull);
    });

    test('register replaces by id in place and appends new ids', () {
      final registry = KeyboardLanguageRegistry();
      const custom = KeyboardLanguage(id: 'fr', name: 'Custom French');
      registry.register(custom);
      expect(registry.byId('fr'), custom);
      expect(registry.languages[3], custom, reason: 'replaced in place');

      const klingon = KeyboardLanguage(id: 'tlh', name: 'Klingon');
      registry.register(klingon);
      expect(registry.languages.last, klingon);
      expect(registry.languages, hasLength(9));
    });
  });

  group('built-in language keymaps', () {
    test('French is AZERTY with accents on long press', () {
      final keymap = FrenchKeymap.defaultKeymap;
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
      final keymap = GermanKeymap.defaultKeymap;
      expect(labelAt(keymap, 'auto:0:0'), 'q');
      expect(labelAt(keymap, 'auto:0:5'), 'z');
      expect(typesChar(keymap, 'ü'), isTrue);
      expect(typesChar(keymap, 'ö'), isTrue);
      expect(typesChar(keymap, 'ä'), isTrue);
      expect(typesChar(keymap, 'ß'), isTrue);
      expect(alternatesOf(keymap, 'u'), contains('ü'));
    });

    test('Spanish and Portuguese add ñ and ç home-row keys', () {
      expect(typesChar(SpanishKeymap.defaultKeymap, 'ñ'), isTrue);
      expect(alternatesOf(SpanishKeymap.defaultKeymap, 'a'), contains('á'));
      expect(typesChar(PortugueseKeymap.defaultKeymap, 'ç'), isTrue);
      expect(alternatesOf(PortugueseKeymap.defaultKeymap, 'a'), contains('ã'));
      expect(alternatesOf(PortugueseKeymap.defaultKeymap, 'o'), contains('õ'));
    });

    test('Korean lays jamo out in two-set positions, doubled on Shift', () {
      final keymap = KoreanKeymap.defaultKeymap;
      expect(labelAt(keymap, 'auto:0:0'), 'ㅂ');
      // Leading gap, then ㅁ: the home row starts at the second slot.
      expect(labelAt(keymap, 'auto:1:1'), 'ㅁ');
      expect(typesChar(keymap, 'ㅎ'), isTrue);
      final shifted = keymap
          .layers['default']!
          .bindings[const KeyId('auto:0:0')]!
          .resolveTapAction(isShifted: true);
      expect(shifted, const KeyboardAction.character('ㅃ'));
      // Shift stays: it is how the double jamo are typed.
      expect(
        keymap.layers['default']!.bindings.values.any(
          (binding) => binding.action is ShiftAction,
        ),
        isTrue,
      );
      // The vowel keys double too, and the top row keeps digit hints.
      expect(alternatesOf(keymap, 'ㅂ'), contains('1'));
    });

    test('Indonesian keeps QWERTY positions with loanword accents', () {
      final keymap = IndonesianKeymap.defaultKeymap;
      expect(labelAt(keymap, 'auto:0:0'), 'q');
      expect(alternatesOf(keymap, 'e'), containsAll(['é', 'è']));
    });

    test('Arabic lays its letters out in visual order', () {
      final keymap = ArabicKeymap.defaultKeymap;
      expect(labelAt(keymap, 'auto:0:0'), 'ض');
      // Leading gap, then ش س ي ب ل ا: alif is sixth.
      expect(labelAt(keymap, 'auto:1:6'), 'ا');
      // The standard rows end the home row on ط and the bottom row
      // on ذ … د, with no Shift key before them: Arabic has no case.
      expect(labelAt(keymap, 'auto:1:11'), 'ط');
      expect(labelAt(keymap, 'auto:2:0'), 'ذ');
      expect(labelAt(keymap, 'auto:2:9'), 'د');
      expect(
        keymap.layers['default']!.bindings.values.any(
          (binding) => binding.action is ShiftAction,
        ),
        isFalse,
      );
      expect(typesChar(keymap, 'ة'), isTrue);
      expect(alternatesOf(keymap, 'ا'), containsAll(['أ', 'إ', 'آ']));
      expect(alternatesOf(keymap, 'ي'), containsAll(['ئ', 'ى']));
      // No Western digit alternates (or corner hints) on the top row.
      expect(alternatesOf(keymap, 'ض'), isEmpty);
      // The symbols layer is the US English one.
      expect(
        keymap.layers['symbols'],
        same(UsEnKeymap.defaultKeymap.layers['symbols']),
      );
    });
  });

  group('KeyboardLanguageRegistry.resolve', () {
    test('matches by language, falling back through en', () {
      final registry = KeyboardLanguageRegistry();
      expect(registry.resolve(const Locale('fr', 'CA'))?.id, 'fr');
      expect(registry.resolve(const Locale('fr'))?.id, 'fr');
      expect(registry.resolve(const Locale('en', 'GB'))?.id, 'en');
      expect(registry.resolve(const Locale('xx', 'YY'))?.id, 'en');
      expect(registry.resolve(const Locale('xx'), fallbackId: 'pt')?.id, 'pt');
    });

    test('an exact scripted id wins over the bare language', () {
      final registry = KeyboardLanguageRegistry([
        const KeyboardLanguage(id: 'zh', name: 'Chinese'),
        const KeyboardLanguage(id: 'zh_Hans', name: 'Chinese (Simplified)'),
      ]);
      expect(
        registry
            .resolve(
              const Locale.fromSubtags(
                languageCode: 'zh',
                scriptCode: 'Hans',
                countryCode: 'CN',
              ),
            )
            ?.id,
        'zh_Hans',
      );
      expect(registry.resolve(const Locale('zh', 'TW'))?.id, 'zh');
    });

    test('an empty registry resolves to null', () {
      final registry = KeyboardLanguageRegistry(const []);
      expect(registry.resolve(const Locale('fr')), isNull);
    });
  });

  group('DefaultKeymapResolver with a language', () {
    final french = KeyboardLanguages.builtIns.firstWhere(
      (language) => language.id == 'fr',
    );

    test("the language's letters keymap serves ordinary text", () {
      final resolver = DefaultKeymapResolver(language: french);
      expect(resolver(configuration()), FrenchKeymap.defaultKeymap);
      expect(
        resolver(configuration(inputType: TextInputType.multiline)),
        FrenchKeymap.defaultKeymap,
      );
    });

    test('an explicit text slot wins over the language', () {
      final resolver = DefaultKeymapResolver(
        text: UsEnKeymap.withoutEmojiKey,
        language: french,
      );
      expect(resolver(configuration()), UsEnKeymap.withoutEmojiKey);
    });

    test('email, URL and password layouts are unchanged by language', () {
      final resolver = DefaultKeymapResolver(language: french);
      expect(
        resolver(configuration(inputType: TextInputType.emailAddress)),
        EmailKeymap.defaultKeymap,
      );
      expect(
        resolver(configuration(inputType: TextInputType.url)),
        UrlKeymap.defaultKeymap,
      );
      expect(
        resolver(configuration(obscureText: true)),
        PasswordKeymap.defaultKeymap,
      );
    });

    test('no language keeps the US letters keymap', () {
      const resolver = DefaultKeymapResolver();
      expect(resolver(configuration()), UsEnKeymap.defaultKeymap);
    });

    testWidgets('automatic follows the system locale', (tester) async {
      tester.platformDispatcher.localeTestValue = const Locale('fr', 'CA');
      addTearDown(tester.platformDispatcher.clearLocaleTestValue);

      final resolver = DefaultKeymapResolver(
        languages: KeyboardLanguageRegistry(),
        automaticLanguage: true,
      );
      expect(resolver(configuration()), FrenchKeymap.defaultKeymap);
    });

    testWidgets('an explicit language beats automatic', (tester) async {
      tester.platformDispatcher.localeTestValue = const Locale('fr');
      addTearDown(tester.platformDispatcher.clearLocaleTestValue);

      final spanish = KeyboardLanguages.builtIns.firstWhere(
        (language) => language.id == 'es',
      );
      final resolver = DefaultKeymapResolver(
        languages: KeyboardLanguageRegistry(),
        automaticLanguage: true,
        language: spanish,
      );
      expect(resolver(configuration()), SpanishKeymap.defaultKeymap);
    });

    test("the language's digit pad serves numeric codes under the slot", () {
      final custom = KeyboardLanguage(
        id: 'xx',
        name: 'Custom',
        digitPadKeymap: NumericKeymap.defaultKeymap,
      );
      final resolver = DefaultKeymapResolver(language: custom);

      // Plain unsigned numbers take the language digit pad (the slot
      // is unset, so normally they would get the decimal pad).
      expect(
        resolver(configuration(inputType: TextInputType.number)),
        NumericKeymap.defaultKeymap,
      );
      expect(
        resolver(
          configuration(
            inputType: TextInputType.number,
            hints: [AutofillHints.oneTimeCode],
          ),
        ),
        NumericKeymap.defaultKeymap,
      );

      // An explicit digitPad slot wins over the language.
      final slotted = DefaultKeymapResolver(
        digitPad: DigitPadKeymap.defaultKeymap,
        language: custom,
      );
      expect(
        slotted(configuration(inputType: TextInputType.number)),
        DigitPadKeymap.defaultKeymap,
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
        KeyboardLanguages.builtIns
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
    });

    testWidgets('panels speak the strings the keyboard was given', (
      tester,
    ) async {
      final controller = LayeredKeyboardController(
        keymap: UsEnKeymap.defaultKeymap,
      );
      addTearDown(controller.dispose);
      final french = KeyboardLanguages.builtIns.firstWhere(
        (language) => language.id == 'fr',
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Align(
              alignment: Alignment.bottomCenter,
              child: LayeredKeyboard(
                controller: controller,
                theme: KeyboardThemes.materialDark,
                strings: french.strings,
                feedback: KeyboardFeedback.none,
                panels: MenuPanel.panels(),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      controller.openPanel(MenuPanel.defaultPanelId);
      await tester.pumpAndSettle();

      expect(find.text('Presse-papiers'), findsOneWidget);
      expect(find.text('Annuler'), findsOneWidget);
      expect(find.text('Clipboard'), findsNothing);
    });
  });
}
