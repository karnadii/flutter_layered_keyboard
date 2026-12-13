import 'dart:async';

import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/src/controller/keyboard_runtime.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../input/fake_text_target.dart';

class _RecordingFeedback implements KeyboardFeedback {
  final List<KeyboardFeedbackEvent> events = [];

  List<KeyboardFeedbackType> get types => [for (final e in events) e.type];

  @override
  void perform(KeyboardFeedbackEvent event) => events.add(event);
}

void main() {
  testWidgets('picking a suggestion answers like a key', (tester) async {
    final feedback = _RecordingFeedback();
    final controller = LayeredKeyboardController(
      keymap: UsEnKeymap.defaultKeymap,
    );
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: LayeredKeyboard(
          controller: controller,
          feedback: feedback,
          toolbar: SuggestionStrip(
            suggestions: const [Suggestion('hello')],
            onSelected: (_) {},
          ),
        ),
      ),
    );
    await tester.tap(find.text('hello'));
    await tester.pumpAndSettle();
    expect(feedback.types, [KeyboardFeedbackType.press]);
  });

  Future<LayeredKeyboardController> pumpKeyboard(
    WidgetTester tester, {
    required SuggestionProvider provider,
    required TextTarget target,
    Widget? toolbar,
    Map<String, KeyboardPanel> panels = const {},
    double textScale = 1,
  }) async {
    final controller = LayeredKeyboardController(
      keymap: UsEnKeymap.defaultKeymap,
    );
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xFF000000),
        locale: const Locale('id'),
        supportedLocales: const [Locale('id')],
        builder: (context, _) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: Align(
            alignment: Alignment.bottomCenter,
            child: SizedBox(
              width: 400,
              child: LayeredKeyboard(
                controller: controller,
                theme: KeyboardThemes.materialLight,
                feedback: KeyboardFeedback.none,
                suggestionProvider: provider,
                suggestionTarget: target,
                toolbar: toolbar,
                panels: panels,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return controller;
  }

  /// A value whose whole text is composing, as a word being typed.
  TextEditingValue composing(String text) => TextEditingValue(
    text: text,
    selection: TextSelection.collapsed(offset: text.length),
    composing: TextRange(start: 0, end: text.length),
  );

  Finder suggestionButton(String label) => find.byWidgetPredicate(
    (widget) =>
        widget is Semantics &&
        widget.properties.button == true &&
        widget.properties.label == label,
  );

  group('querying', () {
    testWidgets('the provider gets the composing word, text and locale', (
      tester,
    ) async {
      final target = FakeTextTarget();
      final provider = RecordingProvider();
      await pumpKeyboard(tester, provider: provider, target: target);

      target.emitExternal(composing('hel'));
      await tester.pumpAndSettle();

      final query = provider.queries.single;
      expect(query.word, 'hel');
      expect(query.textBeforeCursor, 'hel');
      expect(query.locale, const Locale('id'));
    });

    testWidgets('the query follows the word before the cursor without '
        'composing', (tester) async {
      final target = FakeTextTarget();
      final provider = RecordingProvider();
      await pumpKeyboard(tester, provider: provider, target: target);

      target.emitExternal(
        const TextEditingValue(
          text: 'say hello',
          selection: TextSelection.collapsed(offset: 9),
        ),
      );
      await tester.pumpAndSettle();

      expect(provider.queries.single.word, 'hello');
    });

    testWidgets('a new keystroke cancels the previous query', (tester) async {
      final target = FakeTextTarget();
      final provider = CompletingProvider();
      await pumpKeyboard(tester, provider: provider, target: target);

      target.emitExternal(composing('a'));
      await tester.pumpAndSettle();
      target.emitExternal(composing('ab'));
      await tester.pumpAndSettle();

      expect(provider.queries, hasLength(2));
      expect(provider.cancellations[0].isCancelled, isTrue);
      expect(provider.cancellations[1].isCancelled, isFalse);
    });

    testWidgets('a late result of an old query is dropped', (tester) async {
      final target = FakeTextTarget();
      final provider = CompletingProvider();
      await pumpKeyboard(tester, provider: provider, target: target);

      target.emitExternal(composing('a'));
      await tester.pumpAndSettle();
      target.emitExternal(composing('ab'));
      await tester.pumpAndSettle();

      provider.completers[0].complete(const [Suggestion('stale')]);
      await tester.pumpAndSettle();
      expect(find.text('stale'), findsNothing);

      provider.completers[1].complete(const [Suggestion('abc')]);
      await tester.pumpAndSettle();
      expect(find.text('abc'), findsOneWidget);
    });

    testWidgets('an empty word clears the suggestions', (tester) async {
      final target = FakeTextTarget();
      final provider = RecordingProvider(results: const [Suggestion('hello')]);
      await pumpKeyboard(tester, provider: provider, target: target);

      target.emitExternal(composing('hel'));
      await tester.pumpAndSettle();
      expect(find.text('hello'), findsOneWidget);

      target.emitExternal(
        const TextEditingValue(
          text: 'hel ',
          selection: TextSelection.collapsed(offset: 4),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('hello'), findsNothing);
    });
  });

  group('failures', () {
    for (final async in [false, true]) {
      testWidgets('a provider that throws ${async ? 'later' : 'at once'} does '
          'not break typing', (tester) async {
        final target = FakeTextTarget();
        final provider = ThrowingProvider(async: async);
        final controller = await pumpKeyboard(
          tester,
          provider: provider,
          target: target,
        );

        target.emitExternal(composing('a'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isA<StateError>());

        final events = <LayeredKeyboardEvent>[];
        controller.addKeyEventListener(events.add);
        KeyboardRuntime.of(controller).tapBinding(KeyBinding.char('b'));
        await tester.pumpAndSettle();
        expect(events, hasLength(1));

        target.emitExternal(composing('ab'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isA<StateError>());
        expect(provider.calls, 2);
      });
    }
  });

  group('showing', () {
    testWidgets('the strip replaces the toolbar while suggestions exist', (
      tester,
    ) async {
      final target = FakeTextTarget();
      final provider = RecordingProvider(results: const [Suggestion('hello')]);
      await pumpKeyboard(
        tester,
        provider: provider,
        target: target,
        toolbar: const KeyboardToolbar(
          tabs: [KeyboardToolbarTab.layer('default', label: 'ABC')],
        ),
      );

      expect(find.byType(KeyboardToolbar), findsOneWidget);
      expect(find.byType(SuggestionStrip), findsNothing);

      target.emitExternal(composing('hel'));
      await tester.pumpAndSettle();

      expect(find.byType(KeyboardToolbar), findsNothing);
      expect(find.byType(SuggestionStrip), findsOneWidget);

      await tester.tap(suggestionButton('hello'));
      await tester.pumpAndSettle();

      expect(find.byType(KeyboardToolbar), findsOneWidget);
      expect(find.byType(SuggestionStrip), findsNothing);
    });

    testWidgets('suggestions form their own bar with a back button', (
      tester,
    ) async {
      final target = FakeTextTarget();
      final provider = RecordingProvider(
        results: const [
          Suggestion('one'),
          Suggestion('two'),
          Suggestion('three'),
        ],
      );
      await pumpKeyboard(
        tester,
        provider: provider,
        target: target,
        toolbar: const KeyboardToolbar(
          leadingItems: [
            KeyboardToolbarItem(
              semanticLabel: 'Menu',
              icon: KeyboardIcons.gridView,
              action: KeyboardAction.openPanel('menu'),
            ),
          ],
          items: [
            KeyboardToolbarItem(
              semanticLabel: 'Clipboard',
              icon: KeyboardIcons.assignment,
              action: KeyboardAction.openPanel('clipboard'),
            ),
          ],
          trailingItems: [
            KeyboardToolbarItem(
              semanticLabel: 'Voice input',
              icon: KeyboardIcons.mic,
              action: KeyboardAction.noop(),
            ),
          ],
        ),
      );

      // No word yet: the middle item is there.
      expect(suggestionButton('Clipboard'), findsOneWidget);

      target.emitExternal(composing('hel'));
      await tester.pumpAndSettle();

      // The whole bar is replaced: a back button like a panel's close
      // button leads, and the words take the rest. The toolbar's own
      // buttons, ends included, are gone until back.
      expect(find.byType(KeyboardToolbar), findsNothing);
      expect(
        find.byKey(const ValueKey('suggestion-strip-back')),
        findsOneWidget,
      );
      expect(suggestionButton('Menu'), findsNothing);
      expect(suggestionButton('Voice input'), findsNothing);
      expect(suggestionButton('Clipboard'), findsNothing);
      expect(suggestionButton('one'), findsOneWidget);
      expect(suggestionButton('two'), findsOneWidget);
      expect(suggestionButton('three'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('suggestion-divider')),
        findsNWidgets(2),
      );

      // Back dismisses the strip and brings the toolbar back, even
      // though the word has not changed.
      await tester.tap(find.byKey(const ValueKey('suggestion-strip-back')));
      await tester.pumpAndSettle();
      expect(find.byType(SuggestionStrip), findsNothing);
      expect(find.byType(KeyboardToolbar), findsOneWidget);
      expect(suggestionButton('Clipboard'), findsOneWidget);
    });

    testWidgets('an open panel hides the strip and keeps its toolbar', (
      tester,
    ) async {
      final target = FakeTextTarget();
      final provider = RecordingProvider(results: const [Suggestion('hello')]);
      final controller = await pumpKeyboard(
        tester,
        provider: provider,
        target: target,
        toolbar: const KeyboardToolbar(
          tabs: [KeyboardToolbarTab.layer('default', label: 'ABC')],
        ),
        panels: {
          'symbols': KeyboardPanel(
            keepsToolbar: true,
            builder: (context, panel) => const SizedBox.expand(),
          ),
        },
      );
      target.emitExternal(composing('hel'));
      await tester.pumpAndSettle();
      expect(find.byType(SuggestionStrip), findsOneWidget);

      controller.panels.open('symbols');
      await tester.pumpAndSettle();

      expect(find.byType(SuggestionStrip), findsNothing);
      expect(find.byType(KeyboardToolbar), findsOneWidget);

      controller.panels.close();
      await tester.pumpAndSettle();

      expect(find.byType(SuggestionStrip), findsOneWidget);
    });

    testWidgets('more than three suggestions scroll sideways', (tester) async {
      final target = FakeTextTarget(value: composing('s'));
      final provider = RecordingProvider(
        results: const [
          Suggestion('some'),
          Suggestion('same'),
          Suggestion('seem'),
          Suggestion('sale'),
          Suggestion('side'),
        ],
      );
      await pumpKeyboard(tester, provider: provider, target: target);

      expect(
        find.descendant(
          of: find.byType(SuggestionStrip),
          matching: find.byType(SingleChildScrollView),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(SuggestionStrip),
          matching: find.text('side'),
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('suggestions keep working when the text is scaled', (
      tester,
    ) async {
      final target = FakeTextTarget(value: composing('hel'));
      await pumpKeyboard(
        tester,
        provider: RecordingProvider(results: const [Suggestion('hello')]),
        target: target,
        textScale: 2,
      );

      expect(find.text('hello'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('picking', () {
    testWidgets('replaces the word with the suggestion and a space, then '
        'learns it', (tester) async {
      final target = FakeTextTarget(value: composing('hel'));
      final provider = RecordingProvider(results: const [Suggestion('hello')]);
      await pumpKeyboard(tester, provider: provider, target: target);

      await tester.tap(suggestionButton('hello'));
      await tester.pumpAndSettle();

      expect(target.calls, contains('replaceRange(0, 3, hello )'));
      expect(provider.learned, ['hello']);
    });

    testWidgets('does not add a second space', (tester) async {
      final target = FakeTextTarget(value: composing('hel'));
      final provider = RecordingProvider(results: const [Suggestion('hello ')]);
      await pumpKeyboard(tester, provider: provider, target: target);

      await tester.tap(suggestionButton('hello '));
      await tester.pumpAndSettle();

      expect(target.calls, contains('replaceRange(0, 3, hello )'));
    });
  });

  group('privacy', () {
    final blocked = <String, TextTargetHints>{
      'an obscured field': const TextTargetHints(isObscured: true),
      'a field that forbids learning': const TextTargetHints(
        isLearningAllowed: false,
      ),
      'a URL field': const TextTargetHints(inputType: TextInputType.url),
      'an email field': const TextTargetHints(
        inputType: TextInputType.emailAddress,
      ),
      'a number field': const TextTargetHints(inputType: TextInputType.number),
      'a phone field': const TextTargetHints(inputType: TextInputType.phone),
      'a password field': const TextTargetHints(
        inputType: TextInputType.visiblePassword,
      ),
    };

    for (final entry in blocked.entries) {
      testWidgets('never queries ${entry.key}', (tester) async {
        final target = FakeTextTarget(hints: entry.value);
        final provider = RecordingProvider(results: const [Suggestion('x')]);
        await pumpKeyboard(tester, provider: provider, target: target);

        target.emitExternal(composing('secret'));
        await tester.pumpAndSettle();

        expect(provider.queries, isEmpty);
        expect(provider.learned, isEmpty);
        expect(find.byType(SuggestionStrip), findsNothing);
      });
    }

    testWidgets('queries an ordinary field', (tester) async {
      final target = FakeTextTarget();
      final provider = RecordingProvider();
      await pumpKeyboard(tester, provider: provider, target: target);

      target.emitExternal(composing('hel'));
      await tester.pumpAndSettle();

      expect(provider.queries, hasLength(1));
    });

    testWidgets('while private, suggestions appear but nothing is learned', (
      tester,
    ) async {
      final target = FakeTextTarget();
      final provider = RecordingProvider(results: const [Suggestion('hello')]);
      final controller = await pumpKeyboard(
        tester,
        provider: provider,
        target: target,
      );

      controller.isPrivateModeOn = true;
      target.emitExternal(composing('hel'));
      await tester.pumpAndSettle();

      expect(provider.queries, hasLength(1));
      expect(find.byType(SuggestionStrip), findsOneWidget);
      expect(find.text('hello'), findsOneWidget);

      await tester.tap(suggestionButton('hello'));
      await tester.pumpAndSettle();

      expect(target.calls, contains('replaceRange(0, 3, hello )'));
      expect(provider.learned, isEmpty);

      // The control case: with private mode off, the same pick is learned.
      controller.isPrivateModeOn = false;
      target.emitExternal(composing('hel'));
      await tester.pumpAndSettle();
      await tester.tap(suggestionButton('hello'));
      await tester.pumpAndSettle();

      expect(provider.learned, ['hello']);
    });
  });

  group('semantics', () {
    testWidgets('each suggestion is a button with its label', (tester) async {
      final target = FakeTextTarget(value: composing('hel'));
      final provider = RecordingProvider(
        results: const [
          Suggestion('hello'),
          Suggestion('help', label: 'Help'),
        ],
      );
      await pumpKeyboard(tester, provider: provider, target: target);

      expect(suggestionButton('hello'), findsOneWidget);
      expect(suggestionButton('Help'), findsOneWidget);
    });

    testWidgets('tapping a suggestion works through its semantics', (
      tester,
    ) async {
      final target = FakeTextTarget(value: composing('hel'));
      final provider = RecordingProvider(results: const [Suggestion('hello')]);
      await pumpKeyboard(tester, provider: provider, target: target);

      await tester.tap(suggestionButton('hello'));
      await tester.pumpAndSettle();

      expect(provider.learned, ['hello']);
    });
  });
}

/// A provider that answers at once and records what it was asked.
class RecordingProvider implements SuggestionProvider {
  RecordingProvider({this.results = const []});

  List<Suggestion> results;
  final List<SuggestionQuery> queries = [];
  final List<SuggestionCancellation> cancellations = [];
  final List<String> learned = [];

  @override
  Future<List<Suggestion>> suggest(
    SuggestionQuery query,
    SuggestionCancellation cancel,
  ) async {
    queries.add(query);
    cancellations.add(cancel);
    return results;
  }

  @override
  void learn(String committed) => learned.add(committed);
}

/// A provider whose answers the test completes itself.
class CompletingProvider implements SuggestionProvider {
  final List<SuggestionQuery> queries = [];
  final List<SuggestionCancellation> cancellations = [];
  final List<Completer<List<Suggestion>>> completers = [];

  @override
  Future<List<Suggestion>> suggest(
    SuggestionQuery query,
    SuggestionCancellation cancel,
  ) {
    queries.add(query);
    cancellations.add(cancel);
    final completer = Completer<List<Suggestion>>();
    completers.add(completer);
    return completer.future;
  }

  @override
  void learn(String committed) {}
}

/// A provider that fails, at once or through its future.
class ThrowingProvider implements SuggestionProvider {
  ThrowingProvider({this.async = false});

  final bool async;
  int calls = 0;

  @override
  Future<List<Suggestion>> suggest(
    SuggestionQuery query,
    SuggestionCancellation cancel,
  ) {
    calls++;
    if (async) return Future.error(StateError('async boom'));
    throw StateError('sync boom');
  }

  @override
  void learn(String committed) {}
}
