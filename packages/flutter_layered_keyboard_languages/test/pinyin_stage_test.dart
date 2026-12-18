import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard_languages/flutter_layered_keyboard_languages.dart';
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
  group('PinyinStage in InputComposer', () {
    late TextEditingController controller;
    late InputComposer composer;
    late TextEditingControllerTarget target;

    setUp(() {
      controller = TextEditingController();
      composer = InputComposer(stages: [PinyinStage()]);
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

    test('a digit marks the tone of the syllable', () {
      for (final (keys, expected) in [
        ('ma1', 'mā'),
        ('ma2', 'má'),
        ('ma3', 'mǎ'),
        ('ma4', 'mà'),
        ('ma5', 'ma'),
        ('ma0', 'ma'),
      ]) {
        controller.clear();
        type(keys);
        expect(controller.text, expected, reason: keys);
      }
    });

    test('v types ü and takes its tone', () {
      type('lv4');
      expect(controller.text, 'lǜ');
      controller.clear();
      type('nv3');
      expect(controller.text, 'nǚ');
    });

    test('v after j, q, x or y is u', () {
      for (final (keys, expected) in [
        ('jv4', 'jù'),
        ('qv4', 'qù'),
        ('xv4', 'xù'),
        ('yv4', 'yù'),
        ('jV4', 'jÙ'),
      ]) {
        controller.clear();
        type(keys);
        expect(controller.text, expected, reason: keys);
      }
    });

    test('v converts when a new range starts mid-text', () {
      controller.value = const TextEditingValue(
        text: 'xab',
        selection: TextSelection.collapsed(offset: 1),
        composing: TextRange(start: 0, end: 3),
      );
      type('v');
      expect(controller.text, 'xuab');
      expect(controller.value.composing, const TextRange(start: 1, end: 2));
      controller.value = const TextEditingValue(
        text: 'lab',
        selection: TextSelection.collapsed(offset: 1),
        composing: TextRange(start: 0, end: 3),
      );
      type('v');
      expect(controller.text, 'lüab');
    });

    test('a later syllable keeps the earlier tone', () {
      for (final (keys, expected) in [
        ('xi1an1', 'xīān'),
        ('nv3er2', 'nǚér'),
        ('di4er4', 'dìèr'),
      ]) {
        controller.clear();
        type(keys);
        expect(controller.text, expected, reason: keys);
      }
    });

    test('punctuation commits the pinyin', () {
      for (final (keys, expected) in [
        ('ni3.', 'nǐ.'),
        ('ni3,', 'nǐ,'),
        ('ni3!', 'nǐ!'),
        ('ni3?', 'nǐ?'),
      ]) {
        controller.clear();
        type(keys);
        expect(controller.text, expected, reason: keys);
        expect(controller.value.composing.isValid, isFalse, reason: keys);
      }
    });

    test('the mark follows pinyin vowel priority', () {
      for (final (keys, expected) in [
        ('liu2', 'liú'),
        ('hui4', 'huì'),
        ('xue2', 'xué'),
        ('xiong1', 'xiōng'),
        ('zhuang1', 'zhuāng'),
        ('gui4', 'guì'),
      ]) {
        controller.clear();
        type(keys);
        expect(controller.text, expected, reason: keys);
      }
    });

    test('several syllables in one word keep their own tones', () {
      type('ni3hao3');
      expect(controller.text, 'nǐhǎo');
    });

    test('a later digit replaces an earlier mark', () {
      for (final (keys, expected) in [
        ('ni23', 'nǐ'),
        ('hao34', 'hào'),
        ('bai12', 'bái'),
        ('lei41', 'lēi'),
        ('kou13', 'kǒu'),
      ]) {
        controller.clear();
        type(keys);
        expect(controller.text, expected, reason: keys);
      }
    });

    test('a digit with no vowel types itself', () {
      type('2');
      expect(controller.text, '2');
    });

    test('an apostrophe separates syllables', () {
      type("xi'an1");
      expect(controller.text, "xi'ān");
    });

    test('backspace removes the marked vowel whole', () {
      type('ni3');
      tap(const KeyboardAction.backspace());
      expect(controller.text, 'n');
    });

    test('space commits the pinyin', () {
      type('ni3');
      tap(const KeyboardAction.space());
      expect(controller.text, 'nǐ ');
      expect(controller.value.composing.isValid, isFalse);
    });

    test('composes through the language behind the default stage', () {
      final keyboard = LayeredKeyboardController(
        keymap: KeyboardLanguages.chinese.resolvedTextKeymap!,
      );
      final field = TextEditingController();
      final fieldTarget = TextEditingControllerTarget(field);
      addTearDown(() {
        keyboard.dispose();
        fieldTarget.dispose();
        field.dispose();
      });
      keyboard.attachTarget(fieldTarget, language: KeyboardLanguages.chinese);
      for (final value in 'ni3hao3'.characters) {
        keyboard.tapBinding(KeyBinding.character(value));
      }
      expect(field.text, 'nǐhǎo');
    });

    test('it is a script composition stage', () {
      expect(PinyinStage().isScriptComposition, isTrue);
    });
  });
}
