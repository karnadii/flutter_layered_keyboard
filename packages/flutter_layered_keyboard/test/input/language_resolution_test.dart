import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../language/test_languages.dart';
import 'input_harness.dart';

KeyboardStrings shownStrings(WidgetTester tester) => tester
    .widget<LayeredKeyboardScope>(find.byType(LayeredKeyboardScope))
    .strings;

/// A Material delegate that answers for every locale, so a test can show
/// the keyboard in a locale Flutter's own defaults do not cover.
class _AnyLocaleMaterialLocalizations
    extends LocalizationsDelegate<MaterialLocalizations> {
  const _AnyLocaleMaterialLocalizations();

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<MaterialLocalizations> load(Locale locale) =>
      DefaultMaterialLocalizations.load(const Locale('en'));

  @override
  bool shouldReload(_AnyLocaleMaterialLocalizations old) => false;
}

Widget localizedInputApp({
  required Locale locale,
  required Widget body,
  KeyboardLanguage? language,
  KeyboardLanguageRegistry? languages,
}) {
  return MaterialApp(
    builder: (context, child) => Localizations(
      locale: locale,
      delegates: const [
        _AnyLocaleMaterialLocalizations(),
        DefaultWidgetsLocalizations.delegate,
      ],
      child: LayeredKeyboardInput(
        language: language,
        languages: languages,
        child: child!,
      ),
    ),
    home: Scaffold(body: body),
  );
}

/// A language stage that records what the composer does to it.
final class _RecordingStage extends InputStage {
  _RecordingStage(this.id, this.log);

  final String id;
  final List<String> log;
  final List<TextTarget> finishedTargets = [];
  bool disposed = false;

  TextTarget? get finishedTarget =>
      finishedTargets.isEmpty ? null : finishedTargets.last;

  @override
  bool get isScriptComposition => true;

  @override
  bool handle(LayeredKeyboardEvent event, TextTarget target) => false;

  @override
  void finish(TextTarget target) {
    finishedTargets.add(target);
    log.add('finish:$id');
  }

  @override
  void reset() {}

  @override
  void dispose() {
    disposed = true;
    log.add('dispose:$id');
  }
}

void main() {
  group('KeymapResolver', () {
    testWidgets('a custom resolver receives the active language', (
      tester,
    ) async {
      final french = frenchTestLanguage;
      final received = <KeyboardLanguage>[];
      final keymap = UsEnKeymap.build(hasEmojiKey: true);

      await tester.pumpWidget(
        inputApp(
          language: french,
          resolveKeymap: (configuration, language) {
            received.add(language);
            return keymap;
          },
          body: const TextField(),
        ),
      );
      await focusField(tester);

      expect(received, isNotEmpty);
      expect(received.last, french);
      expect(shownKeymap(tester), keymap);
    });

    testWidgets('a field language reaches a custom resolver too', (
      tester,
    ) async {
      final french = frenchTestLanguage;
      final spanish = spanishTestLanguage;
      final received = <KeyboardLanguage>[];

      await tester.pumpWidget(
        inputApp(
          language: french,
          resolveKeymap: (configuration, language) {
            received.add(language);
            return UsEnKeymap.standard;
          },
          body: LayeredKeyboardInputOptions(
            language: spanish,
            child: const TextField(),
          ),
        ),
      );
      await focusField(tester);

      expect(received.last, spanish);
    });
  });

  group('device locales', () {
    testWidgets('a locale change updates language, keymap and words', (
      tester,
    ) async {
      tester.platformDispatcher.localesTestValue = const [Locale('fr')];
      addTearDown(tester.platformDispatcher.clearLocalesTestValue);
      final registry = KeyboardLanguageRegistry([
        frenchTestLanguage,
        spanishTestLanguage,
      ]);

      await tester.pumpWidget(
        inputApp(languages: registry, body: const TextField()),
      );
      await focusField(tester);

      final handle = LayeredKeyboardInput.of(
        tester.element(find.byType(TextField)),
      );
      expect(handle.language.value.id, 'fr');
      expect(shownKeymap(tester), frenchTestLanguage.resolvedTextKeymap);
      expect(shownStrings(tester), frenchTestLanguage.strings);

      tester.platformDispatcher.localesTestValue = const [Locale('es')];
      await tester.pumpAndSettle();

      expect(handle.language.value.id, 'es');
      expect(shownKeymap(tester), spanishTestLanguage.resolvedTextKeymap);
      expect(shownStrings(tester), spanishTestLanguage.strings);
    });

    testWidgets('a locale change finishes composition before swapping', (
      tester,
    ) async {
      tester.platformDispatcher.localesTestValue = const [Locale('fr')];
      addTearDown(tester.platformDispatcher.clearLocalesTestValue);
      final log = <String>[];
      final stages = <_RecordingStage>[];

      KeyboardLanguage language(String id, Keymap keymap) => KeyboardLanguage(
        id: id,
        name: id,
        locales: [id],
        textKeymap: keymap,
        createInputStages: () {
          final stage = _RecordingStage(id, log);
          stages.add(stage);
          return [stage];
        },
      );

      final registry = KeyboardLanguageRegistry([
        language('fr', frenchTestLanguage.resolvedTextKeymap!),
        language('es', spanishTestLanguage.resolvedTextKeymap!),
      ]);
      await tester.pumpWidget(
        inputApp(languages: registry, body: const TextField()),
      );
      await focusField(tester);
      expect(stages.map((stage) => stage.id), ['fr']);

      tester.platformDispatcher.localesTestValue = const [Locale('es')];
      await tester.pumpAndSettle();

      final frenchStage = stages.first;
      expect(frenchStage.finishedTarget, isNotNull);
      expect(frenchStage.disposed, isTrue);
      expect(log.indexOf('finish:fr'), lessThan(log.indexOf('dispose:fr')));
      expect(stages.map((stage) => stage.id), ['fr', 'es']);
      expect(shownKeymap(tester), spanishTestLanguage.resolvedTextKeymap);
    });
  });

  group('field switches', () {
    testWidgets('the outgoing language finishes on the field it typed into', (
      tester,
    ) async {
      final log = <String>[];
      final stages = <_RecordingStage>[];

      KeyboardLanguage language(String id) => KeyboardLanguage(
        id: id,
        name: id,
        locales: [id],
        textKeymap: UsEnKeymap.standard,
        createInputStages: () {
          final stage = _RecordingStage(id, log);
          stages.add(stage);
          return [stage];
        },
      );

      await tester.pumpWidget(
        inputApp(
          body: Column(
            children: [
              LayeredKeyboardInputOptions(
                language: language('fr'),
                child: const TextField(key: Key('a')),
              ),
              LayeredKeyboardInputOptions(
                language: language('es'),
                child: const TextField(key: Key('b')),
              ),
            ],
          ),
        ),
      );

      await focusField(tester, find.byKey(const Key('a')));
      final firstTarget = LayeredKeyboardInput.of(
        tester.element(find.byKey(const Key('a'))),
      ).textTarget.value;
      expect(firstTarget, isNotNull);
      expect(stages.map((stage) => stage.id), ['fr']);

      await focusField(tester, find.byKey(const Key('b')));

      final frenchStage = stages.firstWhere((stage) => stage.id == 'fr');
      expect(frenchStage.finishedTargets, isNotEmpty);
      expect(
        frenchStage.finishedTargets.every(
          (target) => identical(target, firstTarget),
        ),
        isTrue,
        reason: 'finished on the outgoing field, not the new one',
      );
      expect(frenchStage.disposed, isTrue);
      expect(stages.map((stage) => stage.id), ['fr', 'es']);
    });
  });

  group('keyboard strings', () {
    final registry = KeyboardLanguageRegistry(testLanguages);

    testWidgets('the app locale comes before the typing language', (
      tester,
    ) async {
      await tester.pumpWidget(
        localizedInputApp(
          locale: const Locale('es'),
          language: frenchTestLanguage,
          languages: registry,
          body: const TextField(),
        ),
      );
      await focusField(tester);

      expect(shownStrings(tester), spanishTestLanguage.strings);
    });

    testWidgets('an unmatched app locale falls through to the language', (
      tester,
    ) async {
      await tester.pumpWidget(
        localizedInputApp(
          locale: const Locale('ja'),
          language: frenchTestLanguage,
          languages: registry,
          body: const TextField(),
        ),
      );
      await focusField(tester);

      expect(shownStrings(tester), frenchTestLanguage.strings);
      expect(shownStrings(tester), isNot(KeyboardStrings.english));
    });

    testWidgets('explicit field strings win over both', (tester) async {
      const custom = KeyboardStrings(clipboard: 'Custom clipboard');
      await tester.pumpWidget(
        localizedInputApp(
          locale: const Locale('es'),
          language: frenchTestLanguage,
          languages: registry,
          body: const LayeredKeyboardInputOptions(
            strings: custom,
            child: TextField(),
          ),
        ),
      );
      await focusField(tester);

      expect(shownStrings(tester), custom);
    });
  });

  group('LayeredKeyboardInputHandle', () {
    testWidgets('language notifies when the effective language changes', (
      tester,
    ) async {
      final english = KeyboardLanguage.usEnglish;
      final french = frenchTestLanguage;
      var current = english;
      late StateSetter update;

      await tester.pumpWidget(
        StatefulBuilder(
          builder: (context, setState) {
            update = setState;
            return MaterialApp(
              builder: (context, child) =>
                  LayeredKeyboardInput(language: current, child: child!),
              home: const Scaffold(body: TextField()),
            );
          },
        ),
      );
      await tester.pumpAndSettle();
      final handle = LayeredKeyboardInput.of(
        tester.element(find.byType(TextField)),
      );
      final seen = <KeyboardLanguage>[];
      handle.language.addListener(() => seen.add(handle.language.value));

      update(() => current = french);
      await tester.pumpAndSettle();

      expect(seen, [french]);
      expect(handle.language.value, french);
    });

    testWidgets('details carry the effective language and strings', (
      tester,
    ) async {
      final french = frenchTestLanguage;
      LayeredKeyboardInputDetails? captured;

      await tester.pumpWidget(
        inputApp(
          language: french,
          keyboardBuilder: (context, details) {
            captured = details;
            return LayeredKeyboardInput.defaultKeyboardBuilder(
              context,
              details,
            );
          },
          body: const TextField(),
        ),
      );
      await focusField(tester);

      expect(captured, isNotNull);
      expect(captured!.language, french);
      expect(captured!.strings, french.strings);
    });
  });
}
