// ignore_for_file: experimental_member_use

// Undo, Select all and the other shortcuts go to the key that has the letter on
// the target's own layout.
import 'package:flutter/services.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';

/// The letters of a German target: Z and Y swap places against US QWERTY.
final class _GermanLayout extends TargetKeyboardLayout {
  const _GermanLayout();

  @override
  List<TargetKeyStroke>? strokesFor(String character) => switch (character) {
    'z' => const [TargetKeyStroke(PhysicalKeyboardKey.keyY)],
    'y' => const [TargetKeyStroke(PhysicalKeyboardKey.keyZ)],
    _ => TargetKeyboardLayout.us.strokesFor(character),
  };
}

/// The letters of a French target: A/Q and Z/W swap places.
final class _FrenchLayout extends TargetKeyboardLayout {
  const _FrenchLayout();

  @override
  List<TargetKeyStroke>? strokesFor(String character) => switch (character) {
    'a' => const [TargetKeyStroke(PhysicalKeyboardKey.keyQ)],
    'q' => const [TargetKeyStroke(PhysicalKeyboardKey.keyA)],
    'z' => const [TargetKeyStroke(PhysicalKeyboardKey.keyW)],
    'w' => const [TargetKeyStroke(PhysicalKeyboardKey.keyZ)],
    _ => TargetKeyboardLayout.us.strokesFor(character),
  };
}

final class _Output extends DeviceOutput {
  _Output(this.targetLayout);

  @override
  final TargetKeyboardLayout targetLayout;

  final List<PhysicalKeyboardKey> pressed = [];

  @override
  void pressKey(PhysicalKeyboardKey key) => pressed.add(key);
}

List<PhysicalKeyboardKey> _keysOf(
  TargetKeyboardLayout layout,
  KeyboardAction action,
) {
  final output = _Output(layout);
  final controller = LayeredKeyboardController(
    keymap: Keymap(
      name: 'test',
      layouts: const [
        KeyboardLayout('l', RowNode([LayoutChild.flex(KeySlot('k'), 1)])),
      ],
      layers: [
        KeyboardLayer(
          name: 'base',
          layoutId: 'l',
          bindings: {'k': KeyBinding(action: action, label: 'k')},
        ),
      ],
    ),
    deviceOutput: output,
  );
  controller
    ..pressKey('k')
    ..releaseKey('k')
    ..dispose();
  return output.pressed;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Undo on a German target is Ctrl and its Z key', (tester) async {
    expect(_keysOf(const _GermanLayout(), const KeyboardAction.undo()), [
      PhysicalKeyboardKey.controlLeft,
      // Where a German target has its Z.
      PhysicalKeyboardKey.keyY,
    ]);
  });

  testWidgets('Select all on a French target is Ctrl and its A key', (
    tester,
  ) async {
    expect(_keysOf(const _FrenchLayout(), const KeyboardAction.selectAll()), [
      PhysicalKeyboardKey.controlLeft,
      // Where a French target has its A.
      PhysicalKeyboardKey.keyQ,
    ]);
  });

  testWidgets('a layout without Latin letters keeps the US positions', (
    tester,
  ) async {
    expect(_keysOf(const _RussianLayout(), const KeyboardAction.copy()), [
      PhysicalKeyboardKey.controlLeft,
      PhysicalKeyboardKey.keyC,
    ]);
  });
}

final class _RussianLayout extends TargetKeyboardLayout {
  const _RussianLayout();

  @override
  List<TargetKeyStroke>? strokesFor(String character) => switch (character) {
    'с' => const [TargetKeyStroke(PhysicalKeyboardKey.keyC)],
    _ => null,
  };
}
