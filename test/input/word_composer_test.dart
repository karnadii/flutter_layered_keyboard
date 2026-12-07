import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../input/word_composer.dart';
import 'input_harness.dart';

LayeredKeyboardEvent charEvent(String value) => LayeredKeyboardEvent(
  type: LayeredKeyboardEventType.keyTap,
  key: KeyDefinition(action: KeyboardAction.character(value)),
  layerName: 'default',
  character: value,
);

LayeredKeyboardEvent actionEvent(KeyboardAction action) => LayeredKeyboardEvent(
  type: LayeredKeyboardEventType.keyTap,
  key: KeyDefinition(action: action),
  layerName: 'default',
);

void main() {
  group('WordComposer on a controller target', () {
    late TextEditingController controller;
    late TextEditingControllerTarget target;
    late WordComposer words;

    setUp(() {
      controller = TextEditingController();
      target = TextEditingControllerTarget(controller);
      words = WordComposer(target);
    });

    tearDown(() async {
      await words.dispose();
      target.dispose();
      controller.dispose();
    });

    void type(String text) {
      for (final value in text.split('')) {
        words.type(charEvent(value));
      }
    }

    test('composes the current word', () {
      type('teh');
      expect(controller.text, 'teh');
      expect(controller.value.composing, const TextRange(start: 0, end: 3));
    });

    test('space commits a correction', () {
      type('teh');
      words.type(actionEvent(const KeyboardAction.space()));
      expect(controller.text, 'the ');
      expect(controller.value.composing, TextRange.empty);
    });

    test('an immediate backspace reverts the correction', () {
      type('teh');
      words.type(actionEvent(const KeyboardAction.space()));
      words.type(actionEvent(const KeyboardAction.backspace()));
      expect(controller.text, 'teh');
      expect(words.word, isEmpty);
    });

    test('a later backspace deletes instead of reverting', () {
      type('teh');
      words.type(actionEvent(const KeyboardAction.space()));
      type('x');
      words.type(actionEvent(const KeyboardAction.backspace()));
      expect(controller.text, 'the ');
    });

    test('a word that is already right is committed as typed', () {
      type('the');
      words.type(actionEvent(const KeyboardAction.space()));
      expect(controller.text, 'the ');
    });

    test('an outside edit forgets the word', () async {
      type('te');
      controller.value = const TextEditingValue(
        text: 'other',
        selection: TextSelection.collapsed(offset: 5),
      );
      await pumpEventQueue();
      expect(words.word, isEmpty);
      expect(controller.text, 'other');
    });

    test('a field that goes away starts the next one fresh', () async {
      type('te');
      expect(words.word, 'te');

      // The target of the old field is disposed when focus moves.
      target.dispose();
      await pumpEventQueue();
      expect(words.word, isEmpty);

      final nextController = TextEditingController();
      addTearDown(nextController.dispose);
      final nextTarget = TextEditingControllerTarget(nextController);
      addTearDown(nextTarget.dispose);
      final next = WordComposer(nextTarget);
      addTearDown(next.dispose);
      next.type(charEvent('x'));
      expect(next.word, 'x');
      expect(nextController.text, 'x');
    });
  });

  group('WordComposer on the focused field', () {
    testWidgets('composes, commits and reverts through the public target', (
      tester,
    ) async {
      final controller = TextEditingController();
      late WordComposer words;
      await tester.pumpWidget(
        inputApp(
          onKey: (event, details) {
            if (event.type != LayeredKeyboardEventType.keyTap) return false;
            final action = event.effectiveAction;
            if (action is CharacterAction ||
                action is SpaceAction ||
                action is BackspaceAction) {
              words.type(event);
              return true;
            }
            return false;
          },
          body: TextField(controller: controller),
        ),
      );
      await focusField(tester);
      words = WordComposer(
        LayeredKeyboardInput.textTargetOf(
          tester.element(find.byType(TextField)),
        )!.value!,
      );
      addTearDown(words.dispose);

      await press(tester, charKey('t'));
      await press(tester, charKey('e'));
      await press(tester, charKey('h'));
      expect(controller.text, 'teh');
      expect(controller.value.composing.isValid, isTrue);

      await press(tester, actionKey<SpaceAction>());
      expect(controller.text, 'the ');

      await press(tester, actionKey<BackspaceAction>());
      expect(controller.text, 'teh');
    });
  });
}
