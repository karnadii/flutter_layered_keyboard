// The same const key in two slots is two keys to press.
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';

const _fn = KeyBinding(
  action: KeyboardAction.layerMomentary('fn'),
  label: 'fn',
);
const _ctrl = KeyBinding(
  action: KeyboardAction.holdTap(
    tap: KeyboardAction.character('f'),
    hold: KeyboardAction.modifier(ModifierType.ctrl),
    tappingTerm: Duration(milliseconds: 5),
  ),
  label: 'f',
);

LayeredKeyboardController _keyboard(KeyBinding side) =>
    LayeredKeyboardController(
      keymap: Keymap(
        name: 't',
        layers: [
          KeyboardLayer.rows('base', [
            [side, KeyBinding.character('a'), side],
          ]),
          KeyboardLayer.rows('fn', [
            [
              const KeyBinding.transparent(),
              KeyBinding.character('1'),
              const KeyBinding.transparent(),
            ],
          ]),
        ],
      ),
    );

void main() {
  test('a layer stays while the second of two layer keys is held', () {
    final controller = _keyboard(_fn);
    addTearDown(controller.dispose);
    controller
      ..pressKey('auto:0:0')
      ..pressKey('auto:0:2');
    expect(controller.isLayerActive('fn'), isTrue);

    controller.releaseKey('auto:0:0');
    expect(
      controller.isLayerActive('fn'),
      isTrue,
      reason: 'the right key is still down',
    );
    controller.releaseKey('auto:0:2');
    expect(controller.isLayerActive('fn'), isFalse);
  });

  test(
    'a modifier stays while the second of two modifier keys is held',
    () async {
      final controller = _keyboard(_ctrl);
      addTearDown(controller.dispose);
      controller
        ..pressKey('auto:0:0')
        ..pressKey('auto:0:2');
      await Future<void>.delayed(const Duration(milliseconds: 40));
      expect(controller.isModifierActive(ModifierType.ctrl), isTrue);
      controller.releaseKey('auto:0:0');
      expect(controller.isModifierActive(ModifierType.ctrl), isTrue);
      controller.releaseKey('auto:0:2');
      expect(controller.isModifierActive(ModifierType.ctrl), isFalse);
    },
  );

  test('both slots look pressed', () {
    final controller = _keyboard(_fn);
    addTearDown(controller.dispose);
    controller
      ..pressKey('auto:0:0')
      ..pressKey('auto:0:2');
    expect(controller.pressedKeyIds.value, {'auto:0:0', 'auto:0:2'});
    controller.releaseKey('auto:0:0');
    expect(controller.pressedKeyIds.value, {'auto:0:2'});
  });
}
