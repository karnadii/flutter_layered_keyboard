// A double tap on Shift locks capitals, also where automatic capitalization
// already turned Shift on, as at the start of every sentence.
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const shift = KeyBinding(action: KeyboardAction.shift(), label: 'shift');

  test('a double tap locks capitals from automatic Shift too', () {
    var now = DateTime(2026);
    final controller = LayeredKeyboardController(
      keymap: UsEnKeymap.standard,
      clock: () => now,
    );
    addTearDown(controller.dispose);
    controller.setShift(true, isAutomatic: true);

    controller.tapBinding(shift);
    now = now.add(const Duration(milliseconds: 120));
    controller.tapBinding(shift);

    expect(controller.isCapsLocked, isTrue);
  });
}
