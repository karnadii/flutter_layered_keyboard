import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/src/controller/keyboard_runtime.dart';

import 'apply_event.dart';

void main() {
  LayeredKeyboardEvent keyEvent(
    KeyboardAction action, {
    KeyAlternate? alternate,
    String? character,
  }) {
    final key = KeyBinding(action: action, label: '');
    return LayeredKeyboardEvent(
      type: LayeredKeyboardEventType.keyTap,
      key: key,
      layerName: 'default',
      character: character,
      alternate: alternate,
    );
  }

  TextEditingValue valueWith(String text, int start, int end) {
    return TextEditingValue(
      text: text,
      selection: TextSelection(baseOffset: start, extentOffset: end),
    );
  }

  group('panel redirect in attachTarget', () {
    test('keys go to the redirected target, Enter reports done', () {
      final field = TextEditingController();
      final search = TextEditingController();
      final composer = InputComposer();
      final keyboard = LayeredKeyboardController(
        keymap: UsEnKeymap.defaultKeymap,
      );
      final fieldTarget = TextEditingControllerTarget(field);
      addTearDown(fieldTarget.dispose);
      keyboard.attachTarget(fieldTarget, composer: composer);
      addTearDown(field.dispose);
      addTearDown(search.dispose);
      addTearDown(composer.dispose);
      addTearDown(keyboard.dispose);

      TextInputAction? doneAction;
      final target = TextEditingControllerTarget(
        search,
        onAction: (action) => doneAction = action,
      );
      addTearDown(target.dispose);
      keyboard.panels.open('search');
      KeyboardRuntime.of(keyboard).redirectPanelText('search', target);

      KeyboardRuntime.of(keyboard).tapBinding(KeyBinding.char('r'));
      expect(search.text, 'r');
      expect(field.text, isEmpty);

      KeyboardRuntime.of(keyboard).tapBinding(const KeyBinding.enter());
      expect(doneAction, TextInputAction.done);
      expect(search.text, 'r');

      // Giving the keys back types into the field again.
      KeyboardRuntime.of(keyboard).redirectPanelText('search', null);
      KeyboardRuntime.of(keyboard).tapBinding(KeyBinding.char('x'));
      expect(field.text, 'x');
      expect(search.text, 'r');
    });
  });

  group('focus on typing', () {
    Future<({FocusNode focus, TextEditingController text})> pumpField(
      WidgetTester tester,
    ) async {
      final text = TextEditingController();
      final focus = FocusNode();
      addTearDown(text.dispose);
      addTearDown(focus.dispose);
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xFF000000),
          builder: (context, _) => EditableText(
            controller: text,
            focusNode: focus,
            keyboardType: TextInputType.none,
            style: const TextStyle(fontSize: 16),
            cursorColor: const Color(0xFF000000),
            backgroundCursorColor: const Color(0xFF000000),
          ),
        ),
      );
      return (focus: focus, text: text);
    }

    testWidgets('typing into a target focuses the field it types into', (
      tester,
    ) async {
      final (:focus, :text) = await pumpField(tester);
      final composer = InputComposer();
      addTearDown(composer.dispose);
      final target = TextEditingControllerTarget(text, focusNode: focus);
      addTearDown(target.dispose);
      expect(focus.hasFocus, isFalse);

      composer.applyEventToTarget(
        target,
        keyEvent(const KeyboardAction.character('q'), character: 'q'),
      );
      await tester.pump();

      expect(focus.hasFocus, isTrue);
      expect(text.text, 'q');
    });

    testWidgets('typing into a target without a node does not focus', (
      tester,
    ) async {
      final (:focus, :text) = await pumpField(tester);
      final composer = InputComposer();
      addTearDown(composer.dispose);
      final target = TextEditingControllerTarget(text);
      addTearDown(target.dispose);

      composer.applyEventToTarget(
        target,
        keyEvent(const KeyboardAction.character('q'), character: 'q'),
      );
      await tester.pump();

      expect(focus.hasFocus, isFalse);
      expect(text.text, 'q');
    });

    testWidgets('an attached target focuses the field it types into', (
      tester,
    ) async {
      final (:focus, :text) = await pumpField(tester);
      final keyboard = LayeredKeyboardController(
        keymap: UsEnKeymap.defaultKeymap,
      );
      final target = TextEditingControllerTarget(text, focusNode: focus);
      addTearDown(target.dispose);
      keyboard.attachTarget(target);
      addTearDown(keyboard.dispose);
      expect(focus.hasFocus, isFalse);

      KeyboardRuntime.of(keyboard).tapBinding(KeyBinding.char('r'));
      await tester.pump();

      expect(focus.hasFocus, isTrue);
      expect(text.text, 'r');
    });
  });

  group('effectiveAction in InputComposer', () {
    test(
      'alternate TabAction inserts a tab instead of the primary character',
      () {
        final composer = InputComposer();
        final event = keyEvent(
          const KeyboardAction.character('a'),
          alternate: const KeyAlternate(
            action: KeyboardAction.tab(),
            label: 'Tab',
          ),
        );

        final result = composer.applyEvent('hello', event);

        expect(result.text, 'hello\t');
        expect(result.cursorPosition, 6);
      },
    );

    test('alternate MacroAction inserts the macro text', () {
      final composer = InputComposer();
      final event = keyEvent(
        const KeyboardAction.character('x'),
        alternate: const KeyAlternate(
          action: KeyboardAction.macro('@example.com'),
          label: '@',
        ),
      );

      final result = composer.applyEvent('user', event);

      expect(result.text, 'user@example.com');
    });

    test('applyEventToValue honors a non-character alternate', () {
      final composer = InputComposer();
      final event = keyEvent(
        const KeyboardAction.character('z'),
        alternate: const KeyAlternate(
          action: KeyboardAction.enter(),
          label: 'Enter',
        ),
      );

      final result = composer.applyToValue(
        const TextEditingValue(
          text: 'ab',
          selection: TextSelection.collapsed(offset: 2),
        ),
        event,
      );

      expect(result.text, 'ab\n');
    });
  });

  group('selection preservation on non-editing actions', () {
    final nonEditingActions = <KeyboardAction>[
      const KeyboardAction.shift(),
      const KeyboardAction.capsLock(),
      const KeyboardAction.modifier(ModifierType.ctrl),
      const KeyboardAction.layerTo('symbols'),
      const KeyboardAction.layerMomentary('symbols'),
      const KeyboardAction.noop(),
      const KeyboardAction.custom('copy'),
      const KeyboardAction.dismiss(),
    ];

    for (final action in nonEditingActions) {
      test('${action.runtimeType} leaves the value untouched', () {
        final composer = InputComposer();
        final original = valueWith('hello world', 0, 5);

        final result = composer.applyToValue(original, keyEvent(action));

        expect(result, equals(original));
        expect(result.selection.baseOffset, 0);
        expect(result.selection.extentOffset, 5);
      });
    }

    test('editing actions still replace the selection', () {
      final composer = InputComposer();
      final original = valueWith('hello world', 0, 5);

      final result = composer.applyToValue(
        original,
        keyEvent(const KeyboardAction.character('X')),
      );

      expect(result.text, 'X world');
      expect(result.selection.isCollapsed, isTrue);
    });
  });

  group('grapheme-aware navigation and Unicode delete word', () {
    const family = '\u{1F468}\u200D\u{1F469}\u200D\u{1F467}\u200D\u{1F466}';
    const arrowLeft = KeyboardAction.arrowLeft();
    const arrowRight = KeyboardAction.arrowRight();
    const deleteWord = KeyboardAction.deleteWord();

    test('arrowLeft steps atomically over a ZWJ emoji', () {
      final composer = InputComposer();
      final text = 'a$family';
      final cursor = 1 + family.length;

      final result = composer.applyEvent(
        text,
        keyEvent(arrowLeft),
        cursorPosition: cursor,
      );

      expect(result.cursorPosition, 1);
      expect(result.text, text);
    });

    test('arrowRight steps atomically over a ZWJ emoji', () {
      final composer = InputComposer();
      final text = 'a$family';

      final result = composer.applyEvent(
        text,
        keyEvent(arrowRight),
        cursorPosition: 1,
      );

      expect(result.cursorPosition, 1 + family.length);
    });

    test('arrowLeft steps over a combining-mark grapheme', () {
      final composer = InputComposer();
      final text = 'cafe\u0301'; // e + combining acute = one grapheme

      final result = composer.applyEvent(
        text,
        keyEvent(arrowLeft),
        cursorPosition: text.length,
      );

      // 'e' + combining acute is one grapheme (two UTF-16 code units).
      expect(result.cursorPosition, 3);
    });

    test('deleteWord removes accented words atomically (café)', () {
      final composer = InputComposer();
      final text = 'caf\u00e9';

      final result = composer.applyEvent(
        text,
        keyEvent(deleteWord),
        cursorPosition: text.length,
      );

      expect(result.text, '');
      expect(result.cursorPosition, 0);
    });

    test('deleteWord removes accented words atomically (naïve)', () {
      final composer = InputComposer();
      final text = 'na\u00efve';

      final result = composer.applyEvent(
        text,
        keyEvent(deleteWord),
        cursorPosition: text.length,
      );

      expect(result.text, '');
    });

    test('deleteWord removes an emoji without splitting it', () {
      final composer = InputComposer();
      final text = 'hi $family';

      final result = composer.applyEvent(
        text,
        keyEvent(deleteWord),
        cursorPosition: text.length,
      );

      expect(result.text, 'hi');
    });
  });

  group('double-space-period guards', () {
    LayeredKeyboardEvent space() => keyEvent(const KeyboardAction.space());

    LayeredKeyboardEvent repeatSpace() => const LayeredKeyboardEvent(
      type: LayeredKeyboardEventType.keyRepeat,
      key: KeyBinding(action: KeyboardAction.space()),
      layerName: 'default',
    );

    InputComposer composerWith(KeyboardClock clock) {
      return InputComposer(enableDoubleSpacePeriod: true, clock: clock);
    }

    test('double space at index 0 inserts normal spaces', () {
      var now = DateTime(2024, 1, 1, 12);
      final composer = composerWith(() => now);

      final first = composer.applyEvent('', space(), cursorPosition: 0);
      now = now.add(const Duration(milliseconds: 100));
      final second = composer.applyEvent(
        first.text,
        space(),
        cursorPosition: first.cursorPosition,
      );

      expect(second.text, '  ');
    });

    test(
      'double space after a sentence-ending period inserts a normal space',
      () {
        var now = DateTime(2024, 1, 1, 12);
        final composer = composerWith(() => now);

        final first = composer.applyEvent(
          'hello. ',
          space(),
          cursorPosition: 7,
        );
        now = now.add(const Duration(milliseconds: 100));
        final second = composer.applyEvent(
          first.text,
          space(),
          cursorPosition: first.cursorPosition,
        );

        // "hello. " already ends in a space; both taps insert literal spaces.
        expect(second.text, 'hello.   ');
      },
    );

    test('double space after an existing space inserts a normal space', () {
      var now = DateTime(2024, 1, 1, 12);
      final composer = composerWith(() => now);

      composer.applyEvent('hello ', space(), cursorPosition: 6);
      now = now.add(const Duration(milliseconds: 100));
      final second = composer.applyEvent('hello  ', space(), cursorPosition: 7);

      expect(second.text, 'hello   ');
    });

    test('moving the cursor between spaces suppresses the replacement', () {
      var now = DateTime(2024, 1, 1, 12);
      final composer = composerWith(() => now);

      composer.applyEvent('hello', space(), cursorPosition: 5);
      now = now.add(const Duration(milliseconds: 100));
      final second = composer.applyEvent(' hello', space(), cursorPosition: 0);

      expect(second.text, '  hello');
    });

    test('double space immediately after a word yields ". "', () {
      var now = DateTime(2024, 1, 1, 12);
      final composer = composerWith(() => now);

      final first = composer.applyEvent('hello', space(), cursorPosition: 5);
      now = now.add(const Duration(milliseconds: 100));
      final second = composer.applyEvent(
        first.text,
        space(),
        cursorPosition: first.cursorPosition,
      );

      expect(second.text, 'hello. ');
      expect(second.cursorPosition, 7);
    });

    test('a keyRepeat space does not arm the period heuristic', () {
      var now = DateTime(2024, 1, 1, 12);
      final composer = composerWith(() => now);

      // Holding space with the trackpad disabled emits keyRepeat spaces. They
      // insert literal spaces but must not start a double-space sequence.
      final repeated = composer.applyEvent(
        'hello',
        repeatSpace(),
        cursorPosition: 5,
      );
      expect(repeated.text, 'hello ');
      now = now.add(const Duration(milliseconds: 100));
      final tapped = composer.applyEvent(
        repeated.text,
        space(),
        cursorPosition: repeated.cursorPosition,
      );

      expect(
        tapped.text,
        'hello  ',
        reason: 'a repeat-then-tap must not insert ". "',
      );
    });
  });

  group('grapheme-cluster-safe vertical navigation', () {
    const family = '\u{1F468}\u200D\u{1F469}\u200D\u{1F467}\u200D\u{1F466}';
    const arrowUp = KeyboardAction.arrowUp();
    const arrowDown = KeyboardAction.arrowDown();

    test('arrowUp preserves the grapheme column across lines with different '
        'UTF-16 widths', () {
      final composer = InputComposer();
      // First line: family + 'ab' -> 3 graphemes but 13 UTF-16 code units.
      // Second line: 'xyz' -> 3 graphemes and 3 UTF-16 code units.
      // An offset-based implementation lands at UTF-16 column 3, which is
      // inside the ZWJ emoji instead of after the third grapheme.
      final text = '${family}ab\nxyz';

      final result = composer.applyEvent(
        text,
        keyEvent(arrowUp),
        cursorPosition: text.length,
      );

      expect(result.text, text);
      expect(result.cursorPosition, family.length + 2);
    });

    test('arrowDown preserves the grapheme column into a line containing '
        'wide emoji graphemes', () {
      final composer = InputComposer();
      // Top line: 'xyz' -> 3 graphemes / 3 UTF-16 units.
      // Lower line: family + 'ab' -> 3 graphemes / 13 UTF-16 units.
      // Column 3 must map to the end of the lower line, not to UTF-16
      // offset 3 which splits the family emoji.
      final text = 'xyz\n${family}ab';

      final result = composer.applyEvent(
        text,
        keyEvent(arrowDown),
        cursorPosition: 3,
      );

      expect(result.text, text);
      expect(result.cursorPosition, text.length);
    });

    test(
      'arrowUp does not split a combining-mark grapheme on the target line',
      () {
        final composer = InputComposer();
        // 'cafe\u0301' -> 4 graphemes / 5 UTF-16 units ('e'+acute is one cluster).
        // 'test' -> 4 graphemes / 4 UTF-16 units.
        // Column 4 must land after the combining cluster (offset 5), not
        // between 'e' and its combining acute (offset 4).
        final text = 'cafe\u0301\ntest';

        final result = composer.applyEvent(
          text,
          keyEvent(arrowUp),
          cursorPosition: text.length,
        );

        expect(result.text, text);
        expect(result.cursorPosition, 5);
      },
    );

    test('arrowUp still clamps to the target line end when the column is '
        'wider than the target line', () {
      final composer = InputComposer();
      const text = 'ab\nlonger line';

      final result = composer.applyEvent(
        text,
        keyEvent(arrowUp),
        cursorPosition: text.length,
      );

      expect(result.cursorPosition, 2);
      expect(result.text, text);
    });

    test(
      'first-line and last-line vertical navigation stay at the boundaries',
      () {
        final composer = InputComposer();
        const text = 'first\nsecond';

        final up = composer.applyEvent(
          text,
          keyEvent(arrowUp),
          cursorPosition: 2,
        );
        final down = composer.applyEvent(
          text,
          keyEvent(arrowDown),
          cursorPosition: 9,
        );

        expect(up.cursorPosition, 0);
        expect(down.cursorPosition, text.length);
        expect(up.text, text);
        expect(down.text, text);
      },
    );
  });

  group('text-input correctness', () {
    InputComposer composerWith(KeyboardClock clock) {
      return InputComposer(enableDoubleSpacePeriod: true, clock: clock);
    }

    TextEditingController controllerWith(String text, int offset) {
      final controller = TextEditingController(text: text);
      controller.selection = TextSelection.collapsed(offset: offset);
      return controller;
    }

    test(
      'shift between two spaces within the window does not insert a period',
      () {
        var now = DateTime(2024, 1, 1, 12);
        final composer = composerWith(() => now);
        final controller = controllerWith('hello', 5);
        addTearDown(controller.dispose);
        final target = TextEditingControllerTarget(controller);
        addTearDown(target.dispose);

        composer.applyEventToTarget(
          target,
          keyEvent(const KeyboardAction.space()),
        );
        expect(controller.text, 'hello ');

        now = now.add(const Duration(milliseconds: 100));
        composer.applyEventToTarget(
          target,
          keyEvent(const KeyboardAction.shift()),
        );
        now = now.add(const Duration(milliseconds: 100));
        composer.applyEventToTarget(
          target,
          keyEvent(const KeyboardAction.space()),
        );

        expect(controller.text, 'hello  ');
      },
    );

    test(
      'a shared composer does not leak double-space state across controllers',
      () {
        var now = DateTime(2024, 1, 1, 12);
        final composer = composerWith(() => now);
        final a = controllerWith('hello', 5);
        final b = controllerWith('world ', 6);
        addTearDown(a.dispose);
        addTearDown(b.dispose);
        final aTarget = TextEditingControllerTarget(a);
        final bTarget = TextEditingControllerTarget(b);
        addTearDown(aTarget.dispose);
        addTearDown(bTarget.dispose);

        composer.applyEventToTarget(
          aTarget,
          keyEvent(const KeyboardAction.space()),
        );
        expect(a.text, 'hello ');

        now = now.add(const Duration(milliseconds: 100));
        // Controller B's first space starts on a buffer that already ends in a
        // space. It must be literal even though A just tapped space.
        composer.applyEventToTarget(
          bTarget,
          keyEvent(const KeyboardAction.space()),
        );

        expect(b.text, 'world  ');
      },
    );

    test(
      'a genuine double space on the same controller still inserts a period',
      () {
        var now = DateTime(2024, 1, 1, 12);
        final composer = composerWith(() => now);
        final controller = controllerWith('hello', 5);
        addTearDown(controller.dispose);
        final target = TextEditingControllerTarget(controller);
        addTearDown(target.dispose);

        composer.applyEventToTarget(
          target,
          keyEvent(const KeyboardAction.space()),
        );
        now = now.add(const Duration(milliseconds: 100));
        composer.applyEventToTarget(
          target,
          keyEvent(const KeyboardAction.space()),
        );

        expect(controller.text, 'hello. ');
        expect(controller.selection.baseOffset, 7);
      },
    );

    test('a cursor move between spaces still suppresses the period', () {
      var now = DateTime(2024, 1, 1, 12);
      final composer = composerWith(() => now);
      final controller = controllerWith('hey', 3);
      addTearDown(controller.dispose);
      final target = TextEditingControllerTarget(controller);
      addTearDown(target.dispose);

      composer.applyEventToTarget(
        target,
        keyEvent(const KeyboardAction.space()),
      );
      expect(controller.text, 'hey ');
      now = now.add(const Duration(milliseconds: 100));
      controller.selection = const TextSelection.collapsed(offset: 1);
      composer.applyEventToTarget(
        target,
        keyEvent(const KeyboardAction.space()),
      );

      expect(controller.text, 'h ey ');
    });

    test('an external buffer change between spaces suppresses the period', () {
      var now = DateTime(2024, 1, 1, 12);
      final composer = composerWith(() => now);
      final controller = controllerWith('hello', 5);
      addTearDown(controller.dispose);
      final target = TextEditingControllerTarget(controller);
      addTearDown(target.dispose);

      composer.applyEventToTarget(
        target,
        keyEvent(const KeyboardAction.space()),
      );
      expect(controller.text, 'hello ');
      now = now.add(const Duration(milliseconds: 100));
      // Something other than this composer edits the buffer without changing
      // the cursor offset, so the double-space heuristic must start over.
      controller.value = const TextEditingValue(
        text: 'hello  world',
        selection: TextSelection.collapsed(offset: 6),
      );
      composer.applyEventToTarget(
        target,
        keyEvent(const KeyboardAction.space()),
      );

      expect(controller.text, 'hello   world');
    });

    test('End never lands between CR and LF', () {
      final composer = InputComposer();
      const text = 'a\r\nb';
      const end = KeyboardAction.end();
      final positions = <int>[
        for (var position = 0; position <= 4; position++)
          composer
              .applyEvent(text, keyEvent(end), cursorPosition: position)
              .cursorPosition,
      ];

      // For "a\r\nb", offsets 0..2 are on the first visible line and must all
      // land before the CR; offsets 3..4 are on the second line.
      expect(positions, <int>[1, 1, 1, 4, 4]);
    });

    test('End keeps newline-only behavior', () {
      final composer = InputComposer();
      const text = 'a\nb';
      const end = KeyboardAction.end();
      final positions = <int>[
        for (var position = 0; position <= 3; position++)
          composer
              .applyEvent(text, keyEvent(end), cursorPosition: position)
              .cursorPosition,
      ];

      expect(positions, <int>[1, 1, 3, 3]);
    });
  });
}
