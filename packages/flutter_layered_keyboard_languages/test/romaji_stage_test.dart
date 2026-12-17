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
  group('RomajiStage in InputComposer', () {
    late TextEditingController controller;
    late InputComposer composer;
    late TextEditingControllerTarget target;

    setUp(() {
      controller = TextEditingController();
      composer = InputComposer(stages: [RomajiStage()]);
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

    test('basic syllables convert', () {
      for (final (romaji, kana) in [
        ('ka', 'か'),
        ('shi', 'し'),
        ('si', 'し'),
        ('tsu', 'つ'),
        ('chi', 'ち'),
        ('fu', 'ふ'),
        ('ji', 'じ'),
        ('wo', 'を'),
      ]) {
        controller.clear();
        type(romaji);
        expect(controller.text, kana, reason: romaji);
      }
    });

    test('digraphs convert', () {
      for (final (romaji, kana) in [
        ('sha', 'しゃ'),
        ('nya', 'にゃ'),
        ('kyo', 'きょ'),
        ('cha', 'ちゃ'),
        ('ryu', 'りゅ'),
      ]) {
        controller.clear();
        type(romaji);
        expect(controller.text, kana, reason: romaji);
      }
    });

    test('a doubled consonant is a small tsu', () {
      type('kka');
      expect(controller.text, 'っか');
    });

    test('n before a consonant is ん', () {
      type('honka');
      expect(controller.text, 'ほんか');
    });

    test('nn and n with an apostrophe are ん', () {
      type('nn');
      tap(const KeyboardAction.space());
      expect(controller.text, 'ん ');
      controller.clear();
      type("n'ya");
      expect(controller.text, 'んや');
    });

    test('a waiting n becomes ん on commit', () {
      type('n');
      expect(controller.text, 'n');
      tap(const KeyboardAction.space());
      expect(controller.text, 'ん ');
    });

    test('a partial spelling waits for its next letter', () {
      type('k');
      expect(controller.text, 'k');
      type('a');
      expect(controller.text, 'か');
    });

    test('small kana spellings convert', () {
      type('xtu');
      expect(controller.text, 'っ');
      controller.clear();
      type('xya');
      expect(controller.text, 'ゃ');
    });

    test('the long vowel mark types with a hyphen', () {
      type('ka-');
      expect(controller.text, 'かー');
    });

    test('uppercase romaji converts too', () {
      type('KA');
      expect(controller.text, 'か');
    });

    test('a whole word converts', () {
      type('nihongo');
      expect(controller.text, 'にほんご');
    });

    test('a kana key extends the composing word', () {
      type('か');
      expect(controller.text, 'か');
    });

    test('nn before a vowel keeps the second n for the next syllable', () {
      type('konnichiha');
      expect(controller.text, 'こんにちは');
      controller.clear();
      type('honnya');
      expect(controller.text, 'ほんにゃ');
      controller.clear();
      type('anna');
      expect(controller.text, 'あんな');
    });

    test('punctuation settles a waiting n', () {
      type('hon.');
      expect(controller.text, 'ほん.');
    });

    test('typing inside an open word inserts the converted letter', () {
      controller.value = const TextEditingValue(
        text: 'ka',
        selection: TextSelection.collapsed(offset: 1),
        composing: TextRange(start: 0, end: 2),
      );
      type('a');
      expect(controller.text, 'kあa');
    });

    test('composes through the language behind the default stage', () {
      final keyboard = LayeredKeyboardController(
        keymap: KeyboardLanguages.japanese.resolvedTextKeymap!,
      );
      final field = TextEditingController();
      final fieldTarget = TextEditingControllerTarget(field);
      addTearDown(() {
        keyboard.dispose();
        fieldTarget.dispose();
        field.dispose();
      });
      keyboard.attachTarget(fieldTarget, language: KeyboardLanguages.japanese);
      for (final value in 'konnichiha'.characters) {
        keyboard.tapBinding(KeyBinding.character(value));
      }
      expect(field.text, 'こんにちは');
    });

    test('backspace removes one character', () {
      type('k');
      tap(const KeyboardAction.backspace());
      expect(controller.text, '');
    });

    test('it is a script composition stage', () {
      expect(RomajiStage().isScriptComposition, isTrue);
    });
  });
}
