import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/src/controller/keyboard_runtime.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Cursor movement and auto-capitalization', () {
    late TextEditingController text;
    late TextEditingControllerTarget target;
    late LayeredKeyboardController keyboard;

    setUp(() {
      text = TextEditingController();
      target = TextEditingControllerTarget(text);
      keyboard = LayeredKeyboardController(keymap: UsEnKeymap.defaultKeymap);
      keyboard.attachTarget(
        target,
        capitalization: TextCapitalization.sentences,
      );
    });

    tearDown(() {
      keyboard.dispose();
      text.dispose();
    });

    void placeCursor(String value, int offset) {
      text.value = TextEditingValue(
        text: value,
        selection: TextSelection.collapsed(offset: offset),
      );
      if (!keyboard.isCapsLocked) {
        keyboard.setShift(
          InputComposer.shouldCapitalize(
            text.value,
            textCapitalization: TextCapitalization.sentences,
          ),
          isAutomatic: true,
        );
      }
    }

    void tap(KeyboardAction action) =>
        KeyboardRuntime.of(keyboard).tapBinding(KeyBinding(action: action));

    testWidgets('sliding the spacebar to the start leaves Shift off', (
      tester,
    ) async {
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: MediaQuery(
            data: const MediaQueryData(size: Size(800, 600)),
            child: Align(
              alignment: Alignment.bottomCenter,
              child: LayeredKeyboard(
                controller: keyboard,
                theme: KeyboardThemes.materialLight,
                spacebarLabel: 'English',
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      placeCursor('hello', 5);
      expect(keyboard.isShifted, isFalse);

      final gesture = await tester.startGesture(
        tester.getCenter(find.text('English')),
      );
      var timestamp = Duration.zero;
      for (var i = 0; i < 12; i++) {
        timestamp += const Duration(milliseconds: 100);
        await gesture.moveBy(const Offset(-20, 0), timeStamp: timestamp);
        await tester.pump();
      }
      await gesture.up();
      await tester.pumpAndSettle();

      expect(text.selection.baseOffset, 0);
      expect(keyboard.isShifted, isFalse);
    });

    test('moving past a sentence boundary never turns Shift on', () {
      placeCursor('Hi. there', 6);

      for (var i = 0; i < 6; i++) {
        tap(const KeyboardAction.arrowLeft());
        expect(keyboard.isShifted, isFalse, reason: '${text.selection}');
      }
      tap(const KeyboardAction.end());
      tap(const KeyboardAction.home());

      expect(keyboard.isShifted, isFalse);
    });

    test('leaving a sentence start releases the automatic Shift', () {
      placeCursor('Hi. ', 4);
      expect(keyboard.isShifted, isTrue);

      tap(const KeyboardAction.arrowLeft());
      tap(const KeyboardAction.arrowLeft());

      expect(keyboard.isShifted, isFalse);
    });

    test('a manual Shift in the middle of a word survives cursor moves', () {
      placeCursor('hello', 3);
      KeyboardRuntime.of(keyboard).tapBinding(const KeyBinding.shift());

      tap(const KeyboardAction.arrowLeft());

      expect(keyboard.isShifted, isTrue);
    });

    test('typing after a cursor move resumes auto-capitalization', () {
      placeCursor('hello', 5);
      tap(const KeyboardAction.home());

      tap(const KeyboardAction.enter());

      expect(keyboard.isShifted, isTrue);
    });
  });
}
