import 'package:flutter/services.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'input_harness.dart';
import 'word_composer.dart';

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

/// Records every value a formatter is given.
class _RecordingFormatter extends TextInputFormatter {
  final List<TextEditingValue> seen = [];

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    seen.add(newValue);
    return newValue;
  }
}

void main() {
  group('DictionaryWordComposer in TextInputHandler', () {
    late TextEditingController controller;
    late DictionaryWordComposer words;
    late TextInputHandler handler;

    setUp(() {
      controller = TextEditingController();
      words = DictionaryWordComposer();
      handler = TextInputHandler(wordComposer: words);
    });

    tearDown(() => controller.dispose());

    void type(String text) {
      for (final value in text.split('')) {
        handler.applyEventToController(controller, charEvent(value));
      }
    }

    void tap(KeyboardAction action) =>
        handler.applyEventToController(controller, actionEvent(action));

    test('composes the current word', () {
      type('teh');
      expect(controller.text, 'teh');
      expect(controller.value.composing, const TextRange(start: 0, end: 3));
      expect(words.handled, 3);
    });

    test('space commits a correction', () {
      type('teh');
      tap(const KeyboardAction.space());
      expect(controller.text, 'the ');
      expect(controller.value.composing, TextRange.empty);
    });

    test('an immediate backspace reverts the correction', () {
      type('teh');
      tap(const KeyboardAction.space());
      tap(const KeyboardAction.backspace());
      expect(controller.text, 'teh');
    });

    test('a later backspace deletes instead of reverting', () {
      type('teh');
      tap(const KeyboardAction.space());
      type('x');
      tap(const KeyboardAction.backspace());
      expect(controller.text, 'the ');
    });

    test('Shift and layer changes keep the word', () {
      type('t');
      final resets = words.resets;
      tap(const KeyboardAction.shift());
      tap(const KeyboardAction.layerTo('symbols'));
      type('e');
      expect(words.word, 'te');
      expect(words.resets, resets);
    });

    test('a cursor move ends the word', () {
      type('te');
      tap(const KeyboardAction.arrowLeft());
      expect(words.word, isEmpty);
      expect(words.resets, greaterThan(0));
    });

    test('select all, undo and redo end the word', () {
      for (final action in const [
        KeyboardAction.selectAll(),
        KeyboardAction.undo(),
        KeyboardAction.redo(),
      ]) {
        type('te');
        tap(action);
        expect(words.word, isEmpty, reason: '$action');
      }
    });

    test('an outside edit ends the word', () {
      type('te');
      controller.value = const TextEditingValue(
        text: 'other',
        selection: TextSelection.collapsed(offset: 5),
      );
      type('x');
      expect(words.word, 'x');
      expect(controller.text, 'otherx');
    });

    test('resetComposer ends the word, as on a focus change', () {
      type('te');
      handler.resetComposer();
      expect(words.word, isEmpty);
    });
  });

  group('DictionaryWordComposer in LayeredKeyboardInput', () {
    Future<void> pumpField(
      WidgetTester tester, {
      required TextEditingController controller,
      required DictionaryWordComposer words,
      required Widget field,
    }) async {
      await tester.pumpWidget(
        inputApp(
          textInputHandler: TextInputHandler(wordComposer: words),
          body: field,
        ),
      );
      await focusField(tester);
    }

    testWidgets('composes, corrects and reverts in a real field', (
      tester,
    ) async {
      final controller = TextEditingController();
      final words = DictionaryWordComposer();
      final formatter = _RecordingFormatter();
      await pumpField(
        tester,
        controller: controller,
        words: words,
        field: TextField(controller: controller, inputFormatters: [formatter]),
      );

      await press(tester, charKey('t'));
      await press(tester, charKey('e'));
      await press(tester, charKey('h'));
      expect(controller.text, 'teh');
      expect(controller.value.composing.isValid, isTrue);

      await press(tester, actionKey<SpaceAction>());
      expect(controller.text, 'the ');

      await press(tester, actionKey<BackspaceAction>());
      expect(controller.text, 'teh');
      expect(formatter.seen, isNotEmpty);
    });

    testWidgets('an obscured field never gets word work', (tester) async {
      final controller = TextEditingController();
      final words = DictionaryWordComposer();
      await pumpField(
        tester,
        controller: controller,
        words: words,
        field: TextField(controller: controller, obscureText: true),
      );

      await press(tester, charKey('t'));
      await press(tester, charKey('e'));
      await press(tester, charKey('h'));
      await press(tester, actionKey<SpaceAction>());

      expect(words.handled, 0);
      expect(controller.text, 'teh ');
    });

    testWidgets('an email field never gets word work', (tester) async {
      final controller = TextEditingController();
      final words = DictionaryWordComposer();
      await pumpField(
        tester,
        controller: controller,
        words: words,
        field: TextField(
          controller: controller,
          keyboardType: TextInputType.emailAddress,
        ),
      );

      await press(tester, charKey('t'));
      await press(tester, charKey('e'));
      await press(tester, charKey('h'));
      await press(tester, actionKey<SpaceAction>());

      expect(words.handled, 0);
      expect(controller.text, 'teh ');
    });
  });
}
