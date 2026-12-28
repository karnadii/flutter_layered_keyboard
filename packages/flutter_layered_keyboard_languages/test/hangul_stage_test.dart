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

    test('lone vowels form compounds and decompose on backspace', () {
      for (final (jamo, compound, first) in [
        ('ㅗㅏ', 'ㅘ', 'ㅗ'),
        ('ㅗㅐ', 'ㅙ', 'ㅗ'),
        ('ㅗㅣ', 'ㅚ', 'ㅗ'),
        ('ㅜㅓ', 'ㅝ', 'ㅜ'),
        ('ㅜㅔ', 'ㅞ', 'ㅜ'),
        ('ㅜㅣ', 'ㅟ', 'ㅜ'),
        ('ㅡㅣ', 'ㅢ', 'ㅡ'),
      ]) {
        controller.clear();
        type(jamo);
        expect(controller.text, compound, reason: jamo);
        tap(const KeyboardAction.backspace());
        expect(controller.text, first, reason: jamo);
      }
    });

    test('backspace decomposes a syllable medial step by step', () {
      type('ㄱㅗㅏ');
      expect(controller.text, '과');
      tap(const KeyboardAction.backspace());
      expect(controller.text, '고');
      tap(const KeyboardAction.backspace());
      expect(controller.text, 'ㄱ');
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

    test('a Latin composing word is left to the next stage', () {
      final stage = HangulStage();
      addTearDown(stage.dispose);
      controller.value = const TextEditingValue(
        text: 'hel',
        selection: TextSelection.collapsed(offset: 3),
        composing: TextRange(start: 0, end: 3),
      );
      expect(stage.handle(charEvent('l'), target), isFalse);
      expect(controller.text, 'hel');
      expect(controller.value.composing, const TextRange(start: 0, end: 3));
    });

    test('a jamo after Latin composing text starts a Hangul range', () {
      controller.value = const TextEditingValue(
        text: 'hi',
        selection: TextSelection.collapsed(offset: 2),
        composing: TextRange(start: 0, end: 2),
      );
      type('ㅎㅏ');
      expect(controller.text, 'hi하');
      expect(controller.value.composing, const TextRange(start: 2, end: 3));
    });

    test('a Latin letter after jamo commits the syllable first', () {
      type('ㅎㅏㄴ');
      type('a');
      expect(controller.text, '한a');
      expect(controller.value.composing.isValid, isFalse);
    });
  });

  group('HangulStage script fields', () {
    late InputComposer composer;
    late TextEditingController controller;

    setUp(() {
      composer = InputComposer(stages: [HangulStage()]);
      controller = TextEditingController();
    });

    tearDown(() {
      composer.dispose();
      controller.dispose();
    });

    void type(TextEditingControllerTarget target, String text) {
      for (final value in text.split('')) {
        composer.applyEventToTarget(target, charEvent(value));
      }
    }

    for (final (field, hints) in [
      ('name', const TextTargetHints(inputType: TextInputType.name)),
      (
        'street address',
        const TextTargetHints(inputType: TextInputType.streetAddress),
      ),
      ('autocorrect off', const TextTargetHints(isAutocorrectEnabled: false)),
    ]) {
      test('composes in a $field field', () {
        final target = TextEditingControllerTarget(controller, hints: hints);
        addTearDown(target.dispose);

        type(target, 'ㅎㅏㄴ');

        expect(controller.text, '한');
        expect(controller.value.composing, const TextRange(start: 0, end: 1));
      });
    }

    test('stays off in an obscured password field', () {
      final target = TextEditingControllerTarget(
        controller,
        hints: const TextTargetHints(
          inputType: TextInputType.visiblePassword,
          isObscured: true,
        ),
      );
      addTearDown(target.dispose);

      type(target, 'ㅎㅏㄴ');

      expect(controller.text, 'ㅎㅏㄴ');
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
    final korean = KeyboardLanguages.korean;
    expect(korean.createInputStages(), [isA<HangulStage>()]);

    final controller = TextEditingController();
    final target = TextEditingControllerTarget(controller);
    final keyboard = LayeredKeyboardController(
      keymap: korean.resolvedTextKeymap!,
    );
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

  test('composes ㅗ+ㅣ into ㅚ and ㅜ+ㅣ into ㅟ', () {
    final stage = KeyboardLanguages.korean.createInputStages().single;
    final composer = InputComposer(stages: [stage]);
    final controller = TextEditingController();
    final target = TextEditingControllerTarget(controller);
    addTearDown(() {
      composer.dispose();
      target.dispose();
      controller.dispose();
    });

    for (final jamo in 'ㄱㅗㅣ'.split('')) {
      composer.handle(
        LayeredKeyboardEvent(
          type: LayeredKeyboardEventType.keyTap,
          binding: KeyBinding.character(jamo),
          layerName: 'default',
          character: jamo,
        ),
        target,
      );
    }
    expect(controller.text, '괴');

    composer.handle(
      const LayeredKeyboardEvent(
        type: LayeredKeyboardEventType.keyTap,
        binding: KeyBinding(action: KeyboardAction.space()),
        layerName: 'default',
      ),
      target,
    );

    for (final jamo in 'ㄱㅜㅣ'.split('')) {
      composer.handle(
        LayeredKeyboardEvent(
          type: LayeredKeyboardEventType.keyTap,
          binding: KeyBinding.character(jamo),
          layerName: 'default',
          character: jamo,
        ),
        target,
      );
    }
    expect(controller.text, '괴 귀');
  });

  test('switching the language finishes a real Hangul composition', () {
    final keyboard = LayeredKeyboardController(
      keymap: KeyboardLanguages.korean.resolvedTextKeymap!,
    );
    final controller = TextEditingController();
    final target = TextEditingControllerTarget(controller);
    addTearDown(() {
      keyboard.dispose();
      target.dispose();
      controller.dispose();
    });
    final attachment = keyboard.attachTarget(
      target,
      language: KeyboardLanguages.korean,
    );
    for (final jamo in 'ㅎㅏㄴ'.split('')) {
      keyboard.tapBinding(KeyBinding.character(jamo));
    }
    expect(controller.text, '한');
    expect(controller.value.composing.isValid, isTrue);

    attachment.setLanguage(KeyboardLanguage.usEnglish);

    expect(controller.text, '한');
    expect(controller.value.composing.isValid, isFalse);
  });

  test('splits compound final ㄾ before a vowel into ㄹ and ㅌ', () {
    final stage = KeyboardLanguages.korean.createInputStages().single;
    final composer = InputComposer(stages: [stage]);
    final controller = TextEditingController();
    final target = TextEditingControllerTarget(controller);
    addTearDown(() {
      composer.dispose();
      target.dispose();
      controller.dispose();
    });

    for (final jamo in 'ㅎㅏㄹㅌㅏ'.split('')) {
      composer.handle(
        LayeredKeyboardEvent(
          type: LayeredKeyboardEventType.keyTap,
          binding: KeyBinding.character(jamo),
          layerName: 'default',
          character: jamo,
        ),
        target,
      );
    }
    expect(controller.text, '할타');
  });

  test(
    'ignores out-of-range and reversed composing ranges without throwing',
    () {
      final stage = KeyboardLanguages.korean.createInputStages().single;
      final target = FakeTextTarget(
        value: const TextEditingValue(
          text: 'hi',
          selection: TextSelection.collapsed(offset: 2),
          composing: TextRange(start: 0, end: 10),
        ),
      );
      addTearDown(() {
        stage.dispose();
        target.dispose();
      });

      expect(
        () => stage.handle(
          const LayeredKeyboardEvent(
            type: LayeredKeyboardEventType.keyTap,
            binding: KeyBinding(action: KeyboardAction.character('x')),
            layerName: 'default',
            character: 'x',
          ),
          target,
        ),
        returnsNormally,
      );

      target.emitExternal(
        const TextEditingValue(
          text: 'hi',
          selection: TextSelection.collapsed(offset: 2),
          composing: TextRange(start: 2, end: 1),
        ),
      );
      expect(
        () => stage.handle(
          const LayeredKeyboardEvent(
            type: LayeredKeyboardEventType.keyTap,
            binding: KeyBinding(action: KeyboardAction.backspace()),
            layerName: 'default',
          ),
          target,
        ),
        returnsNormally,
      );
    },
  );
}

/// A language stage that consumes nothing and records lifecycle calls.
final class _PassingStage extends InputStage {
  @override
  bool handle(LayeredKeyboardEvent event, TextTarget target) => false;

  @override
  void reset() {}

  @override
  void dispose() {}
}
