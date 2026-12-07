import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';

import 'keyboard_harness.dart';

/// Presses that outlive a rebuild, and corner hints for host-defined actions.
void main() {
  testWidgets('holding a modifier past the long-press time toggles it once', (
    tester,
  ) async {
    final harness = await pumpRows(tester, const [
      [
        KeyDefinition(
          action: KeyboardAction.modifier(ModifierType.ctrl),
          label: 'ctrl',
        ),
      ],
    ]);

    final gesture = await tester.startGesture(
      tester.getCenter(find.text('ctrl')),
    );
    await tester.pump(const Duration(milliseconds: 400));
    await gesture.up();
    await tester.pumpAndSettle();

    expect(harness.controller.isModifierActive(ModifierType.ctrl), isTrue);
    expect(harness.count(LayeredKeyboardEventType.keyTap), 1);
    expect(harness.count(LayeredKeyboardEventType.keyUp), 1);
  });

  testWidgets('key repeat stops when the layer changes under the finger', (
    tester,
  ) async {
    final harness = await pumpKeymap(
      tester,
      const KeyboardKeymap(
        name: 'two-layers',
        defaultLayerName: 'one',
        layers: {
          'one': KeyboardLayer(
            name: 'one',
            rows: [
              [KeyDefinition(action: KeyboardAction.backspace(), label: 'del')],
            ],
          ),
          'two': KeyboardLayer(
            name: 'two',
            rows: [
              [KeyDefinition(action: KeyboardAction.enter(), label: 'ok')],
            ],
          ),
        },
      ),
    );

    final gesture = await tester.startGesture(
      tester.getCenter(find.text('del')),
    );
    await tester.pump(const Duration(milliseconds: 600));
    expect(harness.count(LayeredKeyboardEventType.keyRepeat), greaterThan(0));

    harness.controller.switchLayer('two');
    await tester.pump();
    final repeats = harness.count(LayeredKeyboardEventType.keyRepeat);
    await tester.pump(const Duration(seconds: 1));

    expect(harness.count(LayeredKeyboardEventType.keyRepeat), repeats);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(harness.count(LayeredKeyboardEventType.keyTap), 0);
  });

  testWidgets('a rebuilt but equivalent keymap keeps the held press', (
    tester,
  ) async {
    KeyboardKeymap build(String label) => keymapOf([
      [KeyDefinition.char('a', label: label)],
    ]);
    final harness = await pumpKeymap(tester, build('before'));

    final gesture = await tester.startGesture(
      tester.getCenter(find.text('before')),
    );
    await tester.pump(const Duration(milliseconds: 50));
    harness.controller.keymap = build('after');
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();

    expect(harness.count(LayeredKeyboardEventType.keyTap), 1);
  });

  testWidgets('a custom action id is never shown as a corner hint', (
    tester,
  ) async {
    await pumpRows(tester, const [
      [
        KeyDefinition(
          action: KeyboardAction.custom('main'),
          label: 'x',
          alternates: [
            KeyAlternate(action: KeyboardAction.custom('internal-id')),
          ],
        ),
      ],
    ]);

    expect(find.text('internal-id'), findsNothing);
  });

  testWidgets('the corner hint does not grow past 1.2x text scale', (
    tester,
  ) async {
    Future<double> hintHeight(double textScale) async {
      await pumpRows(tester, [
        [
          KeyDefinition.char('a', alternates: [KeyAlternate.char('@')]),
        ],
      ], textScale: textScale);
      return tester.getSize(find.text('@')).height;
    }

    final capped = await hintHeight(1.2);

    expect(await hintHeight(3), moreOrLessEquals(capped, epsilon: 0.5));
  });
}
