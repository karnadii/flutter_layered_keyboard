import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../devices/device_harness.dart';
import '../keymaps/keypad_text_fixture.dart';
import 'input_harness.dart';
import 'word_composer.dart';

/// The multi-tap key labelled [label] on the keypad's letters layer.
Finder multiTapKey(String label) =>
    keyWhere((key) => key.action is MultiTapAction && key.label == label);

/// Taps [key] without letting fake time run on, so a pending letter stays
/// pending until a test says otherwise.
Future<void> tapKey(WidgetTester tester, Finder key) async {
  await tester.tap(key);
  await tester.pump();
}

/// Lets the one-second multi-tap timeout pass.
Future<void> waitForSettle(WidgetTester tester) async {
  await tester.pump(const Duration(milliseconds: 1100));
  await tester.pump();
}

Future<TextEditingController> pumpKeypadField(
  WidgetTester tester, {
  TextEditingController? controller,
  bool obscure = false,
  TextCapitalization textCapitalization = TextCapitalization.none,
  SuggestionProvider? suggestionProvider,
  TextInputHandler? handler,
}) async {
  final text = controller ?? TextEditingController();
  addTearDown(text.dispose);
  await tester.pumpWidget(
    inputApp(
      textInputHandler: handler,
      suggestionProvider: suggestionProvider,
      body: LayeredKeyboardInputOptions(
        keymap: KeypadTextKeymap.defaultKeymap,
        child: TextField(
          controller: text,
          obscureText: obscure,
          textCapitalization: textCapitalization,
        ),
      ),
    ),
  );
  await focusField(tester);
  return text;
}

LayeredKeyboardController keyboardControllerOf(WidgetTester tester) =>
    tester.widget<LayeredKeyboard>(keyboard).controller;

class _RecordingProvider implements SuggestionProvider {
  final List<String> words = [];

  @override
  Future<List<Suggestion>> suggest(
    SuggestionQuery query,
    SuggestionCancellation cancel,
  ) async {
    words.add(query.word);
    return const [];
  }

  @override
  void learn(String committed) {}
}

void main() {
  group('multi-tap in a field', () {
    testWidgets('"hello" with the right arrow between the two l letters', (
      tester,
    ) async {
      final text = await pumpKeypadField(tester);

      Future<void> pressDigit(String digit) =>
          tapKey(tester, multiTapKey(digit));

      await pressDigit('4');
      await pressDigit('4');
      await pressDigit('3');
      await pressDigit('3');
      await pressDigit('5');
      await pressDigit('5');
      await pressDigit('5');
      expect(text.text, 'hel');

      await tapKey(tester, actionKey<ArrowRightAction>());
      expect(text.text, 'hel');
      expect(text.selection.extentOffset, 3);

      await pressDigit('5');
      await pressDigit('5');
      await pressDigit('5');
      await pressDigit('6');
      await pressDigit('6');
      await pressDigit('6');
      expect(text.text, 'hello');
      expect(text.selection.extentOffset, 5);

      await waitForSettle(tester);
    });

    testWidgets('"hello" with a wait between the two l letters', (
      tester,
    ) async {
      final text = await pumpKeypadField(tester);

      Future<void> pressDigit(String digit) =>
          tapKey(tester, multiTapKey(digit));

      await pressDigit('4');
      await pressDigit('4');
      await pressDigit('3');
      await pressDigit('3');
      await pressDigit('5');
      await pressDigit('5');
      await pressDigit('5');
      await waitForSettle(tester);
      expect(text.value.composing.isValid, isFalse);

      await pressDigit('5');
      await pressDigit('5');
      await pressDigit('5');
      await pressDigit('6');
      await pressDigit('6');
      await pressDigit('6');
      expect(text.text, 'hello');

      await waitForSettle(tester);
    });

    testWidgets('cycling past the last character comes back to the first', (
      tester,
    ) async {
      final text = await pumpKeypadField(tester);

      for (var i = 0; i < 4; i++) {
        await tapKey(tester, multiTapKey('2'));
      }
      expect(text.text, '2');

      await tapKey(tester, multiTapKey('2'));
      expect(text.text, 'a');

      await waitForSettle(tester);
    });

    testWidgets('multi-tap keys show no press popup while cycling', (
      tester,
    ) async {
      final text = await pumpKeypadField(tester);
      final popup = find.byKey(LayeredKeyboardWidgetKeys.pressPopup);

      for (var i = 0; i < 3; i++) {
        final gesture = await tester.startGesture(
          tester.getCenter(multiTapKey('5')),
        );
        await tester.pump(const Duration(milliseconds: 50));
        expect(popup, findsNothing);
        await gesture.up();
        await tester.pump();
      }

      // The third press leaves 'l' pending in the field.
      expect(text.text, 'l');
      await waitForSettle(tester);
    });

    testWidgets('"Hi" with a one-shot Shift, used up by the first letter', (
      tester,
    ) async {
      final text = await pumpKeypadField(tester);

      await tapKey(tester, actionKey<ShiftAction>());
      await tapKey(tester, multiTapKey('4'));
      await tapKey(tester, multiTapKey('4'));
      expect(text.text, 'H');
      expect(keyboardControllerOf(tester).isShifted, isFalse);

      await tapKey(tester, actionKey<ArrowRightAction>());
      await tapKey(tester, multiTapKey('4'));
      await tapKey(tester, multiTapKey('4'));
      await tapKey(tester, multiTapKey('4'));
      expect(text.text, 'Hi');

      await waitForSettle(tester);
    });

    testWidgets('Caps Lock keeps the whole cycle and the next letter', (
      tester,
    ) async {
      final text = await pumpKeypadField(tester);

      await tapKey(tester, actionKey<ShiftAction>());
      await tapKey(tester, actionKey<ShiftAction>());
      expect(keyboardControllerOf(tester).isCapsLocked, isTrue);

      await tapKey(tester, multiTapKey('4'));
      await tapKey(tester, multiTapKey('4'));
      await tapKey(tester, actionKey<ArrowRightAction>());
      await tapKey(tester, multiTapKey('4'));
      await tapKey(tester, multiTapKey('4'));
      await tapKey(tester, multiTapKey('4'));
      expect(text.text, 'HI');

      await waitForSettle(tester);
    });

    testWidgets('the case of the first press survives the automatic sync', (
      tester,
    ) async {
      final text = await pumpKeypadField(
        tester,
        textCapitalization: TextCapitalization.sentences,
      );

      await tapKey(tester, multiTapKey('2'));
      expect(text.text, 'A');
      await tapKey(tester, multiTapKey('2'));
      expect(text.text, 'B');

      await waitForSettle(tester);
    });

    testWidgets('a long press types the digit', (tester) async {
      final text = await pumpKeypadField(tester);

      final gesture = await tester.startGesture(
        tester.getCenter(multiTapKey('2')),
      );
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byKey(const Key('alternate_0')), findsOneWidget);

      await gesture.moveTo(
        tester.getCenter(find.byKey(const Key('alternate_0'))),
      );
      await tester.pump();
      await gesture.up();
      await tester.pump();

      expect(text.text, '2');
    });

    testWidgets('another key settles the pending letter', (tester) async {
      final text = await pumpKeypadField(tester);

      await tapKey(tester, multiTapKey('4'));
      await tapKey(tester, multiTapKey('4'));
      expect(
        text.value.composing.isValid && !text.value.composing.isCollapsed,
        isTrue,
      );

      await tapKey(tester, multiTapKey('3'));
      expect(text.text, 'hd');

      await waitForSettle(tester);
    });

    testWidgets(
      'a tap elsewhere settles, and the next press replaces nothing',
      (tester) async {
        final start = TextEditingController(text: 'xy')
          ..selection = const TextSelection.collapsed(offset: 2);
        final text = await pumpKeypadField(tester, controller: start);

        await tapKey(tester, multiTapKey('2'));
        expect(text.text, 'xya');

        final fieldRect = tester.getRect(find.byType(TextField));
        await tester.tapAt(Offset(fieldRect.left + 8, fieldRect.center.dy));
        await tester.pump();
        await tester.pump();
        final tappedAt = text.selection.start;
        final before = text.text;

        await tapKey(tester, multiTapKey('2'));
        expect(
          text.text,
          '${before.substring(0, tappedAt)}a${before.substring(tappedAt)}',
        );

        await waitForSettle(tester);
      },
    );

    testWidgets('another field settles the letter typed in the first', (
      tester,
    ) async {
      final first = TextEditingController();
      final second = TextEditingController();
      addTearDown(first.dispose);
      addTearDown(second.dispose);
      await tester.pumpWidget(
        inputApp(
          body: FocusScope(
            child: Column(
              children: [
                LayeredKeyboardInputOptions(
                  keymap: KeypadTextKeymap.defaultKeymap,
                  child: TextField(controller: first),
                ),
                LayeredKeyboardInputOptions(
                  keymap: KeypadTextKeymap.defaultKeymap,
                  child: TextField(controller: second),
                ),
              ],
            ),
          ),
        ),
      );
      await focusField(tester, find.byType(TextField).first);

      await tapKey(tester, multiTapKey('2'));
      expect(first.text, 'a');

      await tester.tap(find.byType(TextField).last);
      await tester.pumpAndSettle();

      await tapKey(tester, multiTapKey('2'));
      expect(first.text, 'a');
      expect(second.text, 'a');

      await waitForSettle(tester);
    });

    testWidgets('Backspace deletes a pending letter, then settled text', (
      tester,
    ) async {
      final text = await pumpKeypadField(tester);

      await tapKey(tester, multiTapKey('4'));
      await tapKey(tester, multiTapKey('4'));
      await tapKey(tester, multiTapKey('3'));
      await tapKey(tester, multiTapKey('3'));
      expect(text.text, 'he');

      await tapKey(tester, actionKey<BackspaceAction>());
      expect(text.text, 'h');
      expect(text.selection.extentOffset, 1);

      await tapKey(tester, actionKey<BackspaceAction>());
      expect(text.text, '');
    });

    testWidgets('a password cycles without composing text', (tester) async {
      final text = await pumpKeypadField(tester, obscure: true);

      await tapKey(tester, multiTapKey('2'));
      await tapKey(tester, multiTapKey('2'));
      expect(text.text, 'b');
      expect(
        text.value.composing.isValid && !text.value.composing.isCollapsed,
        isFalse,
      );

      await tapKey(tester, multiTapKey('2'));
      expect(text.text, 'c');

      await waitForSettle(tester);
      await tapKey(tester, multiTapKey('2'));
      expect(text.text, 'ca');

      await waitForSettle(tester);
    });

    testWidgets('the word stage sees each settled letter once', (tester) async {
      final words = DictionaryWordComposer();
      final handler = TextInputHandler(wordComposer: words);
      addTearDown(handler.dispose);
      final text = await pumpKeypadField(tester, handler: handler);

      await tapKey(tester, multiTapKey('8'));
      await tapKey(tester, multiTapKey('3'));
      await tapKey(tester, multiTapKey('3'));
      await tapKey(tester, multiTapKey('4'));
      await tapKey(tester, multiTapKey('4'));
      await tapKey(tester, multiTapKey('0'));
      await waitForSettle(tester);

      expect(text.text, 'the ');
      // t, e, h and the settled space: one call each, not one per press.
      expect(words.handled, 4);
    });

    testWidgets('suggestions are queried for the settled word', (tester) async {
      final provider = _RecordingProvider();
      await pumpKeypadField(tester, suggestionProvider: provider);

      await tapKey(tester, multiTapKey('4'));
      await tapKey(tester, multiTapKey('4'));
      await tapKey(tester, multiTapKey('3'));
      await tapKey(tester, multiTapKey('3'));
      await waitForSettle(tester);
      // A key that keeps the word rebuilds the keyboard and its strip.
      await tapKey(tester, actionKey<ShiftAction>());

      expect(provider.words, contains('he'));
    });

    testWidgets('no timer fires into a disposed field', (tester) async {
      final text = await pumpKeypadField(tester);

      await tapKey(tester, multiTapKey('2'));
      expect(text.text, 'a');

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 2));
      await tester.pump();
    });
  });

  group('multi-tap through a TextInputHandler and its own keyboard', () {
    Future<({TextEditingController text, TextInputHandler handler})>
    pumpHandlerKeyboard(
      WidgetTester tester, {
      required TextEditingController text,
    }) async {
      final handler = TextInputHandler();
      addTearDown(handler.dispose);
      late final LayeredKeyboardController keyboard;
      keyboard = LayeredKeyboardController(
        keymap: KeypadTextKeymap.defaultKeymap,
        onKeyEvent: (event) =>
            handler.applyAndCapitalize(text, keyboard, event),
      );
      addTearDown(keyboard.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                TextField(
                  controller: text,
                  keyboardType: TextInputType.none,
                  onTapOutside: (_) {},
                ),
                LayeredKeyboard(
                  controller: keyboard,
                  feedback: KeyboardFeedback.none,
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return (text: text, handler: handler);
    }

    testWidgets('arrowRight settles without moving the cursor mid-text', (
      tester,
    ) async {
      final text = TextEditingController(text: 'ab')
        ..selection = const TextSelection.collapsed(offset: 1);
      addTearDown(text.dispose);
      await pumpHandlerKeyboard(tester, text: text);

      await tapKey(tester, multiTapKey('2'));
      expect(text.text, 'aab');

      await tapKey(tester, actionKey<ArrowRightAction>());
      expect(text.selection.extentOffset, 2);

      await tapKey(tester, multiTapKey('2'));
      expect(text.text, 'aaab');
      expect(text.selection.extentOffset, 3);

      await waitForSettle(tester);
    });

    testWidgets('a letter that settled by itself is no longer composing', (
      tester,
    ) async {
      final text = TextEditingController();
      addTearDown(text.dispose);
      await pumpHandlerKeyboard(tester, text: text);

      await tapKey(tester, multiTapKey('2'));
      expect(text.value.composing, const TextRange(start: 0, end: 1));
      await waitForSettle(tester);
      expect(text.value.composing, TextRange.empty);

      await tapKey(tester, multiTapKey('3'));
      expect(text.text, 'ad');
      expect(text.value.composing, const TextRange(start: 1, end: 2));

      // A change by the app in between is never overwritten.
      text.value = const TextEditingValue(
        text: 'new',
        selection: TextSelection.collapsed(offset: 3),
      );
      await waitForSettle(tester);
      expect(text.text, 'new');
    });

    testWidgets('the timeout settles, so the same key starts a new letter', (
      tester,
    ) async {
      final text = TextEditingController();
      addTearDown(text.dispose);
      await pumpHandlerKeyboard(tester, text: text);

      await tapKey(tester, multiTapKey('2'));
      expect(text.text, 'a');

      await waitForSettle(tester);
      await tapKey(tester, multiTapKey('2'));
      expect(text.text, 'aa');

      await waitForSettle(tester);
    });
  });

  group('multi-tap with device output', () {
    testWidgets('the host gets the last character, the digit', (tester) async {
      final devices = EmulatedDevices(
        keyboard: const EmulatedKeyboardConfig(
          hostLayout: HostKeyboardLayout.us,
        ),
      );
      addTearDown(devices.dispose);
      final events = recordEvents(devices);
      final keyboard = LayeredKeyboardController(
        keymap: KeypadTextKeymap.defaultKeymap,
        devices: devices,
      );
      addTearDown(keyboard.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LayeredKeyboard(
              controller: keyboard,
              feedback: KeyboardFeedback.none,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tapKey(tester, multiTapKey('2'));
      await tapKey(tester, multiTapKey('2'));
      await tester.pump(const Duration(milliseconds: 200));

      final edges = [
        for (final event in events.whereType<EmulatedKeyEvent>())
          '${event.isPressed ? 'down' : 'up'} '
              '${(event.key.usbHidUsage & 0xFFFF).toRadixString(16)}',
      ];
      expect(edges, ['down 1f', 'up 1f', 'down 1f', 'up 1f']);
    });
  });

  group('the action and the keymap', () {
    test('MultiTapAction compares by its characters', () {
      expect(
        const KeyboardAction.multiTap(['a', 'b', '2']),
        const KeyboardAction.multiTap(['a', 'b', '2']),
      );
      expect(
        const KeyboardAction.multiTap(['a', 'b', '2']).hashCode,
        const KeyboardAction.multiTap(['a', 'b', '2']).hashCode,
      );
      expect(
        const KeyboardAction.multiTap(['a', 'b', '2']),
        isNot(const KeyboardAction.multiTap(['a', 'c', '2'])),
      );
      expect(const KeyboardAction.multiTap(['a', 'b', '2']).defaultLabel, '2');
    });

    test('the keypad layers and keys follow the plan', () {
      final keymap = KeypadTextKeymap.defaultKeymap;
      expect(keymap.layers.keys, ['default', 'digits', 'symbols']);

      final defaults = keymap.layers['default']!.bindings.values.toList();
      final twos = defaults.whereType<KeyBinding>().where(
        (key) => key.label == '2',
      );
      expect(twos, hasLength(1));
      final two = twos.single;
      expect(two.action, const KeyboardAction.multiTap(['a', 'b', 'c', '2']));
      expect(two.caption, 'ABC');
      expect(two.alternates, hasLength(1));
      expect(two.alternates.single.action, const KeyboardAction.character('2'));
      expect(
        defaults.map((key) => key.action),
        contains(const KeyboardAction.multiTap([' ', '0'])),
      );
      expect(
        defaults.map((key) => key.action),
        contains(isA<ArrowRightAction>()),
      );
      expect(
        defaults
            .where((key) => key.action is LayerToAction)
            .map((key) => (key.action as LayerToAction).layerName),
        containsAll(['digits', 'symbols']),
      );
      for (final key in defaults.where((key) => key.action is LayerToAction)) {
        expect(key.effectiveRole, KeyRole.layer, reason: key.label);
      }
    });

    test('every ASCII character is reachable, held symbols included', () {
      final keymap = KeypadTextKeymap.defaultKeymap;
      final reachable = <String>{};
      void collect(KeyboardAction action) {
        switch (action) {
          case CharacterAction(:final value):
            reachable.add(value);
          case MultiTapAction(:final characters):
            reachable.addAll(characters);
          default:
            break;
        }
      }

      for (final layer in keymap.layers.values) {
        for (final key in layer.bindings.values) {
          collect(key.action);
          if (key.shiftedAction != null) collect(key.shiftedAction!);
          for (final alternate in key.alternates) {
            collect(alternate.action);
          }
        }
      }
      final ascii = String.fromCharCodes([
        for (var code = 32; code < 127; code++) code,
      ]);
      for (final character in ascii.split('')) {
        // Uppercase letters come from Shift on the multitap keys.
        if (character.toUpperCase() == character &&
            character.toLowerCase() != character) {
          continue;
        }
        expect(reachable, contains(character), reason: character);
      }
    });
  });
}
