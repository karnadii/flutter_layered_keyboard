import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';

import 'keyboard_harness.dart';

void main() {
  Iterable<String?> typed(KeyboardHarness harness) => harness.events
      .where((event) => event.type == LayeredKeyboardEventType.keyTap)
      .map((event) => event.binding.label);

  testWidgets('a touch beside A or L types it', (tester) async {
    final harness = await pumpKeymap(tester, UsEnKeymap.standard);
    final keyboard = tester.getRect(find.byType(LayeredKeyboard));
    final row = tester.getCenter(find.text('a')).dy;

    await tester.tapAt(Offset(keyboard.left + 3, row));
    await tester.tapAt(Offset(keyboard.right - 3, row));
    await tester.pumpAndSettle();

    expect(typed(harness), ['a', 'l']);
  });

  testWidgets('a gap of a whole key stays empty', (tester) async {
    final harness = await pumpKeymap(
      tester,
      Keymap(
        name: 'test',
        defaultLayerName: 'default',
        layers: [
          KeyboardLayer.rows('default', [
            [const RowGap(), KeyBinding.character('x'), const RowGap()],
          ]),
        ],
      ),
    );
    final keyboard = tester.getRect(find.byType(LayeredKeyboard));

    await tester.tapAt(keyboard.centerLeft + const Offset(110, 0));
    await tester.pumpAndSettle();

    expect(harness.count(LayeredKeyboardEventType.keyTap), 0);
  });
}
