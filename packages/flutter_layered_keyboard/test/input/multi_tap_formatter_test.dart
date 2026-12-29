// A multi-tap key keeps cycling in a field whose formatter changes the letter.
import 'package:flutter/services.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

final Keymap _keypad = Keymap(
  name: 'keypad',
  layers: [
    KeyboardLayer.rows('letters', const [
      [
        KeyBinding(
          action: KeyboardAction.multiTap(['a', 'b', 'c', '2']),
          label: 'abc',
        ),
      ],
    ]),
  ],
);

void main() {
  testWidgets('three taps of abc type C in an upper-case field', (
    tester,
  ) async {
    final field = TextEditingController();
    addTearDown(field.dispose);
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => LayeredKeyboardInput(child: child!),
        home: Scaffold(
          body: LayeredKeyboardInputOptions(
            keymap: _keypad,
            child: TextField(
              controller: field,
              inputFormatters: [
                TextInputFormatter.withFunction(
                  (_, value) => value.copyWith(text: value.text.toUpperCase()),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byType(TextField));
    await tester.pumpAndSettle();
    final key = find.byWidgetPredicate(
      (w) => w is LayeredKeyboardKey && w.binding.label == 'abc',
    );
    for (var i = 0; i < 3; i++) {
      await tester.tap(key);
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pump(const Duration(seconds: 2));
    expect(field.text, 'C');
  });
}
