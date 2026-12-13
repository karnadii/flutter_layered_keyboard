import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';

import '../input/fake_text_target.dart';

LayeredKeyboardEvent keyEvent(
  KeyboardAction action, {
  String? character,
  bool isCapsLocked = false,
  LayeredKeyboardEventType type = LayeredKeyboardEventType.keyTap,
}) => LayeredKeyboardEvent(
  type: type,
  binding: KeyBinding(action: action),
  layerName: 'default',
  character: character,
  isCapsLocked: isCapsLocked,
);

LayeredKeyboardEvent char(String value) =>
    keyEvent(KeyboardAction.character(value), character: value);

LayeredKeyboardEvent space() => keyEvent(const KeyboardAction.space());

void typeText(InputComposer composer, TextTarget target, String text) {
  for (final value in text.split('')) {
    composer.handle(char(value), target);
  }
}

void main() {
  late TextEditingController controller;
  late TextEditingControllerTarget target;
  late InputComposer composer;

  void start({
    TextTargetHints hints = const TextTargetHints(),
    bool enableDoubleSpacePeriod = false,
    WordComposer? wordComposer,
    DateTime Function()? clock,
  }) {
    final text = TextEditingController();
    final textTarget = TextEditingControllerTarget(text, hints: hints);
    controller = text;
    target = textTarget;
    composer = InputComposer(
      enableDoubleSpacePeriod: enableDoubleSpacePeriod,
      wordComposer: wordComposer,
      clock: clock,
    );
    addTearDown(() {
      textTarget.dispose();
      text.dispose();
    });
  }

  group('macro expansion', () {
    test('a macro sequence types each step in order', () {
      start();
      composer.handle(
        keyEvent(
          const KeyboardAction.macroSequence([
            KeyboardAction.character('a'),
            KeyboardAction.character('b'),
          ]),
        ),
        target,
      );
      expect(controller.text, 'ab');
    });

    test('nested sequences are flattened', () {
      start();
      composer.handle(
        keyEvent(
          const KeyboardAction.macroSequence([
            KeyboardAction.character('a'),
            KeyboardAction.macroSequence([
              KeyboardAction.character('b'),
              KeyboardAction.character('c'),
            ]),
          ]),
        ),
        target,
      );
      expect(controller.text, 'abc');
    });

    test('the whole macro reaches the controller once', () {
      start();
      var notifications = 0;
      controller.addListener(() => notifications++);
      composer.handle(
        keyEvent(
          const KeyboardAction.macroSequence([
            KeyboardAction.character('a'),
            KeyboardAction.character('b'),
            KeyboardAction.character('c'),
          ]),
        ),
        target,
      );
      expect(notifications, 1);
    });

    test('a macro keeps the layer and character of its steps', () {
      start();
      composer.handle(
        const LayeredKeyboardEvent(
          type: LayeredKeyboardEventType.keyTap,
          binding: KeyBinding(
            action: KeyboardAction.macroSequence([
              KeyboardAction.character('x'),
            ]),
          ),
          layerName: 'symbols',
        ),
        target,
      );
      expect(controller.text, 'x');
    });
  });

  group('double-space period', () {
    test('two spaces after a word become a period and a space', () {
      var now = DateTime(2024, 1, 1, 12);
      start(enableDoubleSpacePeriod: true, clock: () => now);
      typeText(composer, target, 'hello');
      composer.handle(space(), target);
      now = now.add(const Duration(milliseconds: 100));
      composer.handle(space(), target);
      expect(controller.text, 'hello. ');
      expect(controller.selection, const TextSelection.collapsed(offset: 7));
    });

    test('a slow second space stays a space', () {
      var now = DateTime(2024, 1, 1, 12);
      start(enableDoubleSpacePeriod: true, clock: () => now);
      typeText(composer, target, 'hello');
      composer.handle(space(), target);
      now = now.add(const Duration(milliseconds: 400));
      composer.handle(space(), target);
      expect(controller.text, 'hello  ');
    });

    test('a key repeat does not arm the period', () {
      var now = DateTime(2024, 1, 1, 12);
      start(enableDoubleSpacePeriod: true, clock: () => now);
      typeText(composer, target, 'hello');
      composer.handle(
        keyEvent(
          const KeyboardAction.space(),
          type: LayeredKeyboardEventType.keyRepeat,
        ),
        target,
      );
      now = now.add(const Duration(milliseconds: 100));
      composer.handle(space(), target);
      expect(controller.text, 'hello  ');
    });

    test('an outside edit between spaces starts over', () async {
      var now = DateTime(2024, 1, 1, 12);
      start(enableDoubleSpacePeriod: true, clock: () => now);
      typeText(composer, target, 'hello');
      composer.handle(space(), target);
      // Same text and cursor, so only the change itself tells them apart.
      controller.value = controller.value.copyWith(
        composing: const TextRange(start: 0, end: 1),
      );
      await pumpEventQueue();
      now = now.add(const Duration(milliseconds: 100));
      composer.handle(space(), target);
      expect(controller.text, 'hello  ');
    });

    test('a moved cursor between spaces starts over', () {
      var now = DateTime(2024, 1, 1, 12);
      start(enableDoubleSpacePeriod: true, clock: () => now);
      typeText(composer, target, 'hello');
      composer.handle(space(), target);
      controller.selection = const TextSelection.collapsed(offset: 1);
      now = now.add(const Duration(milliseconds: 100));
      composer.handle(space(), target);
      expect(controller.text, 'h ello ');
    });

    test('a selection is replaced, not completed', () {
      var now = DateTime(2024, 1, 1, 12);
      start(enableDoubleSpacePeriod: true, clock: () => now);
      controller.value = const TextEditingValue(
        text: 'hello ',
        selection: TextSelection(baseOffset: 2, extentOffset: 5),
      );
      composer.handle(space(), target);
      now = now.add(const Duration(milliseconds: 100));
      composer.handle(space(), target);
      expect(controller.text, 'he.  ');
    });

    for (final (name, hints) in <(String, TextTargetHints)>[
      ('obscured', const TextTargetHints(isObscured: true)),
      ('autocorrect off', const TextTargetHints(isAutocorrectEnabled: false)),
      ('email', const TextTargetHints(inputType: TextInputType.emailAddress)),
      ('url', const TextTargetHints(inputType: TextInputType.url)),
      ('number', const TextTargetHints(inputType: TextInputType.number)),
    ]) {
      test('$name fields keep both spaces', () {
        var now = DateTime(2024, 1, 1, 12);
        start(hints: hints, enableDoubleSpacePeriod: true, clock: () => now);
        typeText(composer, target, 'hello');
        composer.handle(space(), target);
        now = now.add(const Duration(milliseconds: 100));
        composer.handle(space(), target);
        expect(controller.text, 'hello  ');
      });
    }
  });

  group('auto-capitalization hint', () {
    bool? shiftAfter(
      String before,
      String after, {
      int? beforeCursor,
      int? afterCursor,
      KeyboardAction action = const KeyboardAction.character('a'),
      TextCapitalization textCapitalization = TextCapitalization.sentences,
      bool isCapsLocked = false,
    }) {
      final event = keyEvent(action, isCapsLocked: isCapsLocked);
      return composer.shiftFor(
        event,
        before: TextEditingValue(
          text: before,
          selection: TextSelection.collapsed(
            offset: beforeCursor ?? before.length,
          ),
        ),
        after: TextEditingValue(
          text: after,
          selection: TextSelection.collapsed(
            offset: afterCursor ?? after.length,
          ),
        ),
        textCapitalization: textCapitalization,
      );
    }

    test('the start of the text is capitalized', () {
      start();
      expect(shiftAfter('', ''), isTrue);
    });

    test('a word in progress is not', () {
      start();
      expect(shiftAfter('h', 'hi'), isFalse);
    });

    test('a new sentence after a period and space is', () {
      start();
      expect(shiftAfter('Hi.', 'Hi. '), isTrue);
    });

    test('a bare period keeps lowercase', () {
      start();
      expect(shiftAfter('example.', 'example.c'), isFalse);
    });

    test('none and characters modes', () {
      start();
      expect(
        shiftAfter('', 'a', textCapitalization: TextCapitalization.none),
        isNull,
      );
      expect(
        shiftAfter(
          'a',
          'ab',
          textCapitalization: TextCapitalization.characters,
        ),
        isTrue,
      );
    });

    test('Caps Lock leaves Shift alone', () {
      start();
      expect(shiftAfter('a', 'ab', isCapsLocked: true), isNull);
    });

    test('Shift, Caps Lock and modifiers are never overridden', () {
      start();
      for (final action in const [
        KeyboardAction.shift(),
        KeyboardAction.capsLock(),
        KeyboardAction.modifier(ModifierType.ctrl),
      ]) {
        expect(shiftAfter('', '', action: action), isNull);
      }
    });

    test('moving the cursor only releases a capital', () {
      start();
      expect(
        shiftAfter(
          'Hi. ',
          'Hi. ',
          beforeCursor: 4,
          afterCursor: 2,
          action: const KeyboardAction.arrowLeft(),
        ),
        isFalse,
      );
      expect(
        shiftAfter(
          'hi',
          'hi',
          beforeCursor: 2,
          afterCursor: 1,
          action: const KeyboardAction.arrowLeft(),
        ),
        isNull,
      );
    });
  });

  group('word stage', () {
    test('typing extends the composing word', () {
      start();
      target.setComposing('te');
      composer.handle(char('x'), target);
      expect(controller.text, 'tex');
      expect(controller.value.composing, const TextRange(start: 0, end: 3));
    });

    test('backspace shortens it', () {
      start();
      target.setComposing('tex');
      composer.handle(keyEvent(const KeyboardAction.backspace()), target);
      expect(controller.text, 'te');
      expect(controller.value.composing, const TextRange(start: 0, end: 2));
    });

    test('a separator ends it and types as usual', () {
      start();
      target.setComposing('te');
      composer.handle(space(), target);
      expect(controller.text, 'te ');
      expect(controller.value.composing, TextRange.empty);
    });

    test('a cursor outside it ends it before editing', () {
      start();
      target.setComposing('te');
      controller.selection = const TextSelection.collapsed(offset: 0);
      composer.handle(char('x'), target);
      expect(controller.text, 'xte');
      expect(controller.value.composing, TextRange.empty);
    });
  });

  group('word composer plug-in', () {
    late _RecordingWordComposer words;

    setUp(() => words = _RecordingWordComposer());

    test('replaces the word stage', () {
      start(wordComposer: words);
      composer.handle(char('a'), target);
      expect(words.handled, 1);
    });

    test('is not called for obscured, non-autocorrect or non-prose fields', () {
      for (final hints in const [
        TextTargetHints(isObscured: true),
        TextTargetHints(isAutocorrectEnabled: false),
        TextTargetHints(inputType: TextInputType.emailAddress),
        TextTargetHints(inputType: TextInputType.number),
      ]) {
        start(hints: hints, wordComposer: words);
        composer.handle(char('a'), target);
        expect(words.handled, 0, reason: '$hints');
        expect(controller.text, 'a');
        target.dispose();
      }
    });

    test('Shift, Caps Lock and layers keep the word', () {
      start(wordComposer: words);
      composer.handle(char('a'), target);
      final resets = words.resets;
      for (final action in const [
        KeyboardAction.shift(),
        KeyboardAction.capsLock(),
        KeyboardAction.layerTo('symbols'),
      ]) {
        composer.handle(keyEvent(action), target);
      }
      expect(words.resets, resets);
    });

    test('undo, redo and dismissal end the word', () {
      start(wordComposer: words);
      composer.handle(char('a'), target);
      for (final action in const [
        KeyboardAction.undo(),
        KeyboardAction.redo(),
        KeyboardAction.dismissKeyboard(),
      ]) {
        final before = words.resets;
        composer.handle(keyEvent(action), target);
        expect(words.resets, before + 1, reason: '$action');
      }
    });

    test('cursor moves and select all end the word', () {
      start(wordComposer: words);
      composer.handle(char('a'), target);
      for (final action in const [
        KeyboardAction.arrowLeft(),
        KeyboardAction.selectAll(),
      ]) {
        final before = words.resets;
        composer.handle(keyEvent(action), target);
        expect(words.resets, before + 1, reason: '$action');
      }
    });

    test('an outside edit ends the word', () async {
      start(wordComposer: words);
      composer.handle(char('a'), target);
      final resets = words.resets;
      controller.value = const TextEditingValue(
        text: 'other',
        selection: TextSelection.collapsed(offset: 5),
      );
      await pumpEventQueue();
      expect(words.resets, resets + 1);
    });

    test('a new target ends the word', () {
      start(wordComposer: words);
      composer.handle(char('a'), target);
      final resets = words.resets;
      final other = TextEditingControllerTarget(TextEditingController());
      addTearDown(other.dispose);
      composer.handle(char('b'), other);
      expect(words.resets, resets + 1);
    });

    test('reset() ends the word', () {
      start(wordComposer: words);
      composer.handle(char('a'), target);
      final resets = words.resets;
      composer.reset();
      expect(words.resets, resets + 1);
    });

    test('runs inside the pipeline batch', () {
      start(wordComposer: words..consume = true);
      var notifications = 0;
      controller.addListener(() => notifications++);
      composer.handle(char('a'), target);
      expect(notifications, 1);
      expect(controller.text, 'ab');
    });

    test('a consumed event does not type', () {
      start(wordComposer: words..consume = true);
      composer.handle(char('a'), target);
      expect(controller.text, 'ab');
    });
  });

  group('target listener', () {
    test('dispose cancels the external changes listener', () {
      final target = FakeTextTarget();
      final composer = InputComposer();
      composer.handle(char('a'), target);
      expect(target.hasExternalListener, isTrue);

      composer.dispose();

      expect(target.hasExternalListener, isFalse);
    });

    test('a new target ends the old listener', () {
      final first = FakeTextTarget();
      final second = FakeTextTarget();
      final composer = InputComposer();
      composer.handle(char('a'), first);
      composer.handle(char('b'), second);

      expect(first.hasExternalListener, isFalse);
      expect(second.hasExternalListener, isTrue);
    });
  });
}

/// Records calls and edits two characters when it consumes an event.
class _RecordingWordComposer implements WordComposer {
  int handled = 0;
  int resets = 0;
  bool consume = false;

  @override
  bool handle(LayeredKeyboardEvent event, TextTarget target) {
    handled++;
    if (!consume) return false;
    target.commitText('a');
    target.commitText('b');
    return true;
  }

  @override
  void reset() => resets++;
}
