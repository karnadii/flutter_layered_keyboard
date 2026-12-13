import 'package:flutter/services.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/src/controller/keyboard_runtime.dart';
import 'package:flutter_layered_keyboard/src/input/input_client_editor.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'input_harness.dart';

TextEditingValue value(String text, [int? cursor]) => TextEditingValue(
  text: text,
  selection: TextSelection.collapsed(offset: cursor ?? text.length),
);

void main() {
  group('textEditingDelta', () {
    void check(TextEditingValue before, TextEditingValue after, Type type) {
      final delta = textEditingDelta(before, after);
      expect(delta.runtimeType, type, reason: '${before.text}>${after.text}');
      expect(delta.apply(before), after);
    }

    test('describes the smallest change', () {
      check(value('ab'), value('abc'), TextEditingDeltaInsertion);
      check(value('abc'), value('ab'), TextEditingDeltaDeletion);
      check(value('abc'), value('aXc', 2), TextEditingDeltaReplacement);
      check(value('abc'), value('abc', 1), TextEditingDeltaNonTextUpdate);
      check(value('aa'), value('aaa', 2), TextEditingDeltaInsertion);
    });

    test('never splits a surrogate pair', () {
      final delta =
          textEditingDelta(value('a\u{1F600}'), value('a\u{1F601}'))
              as TextEditingDeltaReplacement;
      expect(delta.replacedRange, const TextRange(start: 1, end: 3));
      expect(delta.replacementText, '\u{1F601}');
    });
  });

  group('in a field', () {
    late TextEditingController text;

    Future<void> pumpField(WidgetTester tester, {String initial = ''}) async {
      text = TextEditingController(text: initial);
      await tester.pumpWidget(
        inputApp(body: TextField(controller: text, maxLines: null)),
      );
      await focusField(tester);
    }

    Future<void> send(WidgetTester tester, KeyboardAction action) async {
      final controller = tester.widget<LayeredKeyboard>(keyboard).controller;
      KeyboardRuntime.of(controller).tapBinding(KeyBinding(action: action));
      await tester.pump(const Duration(seconds: 1));
    }

    testWidgets('arrows follow the field layout', (tester) async {
      await pumpField(tester, initial: 'abc\ndef');
      text.selection = const TextSelection.collapsed(offset: 6);
      await tester.pumpAndSettle();

      await send(tester, const KeyboardAction.arrowUp());
      expect(text.selection, const TextSelection.collapsed(offset: 2));
      await send(tester, const KeyboardAction.arrowLeft());
      expect(text.selection.baseOffset, 1);
      await send(tester, const KeyboardAction.end());
      expect(text.selection.baseOffset, 3);
    });

    testWidgets('select all, undo and redo use the field history', (
      tester,
    ) async {
      await pumpField(tester);
      await send(tester, const KeyboardAction.character('a'));
      await send(tester, const KeyboardAction.character('b'));

      await send(tester, const KeyboardAction.selectAll());
      expect(
        text.selection,
        const TextSelection(baseOffset: 0, extentOffset: 2),
      );
      await send(tester, const KeyboardAction.undo());
      expect(text.text, isNot('ab'));
      await send(tester, const KeyboardAction.redo());
      expect(text.text, 'ab');
    });

    testWidgets('a macro sequence runs each step in the field', (tester) async {
      await pumpField(tester);

      await send(
        tester,
        const KeyboardAction.macroSequence([
          KeyboardAction.character('()'),
          KeyboardAction.arrowLeft(),
          KeyboardAction.character('x'),
        ]),
      );

      expect(text.text, '(x)');
    });

    testWidgets('a double space does not carry over to another field', (
      tester,
    ) async {
      final second = TextEditingController(text: 'hi ');
      final first = TextEditingController(text: 'hi');
      await tester.pumpWidget(
        inputApp(
          textInputHandler: TextInputHandler(enableDoubleSpacePeriod: true),
          body: Column(
            children: [
              TextField(key: const Key('a'), controller: first),
              TextField(key: const Key('b'), controller: second),
            ],
          ),
        ),
      );
      await focusField(tester, find.byKey(const Key('a')));
      await press(tester, actionKey<SpaceAction>());
      await focusField(tester, find.byKey(const Key('b')));
      second.selection = const TextSelection.collapsed(offset: 3);
      await press(tester, actionKey<SpaceAction>());

      expect(second.text, 'hi  ');
    });
  });
}
