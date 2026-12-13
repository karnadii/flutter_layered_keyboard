import 'package:flutter/services.dart' show TextCapitalization;
import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the README standalone recipe types into the field', () {
    final myKeymap = UsEnKeymap.standard;
    final textController = TextEditingController();
    final focusNode = FocusNode();
    addTearDown(textController.dispose);
    addTearDown(focusNode.dispose);

    final keyboard = LayeredKeyboardController(keymap: myKeymap);
    addTearDown(keyboard.dispose);
    keyboard.attachTarget(
      TextEditingControllerTarget(textController, focusNode: focusNode),
      capitalization: TextCapitalization.sentences,
    );

    keyboard.tapBinding(KeyBinding.character('h'));
    keyboard.tapBinding(KeyBinding.character('i'));
    expect(textController.text, 'Hi');

    keyboard.tapBinding(const KeyBinding.space());
    keyboard.tapBinding(KeyBinding.character('t'));
    expect(textController.text, 'Hi t');
  });
}
