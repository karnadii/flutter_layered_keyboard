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

  group('panel redirect in applyAndCapitalize', () {
    test('keys go to the redirected target, Enter reports done', () {
      final field = TextEditingController();
      final search = TextEditingController();
      final handler = TextInputHandler();
      late final LayeredKeyboardController keyboard;
      keyboard = LayeredKeyboardController(
        keymap: UsEnKeymap.defaultKeymap,
        onKeyEvent: (event) =>
            handler.applyAndCapitalize(field, keyboard, event),
      );
      addTearDown(field.dispose);
      addTearDown(search.dispose);
      addTearDown(handler.dispose);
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

    testWidgets('applyEventToController focuses the field it types into', (
      tester,
    ) async {
      final (:focus, :text) = await pumpField(tester);
      final handler = TextInputHandler();
      addTearDown(handler.dispose);
      expect(focus.hasFocus, isFalse);

      handler.applyEventToController(
        text,
        keyEvent(const KeyboardAction.character('q'), character: 'q'),
        focusNode: focus,
      );
      await tester.pump();

      expect(focus.hasFocus, isTrue);
      expect(text.text, 'q');
    });

    testWidgets('applyEventToController without a node does not focus', (
      tester,
    ) async {
      final (:focus, :text) = await pumpField(tester);
      final handler = TextInputHandler();
      addTearDown(handler.dispose);

      handler.applyEventToController(
        text,
        keyEvent(const KeyboardAction.character('q'), character: 'q'),
      );
      await tester.pump();

      expect(focus.hasFocus, isFalse);
      expect(text.text, 'q');
    });

    testWidgets('applyAndCapitalize focuses the field it types into', (
      tester,
    ) async {
      final (:focus, :text) = await pumpField(tester);
      final handler = TextInputHandler();
      late final LayeredKeyboardController keyboard;
      keyboard = LayeredKeyboardController(
        keymap: UsEnKeymap.defaultKeymap,
        onKeyEvent: (event) =>
            handler.applyAndCapitalize(text, keyboard, event, focusNode: focus),
      );
      addTearDown(handler.dispose);
      addTearDown(keyboard.dispose);
      expect(focus.hasFocus, isFalse);

      KeyboardRuntime.of(keyboard).tapBinding(KeyBinding.char('r'));
      await tester.pump();

      expect(focus.hasFocus, isTrue);
      expect(text.text, 'r');
    });
  });

  group('effectiveAction in TextInputHandler', () {
    test(
      'alternate TabAction inserts a tab instead of the primary character',
      () {
        final handler = TextInputHandler();
        final event = keyEvent(
          const KeyboardAction.character('a'),
          alternate: const KeyAlternate(
            action: KeyboardAction.tab(),
            label: 'Tab',
          ),
        );

        final result = handler.applyEvent('hello', event);

        expect(result.text, 'hello\t');
        expect(result.cursorPosition, 6);
      },
    );

    test('alternate MacroAction inserts the macro text', () {
      final handler = TextInputHandler();
      final event = keyEvent(
        const KeyboardAction.character('x'),
        alternate: const KeyAlternate(
          action: KeyboardAction.macro('@example.com'),
          label: '@',
        ),
      );

      final result = handler.applyEvent('user', event);

      expect(result.text, 'user@example.com');
    });

    test('applyEventToValue honors a non-character alternate', () {
      final handler = TextInputHandler();
      final event = keyEvent(
        const KeyboardAction.character('z'),
        alternate: const KeyAlternate(
          action: KeyboardAction.enter(),
          label: 'Enter',
        ),
      );

      final result = handler.applyEventToValue(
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
        final handler = TextInputHandler();
        final original = valueWith('hello world', 0, 5);

        final result = handler.applyEventToValue(original, keyEvent(action));

        expect(result, equals(original));
        expect(result.selection.baseOffset, 0);
        expect(result.selection.extentOffset, 5);
      });
    }

    test('editing actions still replace the selection', () {
      final handler = TextInputHandler();
      final original = valueWith('hello world', 0, 5);

      final result = handler.applyEventToValue(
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
      final handler = TextInputHandler();
      final text = 'a$family';
      final cursor = 1 + family.length;

      final result = handler.applyEvent(
        text,
        keyEvent(arrowLeft),
        cursorPosition: cursor,
      );

      expect(result.cursorPosition, 1);
      expect(result.text, text);
    });

    test('arrowRight steps atomically over a ZWJ emoji', () {
      final handler = TextInputHandler();
      final text = 'a$family';

      final result = handler.applyEvent(
        text,
        keyEvent(arrowRight),
        cursorPosition: 1,
      );

      expect(result.cursorPosition, 1 + family.length);
    });

    test('arrowLeft steps over a combining-mark grapheme', () {
      final handler = TextInputHandler();
      final text = 'cafe\u0301'; // e + combining acute = one grapheme

      final result = handler.applyEvent(
        text,
        keyEvent(arrowLeft),
        cursorPosition: text.length,
      );

      // 'e' + combining acute is one grapheme (two UTF-16 code units).
      expect(result.cursorPosition, 3);
    });

    test('deleteWord removes accented words atomically (café)', () {
      final handler = TextInputHandler();
      final text = 'caf\u00e9';

      final result = handler.applyEvent(
        text,
        keyEvent(deleteWord),
        cursorPosition: text.length,
      );

      expect(result.text, '');
      expect(result.cursorPosition, 0);
    });

    test('deleteWord removes accented words atomically (naïve)', () {
      final handler = TextInputHandler();
      final text = 'na\u00efve';

      final result = handler.applyEvent(
        text,
        keyEvent(deleteWord),
        cursorPosition: text.length,
      );

      expect(result.text, '');
    });

    test('deleteWord removes an emoji without splitting it', () {
      final handler = TextInputHandler();
      final text = 'hi $family';

      final result = handler.applyEvent(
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

    TextInputHandler handlerWith(DateTime Function() clock) {
      return TextInputHandler(enableDoubleSpacePeriod: true, clock: clock);
    }

    test('double space at index 0 inserts normal spaces', () {
      var now = DateTime(2024, 1, 1, 12);
      final handler = handlerWith(() => now);

      final first = handler.applyEvent('', space(), cursorPosition: 0);
      now = now.add(const Duration(milliseconds: 100));
      final second = handler.applyEvent(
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
        final handler = handlerWith(() => now);

        final first = handler.applyEvent('hello. ', space(), cursorPosition: 7);
        now = now.add(const Duration(milliseconds: 100));
        final second = handler.applyEvent(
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
      final handler = handlerWith(() => now);

      handler.applyEvent('hello ', space(), cursorPosition: 6);
      now = now.add(const Duration(milliseconds: 100));
      final second = handler.applyEvent('hello  ', space(), cursorPosition: 7);

      expect(second.text, 'hello   ');
    });

    test('moving the cursor between spaces suppresses the replacement', () {
      var now = DateTime(2024, 1, 1, 12);
      final handler = handlerWith(() => now);

      handler.applyEvent('hello', space(), cursorPosition: 5);
      now = now.add(const Duration(milliseconds: 100));
      final second = handler.applyEvent(' hello', space(), cursorPosition: 0);

      expect(second.text, '  hello');
    });

    test('double space immediately after a word yields ". "', () {
      var now = DateTime(2024, 1, 1, 12);
      final handler = handlerWith(() => now);

      final first = handler.applyEvent('hello', space(), cursorPosition: 5);
      now = now.add(const Duration(milliseconds: 100));
      final second = handler.applyEvent(
        first.text,
        space(),
        cursorPosition: first.cursorPosition,
      );

      expect(second.text, 'hello. ');
      expect(second.cursorPosition, 7);
    });

    test('a keyRepeat space does not arm the period heuristic', () {
      var now = DateTime(2024, 1, 1, 12);
      final handler = handlerWith(() => now);

      // Holding space with the trackpad disabled emits keyRepeat spaces. They
      // insert literal spaces but must not start a double-space sequence.
      final repeated = handler.applyEvent(
        'hello',
        repeatSpace(),
        cursorPosition: 5,
      );
      expect(repeated.text, 'hello ');
      now = now.add(const Duration(milliseconds: 100));
      final tapped = handler.applyEvent(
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
      final handler = TextInputHandler();
      // First line: family + 'ab' -> 3 graphemes but 13 UTF-16 code units.
      // Second line: 'xyz' -> 3 graphemes and 3 UTF-16 code units.
      // An offset-based implementation lands at UTF-16 column 3, which is
      // inside the ZWJ emoji instead of after the third grapheme.
      final text = '${family}ab\nxyz';

      final result = handler.applyEvent(
        text,
        keyEvent(arrowUp),
        cursorPosition: text.length,
      );

      expect(result.text, text);
      expect(result.cursorPosition, family.length + 2);
    });

    test('arrowDown preserves the grapheme column into a line containing '
        'wide emoji graphemes', () {
      final handler = TextInputHandler();
      // Top line: 'xyz' -> 3 graphemes / 3 UTF-16 units.
      // Lower line: family + 'ab' -> 3 graphemes / 13 UTF-16 units.
      // Column 3 must map to the end of the lower line, not to UTF-16
      // offset 3 which splits the family emoji.
      final text = 'xyz\n${family}ab';

      final result = handler.applyEvent(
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
        final handler = TextInputHandler();
        // 'cafe\u0301' -> 4 graphemes / 5 UTF-16 units ('e'+acute is one cluster).
        // 'test' -> 4 graphemes / 4 UTF-16 units.
        // Column 4 must land after the combining cluster (offset 5), not
        // between 'e' and its combining acute (offset 4).
        final text = 'cafe\u0301\ntest';

        final result = handler.applyEvent(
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
      final handler = TextInputHandler();
      const text = 'ab\nlonger line';

      final result = handler.applyEvent(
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
        final handler = TextInputHandler();
        const text = 'first\nsecond';

        final up = handler.applyEvent(
          text,
          keyEvent(arrowUp),
          cursorPosition: 2,
        );
        final down = handler.applyEvent(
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
    TextInputHandler handlerWith(DateTime Function() clock) {
      return TextInputHandler(enableDoubleSpacePeriod: true, clock: clock);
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
        final handler = handlerWith(() => now);
        final controller = controllerWith('hello', 5);
        addTearDown(controller.dispose);

        handler.applyEventToController(
          controller,
          keyEvent(const KeyboardAction.space()),
        );
        expect(controller.text, 'hello ');

        now = now.add(const Duration(milliseconds: 100));
        handler.applyEventToController(
          controller,
          keyEvent(const KeyboardAction.shift()),
        );
        now = now.add(const Duration(milliseconds: 100));
        handler.applyEventToController(
          controller,
          keyEvent(const KeyboardAction.space()),
        );

        expect(controller.text, 'hello  ');
      },
    );

    test(
      'a shared handler does not leak double-space state across controllers',
      () {
        var now = DateTime(2024, 1, 1, 12);
        final handler = handlerWith(() => now);
        final a = controllerWith('hello', 5);
        final b = controllerWith('world ', 6);
        addTearDown(a.dispose);
        addTearDown(b.dispose);

        handler.applyEventToController(
          a,
          keyEvent(const KeyboardAction.space()),
        );
        expect(a.text, 'hello ');

        now = now.add(const Duration(milliseconds: 100));
        // Controller B's first space starts on a buffer that already ends in a
        // space. It must be literal even though A just tapped space.
        handler.applyEventToController(
          b,
          keyEvent(const KeyboardAction.space()),
        );

        expect(b.text, 'world  ');
      },
    );

    test(
      'a genuine double space on the same controller still inserts a period',
      () {
        var now = DateTime(2024, 1, 1, 12);
        final handler = handlerWith(() => now);
        final controller = controllerWith('hello', 5);
        addTearDown(controller.dispose);

        handler.applyEventToController(
          controller,
          keyEvent(const KeyboardAction.space()),
        );
        now = now.add(const Duration(milliseconds: 100));
        handler.applyEventToController(
          controller,
          keyEvent(const KeyboardAction.space()),
        );

        expect(controller.text, 'hello. ');
        expect(controller.selection.baseOffset, 7);
      },
    );

    test('a cursor move between spaces still suppresses the period', () {
      var now = DateTime(2024, 1, 1, 12);
      final handler = handlerWith(() => now);
      final controller = controllerWith('hey', 3);
      addTearDown(controller.dispose);

      handler.applyEventToController(
        controller,
        keyEvent(const KeyboardAction.space()),
      );
      expect(controller.text, 'hey ');
      now = now.add(const Duration(milliseconds: 100));
      controller.selection = const TextSelection.collapsed(offset: 1);
      handler.applyEventToController(
        controller,
        keyEvent(const KeyboardAction.space()),
      );

      expect(controller.text, 'h ey ');
    });

    test('an external buffer change between spaces suppresses the period', () {
      var now = DateTime(2024, 1, 1, 12);
      final handler = handlerWith(() => now);
      final controller = controllerWith('hello', 5);
      addTearDown(controller.dispose);

      handler.applyEventToController(
        controller,
        keyEvent(const KeyboardAction.space()),
      );
      expect(controller.text, 'hello ');
      now = now.add(const Duration(milliseconds: 100));
      // Something other than this handler edits the buffer without changing
      // the cursor offset, so the double-space heuristic must start over.
      controller.value = const TextEditingValue(
        text: 'hello  world',
        selection: TextSelection.collapsed(offset: 6),
      );
      handler.applyEventToController(
        controller,
        keyEvent(const KeyboardAction.space()),
      );

      expect(controller.text, 'hello   world');
    });

    test('End never lands between CR and LF', () {
      final handler = TextInputHandler();
      const text = 'a\r\nb';
      const end = KeyboardAction.end();
      final positions = <int>[
        for (var position = 0; position <= 4; position++)
          handler
              .applyEvent(text, keyEvent(end), cursorPosition: position)
              .cursorPosition,
      ];

      // For "a\r\nb", offsets 0..2 are on the first visible line and must all
      // land before the CR; offsets 3..4 are on the second line.
      expect(positions, <int>[1, 1, 1, 4, 4]);
    });

    test('End keeps newline-only behavior', () {
      final handler = TextInputHandler();
      const text = 'a\nb';
      const end = KeyboardAction.end();
      final positions = <int>[
        for (var position = 0; position <= 3; position++)
          handler
              .applyEvent(text, keyEvent(end), cursorPosition: position)
              .cursorPosition,
      ];

      expect(positions, <int>[1, 1, 3, 3]);
    });
  });
}
