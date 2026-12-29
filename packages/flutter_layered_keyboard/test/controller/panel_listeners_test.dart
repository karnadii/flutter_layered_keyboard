// controller.panels hears every panel opening and closing, also by a key.
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a panel opened and closed by a key tells the panel listeners', () {
    final controller = LayeredKeyboardController(keymap: UsEnKeymap.standard);
    addTearDown(controller.dispose);
    final seen = <String?>[];
    controller.panels.addListener(() => seen.add(controller.panels.topPanelId));

    controller.tapAction(const KeyboardAction.openPanel('emoji'));
    controller.tapAction(const KeyboardAction.closePanel());

    expect(seen, ['emoji', null]);

    controller.tapAction(const KeyboardAction.closePanel());
    controller.tapBinding(KeyBinding.character('a'));
    expect(seen, hasLength(2), reason: 'nothing changed');
  });
}
