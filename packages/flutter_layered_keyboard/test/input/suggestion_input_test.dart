import 'package:flutter/services.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'input_harness.dart';

void main() {
  testWidgets('the field suggests while typing and commits on a pick', (
    tester,
  ) async {
    final provider = _RecordingProvider(results: const [Suggestion('hello')]);
    final text = TextEditingController();
    final focus = FocusNode();
    addTearDown(text.dispose);
    addTearDown(focus.dispose);
    await tester.pumpWidget(
      inputApp(
        suggestionProvider: provider,
        body: TextField(
          controller: text,
          focusNode: focus,
          // Proves the pick goes through the field's formatters.
          inputFormatters: [
            TextInputFormatter.withFunction(
              (oldValue, newValue) =>
                  newValue.copyWith(text: newValue.text.toUpperCase()),
            ),
          ],
        ),
      ),
    );
    await focusField(tester);

    await press(tester, charKey('h'));
    await press(tester, charKey('e'));
    await press(tester, charKey('l'));

    expect(provider.queries.last.word, 'HEL');
    expect(find.byType(SuggestionStrip), findsOneWidget);

    await tester.tap(find.text('hello'));
    await tester.pumpAndSettle();

    expect(text.text, 'HELLO ');
    expect(provider.learned, ['hello']);
    expect(focus.hasFocus, isTrue);
  });

  for (final (name, field, key) in <(String, Widget, String)>[
    ('an obscured field', const TextField(obscureText: true), 'a'),
    (
      'a field that forbids learning',
      const TextField(enableIMEPersonalizedLearning: false),
      'a',
    ),
    (
      'an email field',
      const TextField(keyboardType: TextInputType.emailAddress),
      'a',
    ),
    (
      'a number field',
      const TextField(keyboardType: TextInputType.number),
      '1',
    ),
  ]) {
    testWidgets('never suggests in $name', (tester) async {
      final provider = _RecordingProvider();
      await tester.pumpWidget(
        inputApp(suggestionProvider: provider, body: field),
      );
      await focusField(tester);

      await press(tester, charKey(key));
      await press(tester, charKey(key));

      expect(provider.queries, isEmpty);
      expect(provider.learned, isEmpty);
      expect(find.byType(SuggestionStrip), findsNothing);
    });
  }

  testWidgets(
    'never suggests or exposes cut/copy when an obscured password is revealed',
    (tester) async {
      final provider = _RecordingProvider(
        results: const [Suggestion('secret')],
      );
      var obscure = true;
      late StateSetter update;
      await tester.pumpWidget(
        inputApp(
          suggestionProvider: provider,
          body: StatefulBuilder(
            builder: (context, setState) {
              update = setState;
              return TextField(obscureText: obscure);
            },
          ),
        ),
      );
      await focusField(tester);

      update(() => obscure = false);
      await tester.pumpAndSettle();

      await press(tester, charKey('a'));
      await press(tester, charKey('b'));

      final handle = LayeredKeyboardInput.of(
        tester.element(find.byType(TextField)),
      );
      final target = handle.textTarget.value!;
      expect(target.hints.isObscured, isTrue);
      expect(target.hints.isLearningAllowed, isFalse);
      expect(provider.queries, isEmpty);
      expect(provider.learned, isEmpty);
      expect(find.byType(SuggestionStrip), findsNothing);
    },
  );

  testWidgets('never suggests in a non-obscured autofill password field', (
    tester,
  ) async {
    final provider = _RecordingProvider(results: const [Suggestion('secret')]);
    await tester.pumpWidget(
      inputApp(
        suggestionProvider: provider,
        body: const TextField(autofillHints: [AutofillHints.password]),
      ),
    );
    await focusField(tester);

    await press(tester, charKey('a'));
    await press(tester, charKey('b'));

    final handle = LayeredKeyboardInput.of(
      tester.element(find.byType(TextField)),
    );
    final target = handle.textTarget.value!;
    expect(target.hints.isObscured, isTrue);
    expect(target.hints.isLearningAllowed, isFalse);
    expect(provider.queries, isEmpty);
    expect(provider.learned, isEmpty);
    expect(find.byType(SuggestionStrip), findsNothing);
  });
}

class _RecordingProvider implements SuggestionProvider {
  _RecordingProvider({this.results = const []});

  final List<Suggestion> results;
  final List<SuggestionQuery> queries = [];
  final List<String> learned = [];

  @override
  Future<List<Suggestion>> suggest(
    SuggestionQuery query,
    SuggestionCancellation cancel,
  ) async {
    queries.add(query);
    return results;
  }

  @override
  void learn(String committed) => learned.add(committed);
}
