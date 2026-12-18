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
  group('TelexStage in InputComposer', () {
    late TextEditingController controller;
    late InputComposer composer;
    late TextEditingControllerTarget target;

    setUp(() {
      controller = TextEditingController();
      composer = InputComposer(stages: [TelexStage()]);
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

    test('tone keys add the five Vietnamese tones', () {
      for (final (keys, expected) in [
        ('as', 'á'),
        ('af', 'à'),
        ('ar', 'ả'),
        ('ax', 'ã'),
        ('aj', 'ạ'),
      ]) {
        controller.clear();
        type(keys);
        expect(controller.text, expected, reason: keys);
      }
    });

    test('a doubled tone key undoes the tone and types the key', () {
      type('ass');
      expect(controller.text, 'as');
      controller.clear();
      type('off');
      expect(controller.text, 'of');
    });

    test('z removes the tone without typing itself', () {
      type('asz');
      expect(controller.text, 'a');
      controller.clear();
      type('afz');
      expect(controller.text, 'a');
    });

    test('a doubled quality key undoes its mark and types the key', () {
      for (final (keys, expected) in [
        ('aww', 'aw'),
        ('oww', 'ow'),
        ('uww', 'uw'),
        ('seee', 'see'),
        ('tooo', 'too'),
        ('ddd', 'dd'),
        ('add', 'add'),
        ('noww', 'now'),
        ('saww', 'saw'),
        ('wood', 'wood'),
        ('window', 'window'),
      ]) {
        controller.clear();
        type(keys);
        expect(controller.text, expected, reason: keys);
      }
    });

    test('a standalone w is ư', () {
      for (final (keys, expected) in [
        ('w', 'ư'),
        ('W', 'Ư'),
        ('tw', 'tư'),
        ('nw', 'nư'),
        ('chw', 'chư'),
        ('trwong', 'trương'),
      ]) {
        controller.clear();
        type(keys);
        expect(controller.text, expected, reason: keys);
      }
    });

    test('a doubled vowel marks late, across a final consonant', () {
      for (final (keys, expected) in [
        ('tana', 'tân'),
        ('tiene', 'tiên'),
        ('viete', 'viêt'),
        ('khongo', 'không'),
        ('dangd', 'đang'),
      ]) {
        controller.clear();
        type(keys);
        expect(controller.text, expected, reason: keys);
      }
    });

    test('w horns the u before another vowel', () {
      for (final (keys, expected) in [
        ('muoiw', 'mươi'),
        ('nguoiwf', 'người'),
        ('huouw', 'hươu'),
        ('muaw', 'mưa'),
      ]) {
        controller.clear();
        type(keys);
        expect(controller.text, expected, reason: keys);
      }
    });

    test('qu and non-adjacent vowels keep their marks apart', () {
      type('quow');
      expect(controller.text, 'quơ');
      controller.clear();
      type('tutow');
      expect(controller.text, 'tutơ');
    });

    test('a g before a non-i is not a gi glide', () {
      type('gniaf');
      expect(controller.text, 'gnìa');
    });

    test('punctuation and digits commit the word', () {
      for (final (keys, expected) in [
        ('as.', 'á.'),
        ('as,', 'á,'),
        ('as!', 'á!'),
        ('as?', 'á?'),
        ('as1', 'á1'),
      ]) {
        controller.clear();
        type(keys);
        expect(controller.text, expected, reason: keys);
        expect(controller.value.composing.isValid, isFalse, reason: keys);
      }
    });

    test('a tone replaces an earlier one', () {
      type('asf');
      expect(controller.text, 'à');
    });

    test('a tone before a final consonant lands on the last vowel', () {
      type('hoans');
      expect(controller.text, 'hoán');
    });

    test(
      'a tone without a final consonant lands on the second-to-last vowel',
      () {
        type('hoas');
        expect(controller.text, 'hóa');
      },
    );

    test('qu and gi keep their glide out of the tone position', () {
      type('quys');
      expect(controller.text, 'quý');
      controller.clear();
      type('giaf');
      expect(controller.text, 'già');
      controller.clear();
      type('gif');
      expect(controller.text, 'gì');
    });

    test('marked vowels take the tone first', () {
      type('tieengs');
      expect(controller.text, 'tiếng');
    });

    test('doubled letters and w add the Vietnamese marks', () {
      for (final (keys, expected) in [
        ('aa', 'â'),
        ('ee', 'ê'),
        ('oo', 'ô'),
        ('aw', 'ă'),
        ('ow', 'ơ'),
        ('uw', 'ư'),
        ('uow', 'ươ'),
        ('dd', 'đ'),
      ]) {
        controller.clear();
        type(keys);
        expect(controller.text, expected, reason: keys);
      }
    });

    test('a full Telex word composes', () {
      type('dduowngf');
      expect(controller.text, 'đường');
      controller.clear();
      type('Vieetj');
      expect(controller.text, 'Việt');
    });

    test('ordinary words type as themselves', () {
      type('hello');
      expect(controller.text, 'hello');
    });

    test('a key with nothing to change is typed', () {
      type('s');
      expect(controller.text, 's');
    });

    test('space commits the word', () {
      type('as');
      tap(const KeyboardAction.space());
      expect(controller.text, 'á ');
      expect(controller.value.composing.isValid, isFalse);
    });

    test('a tone moves to its canonical vowel when letters follow', () {
      type('hoasn');
      expect(controller.text, 'hoán');
      controller.clear();
      type('hoans');
      expect(controller.text, 'hoán');
      controller.clear();
      type('tieseng');
      expect(controller.text, 'tiếng');
    });

    test('backspace moves the tone back', () {
      type('hoasn');
      tap(const KeyboardAction.backspace());
      expect(controller.text, 'hóa');
    });

    test('composes through the language behind the default stage', () {
      final keyboard = LayeredKeyboardController(
        keymap: KeyboardLanguages.vietnamese.resolvedTextKeymap!,
      );
      final field = TextEditingController();
      final fieldTarget = TextEditingControllerTarget(field);
      addTearDown(() {
        keyboard.dispose();
        fieldTarget.dispose();
        field.dispose();
      });
      keyboard.attachTarget(
        fieldTarget,
        language: KeyboardLanguages.vietnamese,
      );
      for (final value in 'tieengs'.characters) {
        keyboard.tapBinding(KeyBinding.character(value));
      }
      expect(field.text, 'tiếng');
    });

    test('backspace removes the last composed letter', () {
      type('as');
      tap(const KeyboardAction.backspace());
      expect(controller.text, '');
    });

    test('it is a script composition stage', () {
      expect(TelexStage().isScriptComposition, isTrue);
    });
  });
}
