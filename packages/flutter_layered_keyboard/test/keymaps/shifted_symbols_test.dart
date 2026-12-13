import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/src/controller/keyboard_runtime.dart';
import 'package:flutter_test/flutter_test.dart';

import '../widgets/keyboard_harness.dart';

void main() {
  KeyBinding keyOf(KeyboardKeymap keymap, String label) => keymap
      .layers['default']!
      .bindings
      .values
      .firstWhere((key) => key.label == label);

  final keymaps = [
    UsEnKeymap.defaultKeymap,
    UsEnKeymap.withEmojiKey,
    EmailKeymap.defaultKeymap,
    UrlKeymap.defaultKeymap,
    PasswordKeymap.defaultKeymap,
  ];

  for (final keymap in keymaps) {
    test('Shift gives every caseless key of ${keymap.name} its first '
        'alternate', () {
      for (final key in keymap.layers['default']!.bindings.values) {
        final action = key.action;
        if (action is! CharacterAction) continue;
        if (action.value.toUpperCase() != action.value) continue;
        expect(
          key.resolveTapAction(isShifted: true),
          key.alternates.first.action,
          reason: key.label,
        );
        expect(
          key.resolveLabel(isShifted: true, isCapsLocked: false),
          key.alternates.first.label,
        );
      }
    });
  }

  test('the password comma and period shift to < and >', () {
    final keymap = PasswordKeymap.defaultKeymap;
    expect(
      keyOf(keymap, ',').resolveTapAction(isShifted: true),
      const KeyboardAction.character('<'),
    );
    expect(
      keyOf(keymap, '.').resolveTapAction(isShifted: true),
      const KeyboardAction.character('>'),
    );
  });

  testWidgets('the password number row shows and types symbols with Shift', (
    tester,
  ) async {
    final harness = await pumpKeymap(tester, PasswordKeymap.defaultKeymap);
    KeyboardRuntime.of(harness.controller).tapBinding(const KeyBinding.shift());
    await tester.pumpAndSettle();

    await tester.tap(find.text('!').first);
    await tester.pumpAndSettle();

    final tap = harness.events.lastWhere(
      (event) => event.type == LayeredKeyboardEventType.keyTap,
    );
    expect(tap.character, '!');
    // Shift is spent, so the digits are back.
    expect(harness.controller.isShifted, isFalse);
    expect(find.text('5'), findsWidgets);
  });

  test('auto-capitalization leaves digits and punctuation alone', () {
    final controller = LayeredKeyboardController(
      keymap: UsEnKeymap.defaultKeymap,
    );
    addTearDown(controller.dispose);
    final typed = <String?>[];
    controller
      ..addKeyEventListener((event) {
        if (event.type == LayeredKeyboardEventType.keyTap) {
          typed.add(event.character);
        }
      })
      ..setShift(true, isAutomatic: true);
    expect(controller.isShiftAutomatic, isTrue);

    KeyboardRuntime.of(controller).tapBinding(keyOf(controller.keymap, '.'));
    controller
      ..setShift(true, isAutomatic: true)
      ..tapBinding(keyOf(controller.keymap, 'q'))
      ..setShift(true)
      ..tapBinding(keyOf(controller.keymap, '.'));

    expect(typed, ['.', 'Q', '…']);
  });

  test('auto-capitalization does not take over a Shift the user pressed', () {
    final controller = LayeredKeyboardController(
      keymap: UsEnKeymap.defaultKeymap,
    );
    addTearDown(controller.dispose);

    controller.setShift(true);
    controller.setShift(true, isAutomatic: true);
    expect(controller.isShiftAutomatic, isFalse);

    controller.setShift(false);
    controller.setShift(true, isAutomatic: true);
    controller.setShift(true);
    expect(controller.isShiftAutomatic, isFalse);
  });

  test('the key itself is among the long-press choices while shifted', () {
    final one = keyOf(PasswordKeymap.defaultKeymap, '1');

    expect(one.resolveAlternates(isShifted: false).first.label, '!');
    expect(one.resolveAlternates(isShifted: true).first.label, '1');
    expect(
      one
          .resolveAlternates(isShifted: true, isShiftAutomatic: true)
          .first
          .label,
      '!',
    );
  });
}
