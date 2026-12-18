import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard_languages/flutter_layered_keyboard_languages.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_text_target.dart';

LayeredKeyboardEvent charEvent(String value) => LayeredKeyboardEvent(
  type: LayeredKeyboardEventType.keyTap,
  binding: KeyBinding(action: KeyboardAction.character(value)),
  layerName: 'default',
  character: value,
);

LayeredKeyboardEvent actionEvent(KeyboardAction action) => LayeredKeyboardEvent(
  type: LayeredKeyboardEventType.keyTap,
  binding: KeyBinding(action: action),
  layerName: 'default',
);

void main() {
  group('DeadKeyStage in InputComposer', () {
    late TextEditingController controller;
    late InputComposer composer;
    late TextEditingControllerTarget target;
    late DeadKeyStage stage;

    setUp(() {
      controller = TextEditingController();
      stage = DeadKeyStage(
        combinations: const {
          '´': {'a': 'á', 'e': 'é', 'i': 'í', 'o': 'ó', 'u': 'ú'},
          '`': {'a': 'à', 'e': 'è'},
          '^': {'a': 'â', 'e': 'ê', 'o': 'ô'},
        },
        standalone: const {'´': '´', '`': '`', '^': '^'},
      );
      composer = InputComposer(stages: [stage]);
      target = TextEditingControllerTarget(controller);
    });

    tearDown(() {
      target.dispose();
      composer.dispose();
      controller.dispose();
    });

    void type(String text) {
      for (final value in text.characters) {
        composer.applyEventToTarget(target, charEvent(value));
      }
    }

    void tap(KeyboardAction action) =>
        composer.applyEventToTarget(target, actionEvent(action));

    test('a dead key composes with the next letter and ends the range', () {
      type('´e');
      expect(controller.text, 'é');
      expect(controller.value.composing.isValid, isFalse);
    });

    test('an uppercase base falls back to the lowercase pair', () {
      type('´E');
      expect(controller.text, 'É');
      expect(controller.value.composing.isValid, isFalse);
    });

    test('the same dead key twice types its standalone mark', () {
      for (final (keys, expected) in [('´´', '´'), ('``', '`'), ('^^', '^')]) {
        controller.clear();
        type(keys);
        expect(controller.text, expected, reason: keys);
        expect(controller.value.composing.isValid, isFalse, reason: keys);
      }
    });

    test('the same dead key twice uses the standalone override', () {
      final tilde = DeadKeyStage(
        combinations: const {
          '\u0303': {'a': 'ã', 'o': 'õ'},
        },
        standalone: const {'\u0303': '~'},
      );
      final tildeComposer = InputComposer(stages: [tilde]);
      addTearDown(tildeComposer.dispose);
      for (final key in ['\u0303', '\u0303']) {
        tildeComposer.applyEventToTarget(target, charEvent(key));
      }
      expect(controller.text, '~');
      expect(controller.value.composing.isValid, isFalse);
    });

    test('a listed pair wins over the same-key fallback', () {
      final circumflex = DeadKeyStage(
        combinations: const {
          '^': {'^': 'ˆ'},
        },
      );
      final circumflexComposer = InputComposer(stages: [circumflex]);
      addTearDown(circumflexComposer.dispose);
      for (final key in ['^', '^']) {
        circumflexComposer.applyEventToTarget(target, charEvent(key));
      }
      expect(controller.text, 'ˆ');
    });

    test('a letter without a pair keeps the mark before it', () {
      type('´x');
      expect(controller.text, '´x');
      expect(controller.value.composing.isValid, isFalse);
    });

    test('a second dead key replaces the waiting one', () {
      type('´^a');
      expect(controller.text, 'â');
    });

    test('backspace cancels a waiting dead key', () {
      type('´');
      expect(controller.text, '´');
      tap(const KeyboardAction.backspace());
      expect(controller.text, '');
    });

    test('space commits the standalone mark', () {
      type('´');
      tap(const KeyboardAction.space());
      expect(controller.text, '´');
      expect(controller.value.composing.isValid, isFalse);
    });

    test('space uses the standalone text of the dead key', () {
      final tilde = DeadKeyStage(
        combinations: const {
          '\u0303': {'a': 'ã', 'o': 'õ'},
        },
        standalone: const {'\u0303': '~'},
      );
      final tildeComposer = InputComposer(stages: [tilde]);
      addTearDown(tildeComposer.dispose);
      tildeComposer.applyEventToTarget(target, charEvent('\u0303'));
      tildeComposer.applyEventToTarget(
        target,
        actionEvent(const KeyboardAction.space()),
      );
      expect(controller.text, '~');
    });

    test('finish commits a waiting dead key', () {
      type('´');
      stage.finish(target);
      expect(controller.text, '´');
      expect(controller.value.composing.isValid, isFalse);
    });

    test('a cursor move ends the dead key and keeps its mark', () {
      type('´');
      tap(const KeyboardAction.arrowLeft());
      expect(controller.text, '´');
      type('a');
      expect(controller.text, 'a´');
    });

    test('an outside edit forgets the waiting dead key', () {
      type('´');
      controller.text = 'zzz';
      type('e');
      expect(controller.text, 'zzze');
    });

    test('a dead key keeps a composing word before it', () {
      controller.value = const TextEditingValue(
        text: 'hel',
        selection: TextSelection.collapsed(offset: 3),
        composing: TextRange(start: 0, end: 3),
      );
      type('´e');
      expect(controller.text, 'helé');
    });

    test('a dead key mid-word commits the word and starts at the cursor', () {
      controller.value = const TextEditingValue(
        text: 'hel',
        selection: TextSelection.collapsed(offset: 1),
        composing: TextRange(start: 0, end: 3),
      );
      type('´');
      expect(controller.text, 'h´el');
      expect(controller.value.composing, const TextRange(start: 1, end: 2));
      type('e');
      expect(controller.text, 'héel');
    });

    test('a dead key leaves no open range in a field without word work', () {
      final nameTarget = TextEditingControllerTarget(
        controller,
        hints: const TextTargetHints(inputType: TextInputType.name),
      );
      addTearDown(nameTarget.dispose);
      for (final key in '´e'.characters) {
        composer.applyEventToTarget(nameTarget, charEvent(key));
      }
      expect(controller.text, 'é');
      expect(controller.value.composing.isValid, isFalse);
    });

    test('finish leaves a range edited from outside alone', () {
      final fake = FakeTextTarget();
      addTearDown(fake.dispose);
      stage.handle(charEvent('´'), fake);
      fake.emitExternal(
        const TextEditingValue(
          text: 'other',
          composing: TextRange(start: 0, end: 5),
        ),
      );
      stage.finish(fake);
      expect(fake.calls.where((call) => call == 'finishComposing'), isEmpty);
    });

    test('it is a script composition stage', () {
      expect(stage.isScriptComposition, isTrue);
    });
  });
}
