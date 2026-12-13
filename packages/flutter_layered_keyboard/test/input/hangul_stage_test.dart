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
  group('HangulStage in InputComposer', () {
    late TextEditingController controller;
    late InputComposer composer;
    late TextEditingControllerTarget target;

    setUp(() {
      controller = TextEditingController();
      composer = InputComposer(stages: [HangulStage()]);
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

  test('a plain composer does not compose Hangul', () {
    final controller = TextEditingController();
    final composer = InputComposer();
    final target = TextEditingControllerTarget(controller);
    addTearDown(() {
      target.dispose();
      composer.dispose();
      controller.dispose();
    });
    for (final value in 'ㅎㅏㄴ'.split('')) {
      composer.applyEventToTarget(target, charEvent(value));
    }
    expect(controller.text, 'ㅎㅏㄴ');
  });

  test('the Korean language carries its Hangul stage', () {
    final korean = KeyboardLanguage.builtIns.singleWhere(
      (language) => language.id == 'ko',
    );
    expect(korean.createInputStages(), [isA<HangulStage>()]);

    final controller = TextEditingController();
    final target = TextEditingControllerTarget(controller);
    final keyboard = LayeredKeyboardController(keymap: KoreanKeymap.standard);
    addTearDown(() {
      keyboard.dispose();
      target.dispose();
      controller.dispose();
    });
    keyboard.attachTarget(target, language: korean);
    for (final value in 'ㅎㅏㄴ'.split('')) {
      keyboard.tapBinding(KeyBinding.character(value));
    }
    expect(controller.text, '한');
  });

  test('a language\'s stages keep the default composing stage behind them', () {
    final language = KeyboardLanguage(
      id: 'xx',
      name: 'Passing',
      createInputStages: () => [_PassingStage()],
    );
    final controller = TextEditingController();
    final target = TextEditingControllerTarget(controller);
    final keyboard = LayeredKeyboardController(keymap: UsEnKeymap.standard);
    addTearDown(() {
      keyboard.dispose();
      target.dispose();
      controller.dispose();
    });
    keyboard.attachTarget(target, language: language);
    controller.value = const TextEditingValue(
      text: 'hel',
      selection: TextSelection.collapsed(offset: 3),
      composing: TextRange(start: 0, end: 3),
    );

    keyboard.tapBinding(KeyBinding.character('l'));

    expect(controller.text, 'hell');
    expect(controller.value.composing, const TextRange(start: 0, end: 4));
  });
}

/// A language stage that consumes nothing.
class _PassingStage implements InputStage {
  @override
  bool handle(LayeredKeyboardEvent event, TextTarget target) => false;

  @override
  void reset() {}

  @override
  void dispose() {}
}
