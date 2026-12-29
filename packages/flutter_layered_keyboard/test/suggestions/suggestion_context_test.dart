// What a suggestion provider is told: the field's own wishes, whether typing is
// private, and the language that is typed.
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/src/models/keyboard_language.dart'
    show localeOfLanguage;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

final class _Provider with SuggestionProvider {
  final List<SuggestionQuery> queries = [];
  final List<String> learned = [];

  @override
  Future<List<Suggestion>> suggest(
    SuggestionQuery query,
    SuggestionCancellation cancel,
  ) async {
    queries.add(query);
    return [Suggestion('${query.word}x')];
  }

  @override
  void learn(SuggestionCommit commit) => learned.add(commit.word);
}

Finder _char(String c) => find.byWidgetPredicate(
  (w) =>
      w is LayeredKeyboardKey &&
      switch (w.binding.action) {
        CharacterAction(:final character) => character == c,
        _ => false,
      },
);

Future<void> _pump(
  WidgetTester tester, {
  required Widget field,
  SuggestionProvider? provider,
  KeyboardLanguage? language,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      builder: (context, child) => LayeredKeyboardInput(
        suggestionProvider: provider,
        language: language,
        child: child!,
      ),
      home: Scaffold(body: field),
    ),
  );
  await tester.tap(find.byType(TextField));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('a field with enableSuggestions: false gets no suggestions', (
    tester,
  ) async {
    final provider = _Provider();
    await _pump(
      tester,
      provider: provider,
      field: const TextField(enableSuggestions: false),
    );
    await tester.tap(_char('a'));
    await tester.pumpAndSettle();
    expect(provider.queries, isEmpty);
    expect(find.byType(SuggestionStrip), findsNothing);
  });

  testWidgets('a field with private options says learning is not allowed', (
    tester,
  ) async {
    await _pump(
      tester,
      field: const LayeredKeyboardInputOptions(
        isPrivate: true,
        child: TextField(),
      ),
    );
    final handle = LayeredKeyboardInput.of(
      tester.element(find.byType(TextField)),
    );
    expect(handle.controller.isPrivate, isTrue);
    // This is what a host's own suggestion engine or stage reads.
    expect(handle.textTarget.value!.hints.isLearningAllowed, isFalse);
  });

  testWidgets('the query carries the language being typed', (tester) async {
    final provider = _Provider();
    await _pump(
      tester,
      provider: provider,
      language: KeyboardLanguage(
        id: 'fr',
        name: 'French',
        locales: const ['fr'],
        letters: LetterKeymap.fromStrings(
          name: 'French',
          rows: const ['azertyuiop', 'qsdfghjklm', "wxcvbn'"],
        ),
      ),
      field: const TextField(),
    );
    await tester.tap(_char('a'));
    await tester.pumpAndSettle();
    expect(provider.queries.single.locale?.languageCode, 'fr');
  });

  testWidgets('a private field says so in the query and teaches nothing', (
    tester,
  ) async {
    final provider = _Provider();
    await _pump(
      tester,
      provider: provider,
      field: const LayeredKeyboardInputOptions(
        isPrivate: true,
        child: TextField(),
      ),
    );
    await tester.tap(_char('a'));
    await tester.pumpAndSettle();
    expect(provider.queries.single.isPrivate, isTrue);
    expect(find.byType(SuggestionStrip), findsOneWidget);

    await tester.tap(find.text('ax').last);
    await tester.pumpAndSettle();
    expect(provider.learned, isEmpty);
  });

  testWidgets("turning the user's private switch on asks again", (
    tester,
  ) async {
    final provider = _Provider();
    await _pump(tester, provider: provider, field: const TextField());
    await tester.tap(_char('a'));
    await tester.pumpAndSettle();
    expect(provider.queries.single.isPrivate, isFalse);
    final handle = LayeredKeyboardInput.of(
      tester.element(find.byType(TextField)),
    );
    handle.controller.isPrivateModeOn = true;
    await tester.pumpAndSettle();
    expect(provider.queries.last.isPrivate, isTrue);
    expect(handle.textTarget.value!.hints.isLearningAllowed, isFalse);
  });

  testWidgets("without a language the query carries the app's locale", (
    tester,
  ) async {
    final provider = _Provider();
    await _pump(tester, provider: provider, field: const TextField());
    await tester.tap(_char('a'));
    await tester.pumpAndSettle();
    expect(provider.queries.single.locale, const Locale('en', 'US'));
  });

  group('localeOfLanguage', () {
    for (final (tags, app, expected) in [
      (['fr'], const Locale('en', 'US'), const Locale('fr')),
      (['fr'], const Locale('fr', 'CA'), const Locale('fr', 'CA')),
      (['fr_CH'], const Locale('fr', 'CA'), const Locale('fr', 'CH')),
      (['fr-x-bepo'], null, const Locale('fr')),
      (
        ['sr-latn-RS'],
        const Locale('sr', 'RS'),
        const Locale.fromSubtags(
          languageCode: 'sr',
          scriptCode: 'Latn',
          countryCode: 'RS',
        ),
      ),
      (['es-419'], null, const Locale('es', '419')),
    ]) {
      test('$tags in an app in $app is $expected', () {
        final language = KeyboardLanguage(id: 'x', name: 'X', locales: tags);
        expect(localeOfLanguage(language, app), expected);
      });
    }

    test('a language without tags goes by its id', () {
      const language = KeyboardLanguage(id: 'id', name: 'Indonesian');
      expect(localeOfLanguage(language, null), const Locale('id'));
    });
  });
}
