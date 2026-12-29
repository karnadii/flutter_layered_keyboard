// The strip rebuilds for a letter, and the keys don't. A remote reaches both.
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';

final class _Words with SuggestionProvider {
  @override
  Future<List<Suggestion>> suggest(
    SuggestionQuery query,
    SuggestionCancellation cancel,
  ) async => query.word.isEmpty
      ? const []
      : [Suggestion('${query.word}1'), Suggestion('${query.word}2')];
  @override
  void learn(SuggestionCommit commit) {}
}

Keymap _keymap(List<List<RowItem>> rows) =>
    Keymap(name: 'k', layers: [KeyboardLayer.rows('base', rows)]);

Future<void> _pump(WidgetTester tester, Widget child, {double width = 400}) =>
    tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xFF000000),
        builder: (context, _) => Overlay.wrap(
          child: Align(
            alignment: Alignment.bottomCenter,
            child: SizedBox(width: width, child: child),
          ),
        ),
      ),
    );

void main() {
  testWidgets('typing with suggestions on does not rebuild every key', (
    tester,
  ) async {
    final controller = LayeredKeyboardController(keymap: UsEnKeymap.standard);
    addTearDown(controller.dispose);
    final text = TextEditingController();
    addTearDown(text.dispose);
    final target = TextEditingControllerTarget(text);
    addTearDown(target.dispose);
    controller.attachTarget(target);
    var built = 0;
    await _pump(
      tester,
      LayeredKeyboard(
        controller: controller,
        theme: KeyboardTheme.materialLight,
        feedback: KeyboardFeedback.none,
        toolbar: const KeyboardToolbar(),
        suggestionProvider: _Words(),
        suggestionTarget: target,
        keyBuilder: (context, details) {
          built++;
          return details.child;
        },
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('q'));
    await tester.pumpAndSettle();
    built = 0;
    await tester.tap(find.text('w'));
    await tester.pumpAndSettle();
    expect(find.text('qw1'), findsOneWidget);
    expect(built, 0, reason: 'keys rebuilt for one typed letter');
  });

  testWidgets('a remote can pick a suggestion', (tester) async {
    final picked = <String>[];
    final controller = LayeredKeyboardController(
      keymap: _keymap([
        [KeyBinding.character('a')],
      ]),
    );
    addTearDown(controller.dispose);
    await _pump(
      tester,
      LayeredKeyboard(
        controller: controller,
        theme: KeyboardTheme.materialLight,
        feedback: KeyboardFeedback.none,
        behavior: const KeyboardBehavior(enableFocusNavigation: true),
        toolbar: SuggestionStrip(
          suggestions: const [Suggestion('word')],
          onSelected: (suggestion) => picked.add(suggestion.text),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final node = Focus.maybeOf(tester.element(find.text('word')));
    expect(node?.canRequestFocus ?? false, isTrue);
    expect(node, isNot(isA<FocusScopeNode>()));
    node!.requestFocus();
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.select);
    expect(picked, ['word']);
  });
}
