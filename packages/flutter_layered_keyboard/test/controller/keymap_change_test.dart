// Changing the keymap tells listeners once, when all of it has changed.
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';

Keymap _map(String layer, KeyBinding key) => Keymap(
  name: layer,
  layers: [
    KeyboardLayer.rows(layer, [
      [key],
    ]),
  ],
);

void main() {
  test('no listener sees a layer the new keymap does not have', () {
    final dance = KeyBinding.behavior(
      const TapDanceBehavior(
        taps: [KeyboardAction.character('a'), KeyboardAction.character('b')],
      ),
      label: 'a',
    );
    final controller = LayeredKeyboardController(keymap: _map('latin', dance));
    addTearDown(controller.dispose);
    final seen = <String>[];
    controller.addListener(() {
      final name = controller.currentLayerName;
      if (controller.keymap.layer(name) == null) {
        seen.add('$name is not in ${controller.keymap.name}');
      }
    });

    // A tap leaves the dance waiting for a second one.
    controller.tapBinding(dance);
    controller.keymap = _map('greek', KeyBinding.character('α'));

    expect(seen, isEmpty);
    expect(controller.currentLayerName, 'greek');
  });

  test('a panel closed by a keymap change does not report the old layer', () {
    final controller = LayeredKeyboardController(
      keymap: _map('latin', KeyBinding.character('a')),
    );
    addTearDown(controller.dispose);
    expect(controller.currentLayerName, 'latin');
    controller.panels.open('emoji');
    final seen = <String>[];
    controller.panels.addListener(() {
      final name = controller.currentLayerName;
      if (controller.keymap.layer(name) == null) seen.add(name);
    });

    controller.keymap = _map('greek', KeyBinding.character('α'));

    expect(seen, isEmpty);
  });

  test('one change of the keymap is one notification', () {
    final controller = LayeredKeyboardController(
      keymap: _map('latin', KeyBinding.character('a')),
    );
    addTearDown(controller.dispose);
    controller
      ..setShift(true)
      ..panels.open('emoji')
      ..pressKey('auto:0:0');
    var count = 0;
    controller.addListener(() => count++);
    controller.keymap = _map('greek', KeyBinding.character('α'));
    expect(count, 1);
    expect(controller.isShifted, isFalse);
    expect(controller.panels.hasOpenPanel, isFalse);
    expect(controller.pressedBindings.value, isEmpty);
  });
}
