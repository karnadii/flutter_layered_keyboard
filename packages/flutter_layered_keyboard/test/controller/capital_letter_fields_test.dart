// A field for codes, with TextCapitalization.characters, gets capitals only.
import 'package:flutter/services.dart' show TextCapitalization;
import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('attachTarget with characters capitalization types capitals only', () {
    final text = TextEditingController();
    final target = TextEditingControllerTarget(text);
    final keyboard = LayeredKeyboardController(keymap: UsEnKeymap.standard);
    addTearDown(() {
      keyboard.dispose();
      target.dispose();
      text.dispose();
    });
    keyboard.attachTarget(
      target,
      capitalization: TextCapitalization.characters,
    );
    for (final letter in ['a', 'b', 'c', 'd']) {
      keyboard.tapBinding(KeyBinding.character(letter));
    }
    expect(text.text, 'ABCD');
  });

  testWidgets('a field under LayeredKeyboardInput gets capitals only too', (
    tester,
  ) async {
    final text = TextEditingController();
    final node = FocusNode();
    addTearDown(() {
      node.dispose();
      text.dispose();
    });
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xFF000000),
        builder: (context, _) => LayeredKeyboardInput(
          feedback: KeyboardFeedback.none,
          child: Overlay.wrap(
            child: Align(
              alignment: Alignment.topCenter,
              child: EditableText(
                controller: text,
                focusNode: node,
                textCapitalization: TextCapitalization.characters,
                style: const TextStyle(fontSize: 16),
                cursorColor: const Color(0xFF000000),
                backgroundCursorColor: const Color(0xFF000000),
              ),
            ),
          ),
        ),
      ),
    );
    node.requestFocus();
    await tester.pumpAndSettle();
    final keyboard = tester
        .widget<LayeredKeyboard>(find.byType(LayeredKeyboard))
        .controller;
    // Fast typing: all four letters land before the next frame.
    for (final letter in ['a', 'b', 'c', 'd']) {
      keyboard.tapBinding(KeyBinding.character(letter));
    }
    await tester.pumpAndSettle();
    expect(text.text, 'ABCD');
  });

  test('a listener that asks for Shift gets one for the next key', () {
    final typed = <String?>[];
    late final LayeredKeyboardController keyboard;
    keyboard = LayeredKeyboardController(
      keymap: UsEnKeymap.standard,
      onActivation: (event) {
        typed.add(event.character);
        if (typed.length < 3) keyboard.setShift(true);
      },
    );
    addTearDown(keyboard.dispose);
    keyboard.setShift(true);
    for (final letter in ['a', 'b', 'c', 'd']) {
      keyboard.tapBinding(KeyBinding.character(letter));
    }
    expect(typed, ['A', 'B', 'C', 'd']);
  });

  test('Shift by hand in such a field is spent, and the next is automatic', () {
    final text = TextEditingController();
    final target = TextEditingControllerTarget(text);
    final keyboard = LayeredKeyboardController(keymap: UsEnKeymap.standard);
    addTearDown(() {
      keyboard.dispose();
      target.dispose();
      text.dispose();
    });
    keyboard
      ..attachTarget(target, capitalization: TextCapitalization.characters)
      ..setShift(true);
    expect(keyboard.isShiftAutomatic, isFalse);
    keyboard.tapBinding(KeyBinding.character('a'));
    expect(keyboard.isShifted, isTrue);
    expect(keyboard.isShiftAutomatic, isTrue);
  });
}
