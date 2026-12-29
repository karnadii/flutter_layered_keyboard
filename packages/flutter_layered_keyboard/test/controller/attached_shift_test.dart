// attachTarget keeps automatic Shift in step with the field, also when the app
// changes the field.
import 'package:flutter/services.dart' show TextCapitalization;
import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late TextEditingController text;
  late TextEditingControllerTarget target;
  late LayeredKeyboardController keyboard;

  setUp(() {
    text = TextEditingController();
    target = TextEditingControllerTarget(text);
    keyboard = LayeredKeyboardController(keymap: UsEnKeymap.standard)
      ..attachTarget(target, capitalization: TextCapitalization.sentences);
  });
  tearDown(() {
    keyboard.dispose();
    target.dispose();
    text.dispose();
  });

  test(
    'a message box that was sent and cleared starts with a capital',
    () async {
      keyboard
        ..tapBinding(KeyBinding.character('h'))
        ..tapBinding(KeyBinding.character('i'));
      expect(text.text, 'Hi');
      text.clear();
      await Future<void>.delayed(Duration.zero);
      keyboard.tapBinding(KeyBinding.character('y'));
      expect(text.text, 'Y');
    },
  );

  test('a draft put into the field turns automatic Shift off', () async {
    expect(keyboard.isShifted, isTrue);
    text.value = const TextEditingValue(
      text: 'see yo',
      selection: TextSelection.collapsed(offset: 6),
    );
    await Future<void>.delayed(Duration.zero);
    keyboard.tapBinding(KeyBinding.character('u'));
    expect(text.text, 'see you');
  });

  test('a moved cursor sets automatic Shift for where it is now', () async {
    text.text = 'One. two';
    text.selection = const TextSelection.collapsed(offset: 5);
    await Future<void>.delayed(Duration.zero);
    expect(keyboard.isShifted, isTrue);
    text.selection = const TextSelection.collapsed(offset: 8);
    await Future<void>.delayed(Duration.zero);
    expect(keyboard.isShifted, isFalse);
  });

  test("the user's own Shift and Caps Lock stay", () async {
    keyboard
      ..setShift(false)
      ..setShift(true);
    text.text = 'see yo';
    await Future<void>.delayed(Duration.zero);
    expect(keyboard.isShifted, isTrue);

    keyboard.setCapsLock(true);
    text.clear();
    await Future<void>.delayed(Duration.zero);
    expect(keyboard.isCapsLocked, isTrue);
  });

  test('a detached field changes nothing', () async {
    keyboard.attachTarget(target).detach();
    keyboard.setShift(false);
    text.clear();
    text.text = '';
    text.value = const TextEditingValue(text: 'Done. ');
    await Future<void>.delayed(Duration.zero);
    expect(keyboard.isShifted, isFalse);
  });

  test('a field without capitalization never turns Shift on', () async {
    keyboard.attachTarget(target);
    keyboard.setShift(false);
    text.text = 'a';
    text.clear();
    await Future<void>.delayed(Duration.zero);
    expect(keyboard.isShifted, isFalse);
  });
}
