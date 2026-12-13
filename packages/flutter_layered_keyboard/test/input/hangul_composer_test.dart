import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';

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
  group('Hangul composition in the default pipeline', () {
    late TextEditingController controller;
    late InputComposer composer;
    late TextEditingControllerTarget target;

    setUp(() {
      controller = TextEditingController();
      composer = InputComposer();
      target = TextEditingControllerTarget(controller);
    });

    tearDown(() {
      target.dispose();
      composer.dispose();
      controller.dispose();
    });

    void type(String text) {
      for (final value in text.split('')) {
        composer.applyEventToTarget(target, charEvent(value));
      }
    }

    void tap(KeyboardAction action) =>
        composer.applyEventToTarget(target, actionEvent(action));

    test('jamo compose into a syllable, still composing', () {
      type('ㅎㅏㄴ');
      expect(controller.text, '한');
      expect(controller.value.composing, const TextRange(start: 0, end: 1));
    });

    test('a following syllable starts after a final that cannot grow', () {
      type('ㅎㅏㄴㄱㅜㄱ');
      expect(controller.text, '한국');
      // The whole word being composed stays in the composing range,
      // as a Latin word does; only the last syllable is still open.
      expect(controller.value.composing, const TextRange(start: 0, end: 2));
    });

    test('two vowels form one compound medial', () {
      type('ㄱㅗㅏ');
      expect(controller.text, '과');
    });

    test('a vowel after a final moves the final to the next syllable', () {
      type('ㅇㅏㄴㅏ');
      expect(controller.text, '아나');
    });

    test('two finals form one compound final', () {
      type('ㅇㅣㄹㄱ');
      expect(controller.text, '읽');
    });

    test('a doubled consonant starts its syllable', () {
      type('ㅃㅏ');
      expect(controller.text, '빠');
    });

    test('backspace decomposes final, medial, then initial', () {
      type('ㅇㅣㄹㄱ');
      tap(const KeyboardAction.backspace());
      expect(controller.text, '일');
      tap(const KeyboardAction.backspace());
      expect(controller.text, '이');
      tap(const KeyboardAction.backspace());
      expect(controller.text, 'ㅇ');
      tap(const KeyboardAction.backspace());
      expect(controller.text, '');
      expect(controller.value.composing.isValid, isFalse);
    });

    test('backspace past a fresh syllable deletes the committed one whole', () {
      type('ㅎㅏㄴㄱ');
      expect(controller.text, '한ㄱ');
      tap(const KeyboardAction.backspace());
      expect(controller.text, '한');
      expect(controller.value.composing, TextRange.empty);
      tap(const KeyboardAction.backspace());
      expect(controller.text, '');
    });

    test('space commits the syllable', () {
      type('ㅎㅏㄴ');
      tap(const KeyboardAction.space());
      expect(controller.text, '한 ');
      expect(controller.value.composing, TextRange.empty);
    });

    test('Latin typing is untouched when nothing is composing', () {
      type('ab');
      expect(controller.text, 'ab');
      expect(controller.value.composing.isValid, isFalse);
    });

    test('a Latin composing word still extends by typing', () {
      controller.value = const TextEditingValue(
        text: 'hel',
        selection: TextSelection.collapsed(offset: 3),
        composing: TextRange(start: 0, end: 3),
      );
      type('l');
      expect(controller.text, 'hell');
      expect(controller.value.composing, const TextRange(start: 0, end: 4));
    });

    test('a Latin letter after jamo commits the syllable first', () {
      type('ㅎㅏㄴ');
      type('a');
      expect(controller.text, '한a');
      expect(controller.value.composing.isValid, isFalse);
    });
  });
}
