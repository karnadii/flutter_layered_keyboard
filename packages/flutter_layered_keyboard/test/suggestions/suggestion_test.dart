import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/src/composer/composer_rules.dart';
import 'package:flutter_layered_keyboard/src/suggestions/suggestion_session.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('SuggestionQuery', () {
    test('forValue uses the composing word and the text before the cursor', () {
      const value = TextEditingValue(
        text: 'hello world',
        selection: TextSelection.collapsed(offset: 11),
        composing: TextRange(start: 6, end: 11),
      );

      final query = SuggestionQuery.forValue(value, locale: const Locale('id'));

      expect(query, isNotNull);
      expect(query!.word, 'world');
      expect(query.textBeforeCursor, 'hello world');
      expect(query.locale, const Locale('id'));
    });

    test('forValue falls back to the word before the cursor', () {
      const value = TextEditingValue(
        text: 'hello world',
        selection: TextSelection.collapsed(offset: 11),
      );

      expect(SuggestionQuery.forValue(value)!.word, 'world');
    });

    test('forValue stops at a cursor inside the text', () {
      const value = TextEditingValue(
        text: 'hello world',
        selection: TextSelection.collapsed(offset: 5),
      );

      final query = SuggestionQuery.forValue(value)!;

      expect(query.word, 'hello');
      expect(query.textBeforeCursor, 'hello');
    });

    test('forValue keeps apostrophes and combining marks in a word', () {
      const value = TextEditingValue(
        text: "don't e\u0301te\u0301",
        selection: TextSelection.collapsed(offset: 11),
      );

      expect(SuggestionQuery.forValue(value)!.word, 'e\u0301te\u0301');
    });

    test('forValue is null when there is no word', () {
      expect(SuggestionQuery.forValue(TextEditingValue.empty), isNull);
      expect(
        SuggestionQuery.forValue(
          const TextEditingValue(
            text: ' ',
            selection: TextSelection.collapsed(offset: 1),
          ),
        ),
        isNull,
      );
    });

    test('forValue bounds the text before the cursor', () {
      final text = 'a' * 200;
      final query = SuggestionQuery.forValue(
        TextEditingValue(
          text: text,
          selection: TextSelection.collapsed(offset: text.length),
        ),
      )!;

      expect(
        query.textBeforeCursor.length,
        SuggestionQuery.maxTextBeforeCursorLength,
      );
    });

    test('forValue never cuts a surrogate pair at the bound', () {
      // The cut falls between the halves of the emoji.
      final text = '${'a' * 50}😀${'b' * 99}';
      final query = SuggestionQuery.forValue(
        TextEditingValue(
          text: text,
          selection: TextSelection.collapsed(offset: text.length),
        ),
      )!;

      final first = query.textBeforeCursor.codeUnitAt(0);
      expect(first, isNot(inInclusiveRange(0xDC00, 0xDFFF)));
    });

    test('wordRange is the composing range when there is one', () {
      const value = TextEditingValue(
        text: 'hello',
        composing: TextRange(start: 1, end: 4),
      );

      expect(
        SuggestionQuery.wordRange(value),
        const TextRange(start: 1, end: 4),
      );
    });

    test('wordRange and forValue handle non-BMP letters and digits', () {
      const letters = 'hello \u{10400}\u{10401}';
      const lettersValue = TextEditingValue(
        text: letters,
        selection: TextSelection.collapsed(offset: letters.length),
      );
      expect(
        SuggestionQuery.wordRange(lettersValue),
        const TextRange(start: 6, end: 10),
      );
      expect(
        SuggestionQuery.forValue(lettersValue)!.word,
        '\u{10400}\u{10401}',
      );

      const mixed = 'a\u{10400}\u{1D7CE}b';
      const mixedValue = TextEditingValue(
        text: mixed,
        selection: TextSelection.collapsed(offset: mixed.length),
      );
      expect(
        SuggestionQuery.wordRange(mixedValue),
        const TextRange(start: 0, end: mixed.length),
      );
      expect(SuggestionQuery.forValue(mixedValue)!.word, mixed);
    });

    test('wordRange ignores a reversed composing range', () {
      const value = TextEditingValue(
        text: 'hello',
        selection: TextSelection.collapsed(offset: 5),
        composing: TextRange(start: 3, end: 1),
      );

      expect(
        SuggestionQuery.wordRange(value),
        const TextRange(start: 0, end: 5),
      );
    });

    test('equality covers the word, the text and the locale', () {
      const query = SuggestionQuery(word: 'he', textBeforeCursor: 'he');
      expect(query, const SuggestionQuery(word: 'he', textBeforeCursor: 'he'));
      expect(query, isNot(query.copyWith(word: 'hel')));
      expect(query, isNot(query.copyWith(textBeforeCursor: 'the he')));
      expect(query, isNot(query.copyWith(locale: const Locale('id'))));
      expect(query.hashCode, query.copyWith().hashCode);
    });
  });

  group('Suggestion', () {
    test('displayText falls back to the inserted text', () {
      expect(const Suggestion('hello').displayText, 'hello');
      expect(const Suggestion('hello', label: 'Hello').displayText, 'Hello');
    });

    test('equality covers text, label and kind', () {
      const suggestion = Suggestion('hello');
      expect(suggestion, const Suggestion('hello'));
      expect(
        suggestion,
        isNot(suggestion.copyWith(kind: SuggestionKind.correction)),
      );
      expect(suggestion, isNot(suggestion.copyWith(label: 'Hello')));
      expect(suggestion, isNot(suggestion.copyWith(text: 'help')));
      expect(suggestion.hashCode, suggestion.copyWith().hashCode);
    });
  });

  group('SuggestionCancellation', () {
    test('starts live and completes when cancelled', () async {
      final cancellation = SuggestionCancellation();
      var completed = false;
      cancellation.whenCancelled.then((_) => completed = true);

      expect(cancellation.isCancelled, isFalse);
      await Future<void>.delayed(Duration.zero);
      expect(completed, isFalse);

      cancellation.cancel();

      expect(cancellation.isCancelled, isTrue);
      await cancellation.whenCancelled;
      expect(completed, isTrue);
    });

    test('cancelling twice is harmless', () {
      final cancellation = SuggestionCancellation()
        ..cancel()
        ..cancel();
      expect(cancellation.isCancelled, isTrue);
    });

    test('throwIfCancelled throws only after cancellation', () {
      final cancellation = SuggestionCancellation();
      expect(cancellation.throwIfCancelled, returnsNormally);

      cancellation.cancel();

      expect(
        cancellation.throwIfCancelled,
        throwsA(isA<SuggestionCancelledException>()),
      );
    });
  });

  group('allowsSuggestions', () {
    test('allows prose fields, with or without autocorrect', () {
      expect(allowsSuggestions(const TextTargetHints()), isTrue);
      expect(
        allowsSuggestions(const TextTargetHints(isAutocorrectEnabled: false)),
        isTrue,
      );
    });

    test('refuses obscured fields and fields that forbid learning', () {
      expect(
        allowsSuggestions(const TextTargetHints(isObscured: true)),
        isFalse,
      );
      expect(
        allowsSuggestions(const TextTargetHints(isLearningAllowed: false)),
        isFalse,
      );
    });

    test('goes by the wish of the field, not by learning, when it is set', () {
      expect(
        allowsSuggestions(
          const TextTargetHints(
            isLearningAllowed: false,
            isSuggestionEnabled: true,
          ),
        ),
        isTrue,
      );
      expect(
        allowsSuggestions(const TextTargetHints(isSuggestionEnabled: false)),
        isFalse,
      );
    });

    for (final type in [
      TextInputType.emailAddress,
      TextInputType.url,
      TextInputType.webSearch,
      TextInputType.number,
      TextInputType.phone,
      TextInputType.datetime,
      TextInputType.twitter,
      TextInputType.visiblePassword,
      TextInputType.name,
      TextInputType.streetAddress,
    ]) {
      test('refuses $type', () {
        expect(allowsSuggestions(TextTargetHints(inputType: type)), isFalse);
      });
    }
  });

  group('allowsWordWork', () {
    for (final type in [
      TextInputType.emailAddress,
      TextInputType.url,
      TextInputType.webSearch,
      TextInputType.number,
      TextInputType.phone,
      TextInputType.datetime,
      TextInputType.twitter,
      TextInputType.visiblePassword,
      TextInputType.name,
      TextInputType.streetAddress,
    ]) {
      test('refuses $type', () {
        expect(allowsWordWork(TextTargetHints(inputType: type)), isFalse);
      });
    }

    test('allows prose fields', () {
      expect(allowsWordWork(const TextTargetHints()), isTrue);
      expect(
        allowsWordWork(
          const TextTargetHints(inputType: TextInputType.multiline),
        ),
        isTrue,
      );
    });
  });

  group('SuggestionSession', () {
    test(
      'sync throw from suggest clears stale suggestions and reports error',
      () async {
        final errors = <FlutterErrorDetails>[];
        final previousOnError = FlutterError.onError;
        FlutterError.onError = errors.add;
        addTearDown(() => FlutterError.onError = previousOnError);

        var shouldThrow = false;
        final provider = _ThrowingSuggestionProvider(
          onSuggest: (query) {
            if (shouldThrow) throw StateError('sync boom');
            return Future.value(const [Suggestion('hello')]);
          },
        );
        final session = SuggestionSession(provider);
        addTearDown(session.dispose);

        session.update(
          const SuggestionQuery(word: 'he', textBeforeCursor: 'he'),
        );
        await pumpEventQueue();
        expect(session.suggestions, const [Suggestion('hello')]);

        var notifications = 0;
        session.addListener(() => notifications++);
        shouldThrow = true;
        session.update(
          const SuggestionQuery(word: 'hel', textBeforeCursor: 'hel'),
        );

        expect(session.suggestions, isEmpty);
        expect(notifications, 1);
        expect(errors, hasLength(1));
      },
    );

    test('methods after dispose are no-ops and do not notify', () async {
      final learned = <String>[];
      final provider = _ThrowingSuggestionProvider(
        onSuggest: (_) => Future.value(const [Suggestion('hello')]),
        onLearn: learned.add,
      );
      final session = SuggestionSession(provider);

      session.update(const SuggestionQuery(word: 'he', textBeforeCursor: 'he'));
      await pumpEventQueue();
      expect(session.suggestions, const [Suggestion('hello')]);

      var notifications = 0;
      session.addListener(() => notifications++);
      session.dispose();

      expect(session.dismiss, returnsNormally);
      expect(() => session.update(null), returnsNormally);
      expect(() => session.setProvider(null), returnsNormally);
      expect(
        () => session.learn(const SuggestionCommit(word: 'hello')),
        returnsNormally,
      );
      expect(notifications, 0);
      expect(learned, isEmpty);
    });
  });
}

final class _ThrowingSuggestionProvider with SuggestionProvider {
  _ThrowingSuggestionProvider({required this.onSuggest, this.onLearn});

  final Future<List<Suggestion>> Function(SuggestionQuery query) onSuggest;
  final void Function(String committed)? onLearn;

  @override
  Future<List<Suggestion>> suggest(
    SuggestionQuery query,
    SuggestionCancellation cancel,
  ) => onSuggest(query);

  @override
  void learn(SuggestionCommit commit) => onLearn?.call(commit.word);
}
