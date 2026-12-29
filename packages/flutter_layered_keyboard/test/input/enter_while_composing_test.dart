// Enter finishes the word being composed before the field submits it.
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// The part of RomajiStage that matters: a trailing `n` waits in the composing
/// range and becomes ん when the word is finished.
final class _KanaStage extends InputStage {
  @override
  bool get isScriptComposition => true;

  @override
  bool handle(LayeredKeyboardEvent event, TextTarget target) {
    final action = event.effectiveAction;
    if (action is! CharacterAction) {
      finish(target);
      return false;
    }
    final value = target.value;
    final composing = value.composing;
    final word = composing.isValid
        ? value.text.substring(composing.start, composing.end)
        : '';
    target.setComposing('$word${action.character}'.replaceAll('ho', 'ほ'));
    return true;
  }

  @override
  void finish(TextTarget target) {
    final value = target.value;
    final composing = value.composing;
    if (!composing.isValid || composing.isCollapsed) return;
    final word = value.text.substring(composing.start, composing.end);
    if (word.endsWith('n')) {
      target.setComposing('${word.substring(0, word.length - 1)}ん');
    }
    target.finishComposing();
  }

  @override
  void reset() {}

  @override
  void dispose() {}
}

final Keymap _keymap = Keymap(
  name: 'repro',
  layers: [
    KeyboardLayer.rows('letters', const [
      [
        KeyBinding(action: KeyboardAction.character('h'), label: 'h'),
        KeyBinding(action: KeyboardAction.character('o'), label: 'o'),
        KeyBinding(action: KeyboardAction.character('n'), label: 'n'),
        KeyBinding(action: KeyboardAction.enter(), label: 'go'),
      ],
    ]),
  ],
);

void main() {
  testWidgets('Enter finishes the word before it submits', (tester) async {
    String? submitted;
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => LayeredKeyboardInput(
          language: KeyboardLanguage(
            id: 'ja',
            name: 'Japanese',
            textKeymap: _keymap,
            createInputStages: () => [_KanaStage()],
          ),
          child: child!,
        ),
        home: Scaffold(
          body: TextField(
            textInputAction: TextInputAction.search,
            onSubmitted: (value) => submitted = value,
          ),
        ),
      ),
    );
    await tester.tap(find.byType(TextField));
    await tester.pumpAndSettle();
    for (final label in ['h', 'o', 'n', 'go']) {
      await tester.tap(
        find.byWidgetPredicate(
          (w) => w is LayeredKeyboardKey && w.binding.label == label,
        ),
      );
      await tester.pumpAndSettle();
    }
    expect(submitted, 'ほん');
  });
}
