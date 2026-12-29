// A key listener may dispose the controller, and a disposed controller ignores
// what it is still asked.
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a listener may dispose the controller on the last key', () {
    late final LayeredKeyboardController controller;
    controller = LayeredKeyboardController(
      keymap: UsEnKeymap.standard,
      onActivation: (event) => controller.dispose(),
    );
    controller.setShift(true);
    expect(
      () => controller.tapBinding(KeyBinding.character('a')),
      returnsNormally,
    );
  });

  test('every setter is a no-op after dispose', () {
    final controller = LayeredKeyboardController(keymap: UsEnKeymap.standard)
      ..dispose();
    expect(() => controller.setShift(true), returnsNormally);
    expect(() => controller.isPrivateModeOn = true, returnsNormally);
    expect(() => controller.shouldLatchModifiers = true, returnsNormally);
    expect(
      () => controller.shouldReturnToDefaultLayerOnSpace = true,
      returnsNormally,
    );
    expect(
      () => controller.output = KeyboardOutput.emulatedDevices,
      returnsNormally,
    );
    expect(
      () => controller.tapBinding(
        const KeyBinding(action: KeyboardAction.shift(), label: 's'),
      ),
      returnsNormally,
    );
  });

  test('dispose tells no listener while it runs', () {
    final dance = KeyBinding.behavior(
      const TapDanceBehavior(
        taps: [KeyboardAction.character('a'), KeyboardAction.character('b')],
      ),
      label: 'a',
    );
    final controller = LayeredKeyboardController(
      keymap: Keymap(
        name: 't',
        layers: [
          KeyboardLayer.rows('default', [
            [dance],
          ]),
        ],
      ),
    );
    controller.tapBinding(dance);
    var calls = 0;
    controller.addListener(() => calls++);
    controller.dispose();
    expect(calls, 0, reason: 'a State that calls setState here would throw');
  });
}
