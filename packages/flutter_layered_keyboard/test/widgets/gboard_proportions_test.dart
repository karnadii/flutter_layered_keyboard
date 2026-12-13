import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/src/controller/keyboard_runtime.dart';
import 'package:flutter_layered_keyboard/src/widgets/keyboard_body.dart';
import 'package:flutter_test/flutter_test.dart';

import 'keyboard_harness.dart';

void main() {
  // Edges of the letter keys on Gboard, measured on a 1080 pixel wide phone.
  const gboardTopRow = [12, 119, 225, 332, 439, 546, 653, 760, 867, 974];
  const gboardHomeRow = [66, 173, 279, 385, 492, 599, 706, 813, 920];

  final themes = {
    'Gboard light': KeyboardThemes.materialLight,
    'Gboard dark': KeyboardThemes.materialDark,
    'Material light': KeyboardThemes.materialLight,
    'Material dark': KeyboardThemes.materialDark,
  };

  for (final MapEntry(key: name, value: theme) in themes.entries) {
    for (final width in [360.0, 412.0]) {
      testWidgets('letter keys sit where Gboard puts them at $width '
          '($name)', (tester) async {
        await pumpKeymap(
          tester,
          UsEnKeymap.defaultKeymap,
          theme: theme,
          width: width,
        );
        final body = tester.widget<KeyboardBody>(find.byType(KeyboardBody));
        final keycaps = [
          for (final id in body.definitions.keys) (id, body.geometry[id]!),
        ]..sort((a, b) => a.$2.focusOrder.compareTo(b.$2.focusOrder));
        final lefts = [
          for (final (_, geometry) in keycaps) geometry.keycap.left,
        ];

        const letters = [...gboardTopRow, ...gboardHomeRow];
        for (var i = 0; i < letters.length; i++) {
          expect(lefts[i], closeTo(letters[i] / 1080 * width, 0.6));
        }
        expect(
          keycaps.first.$2.keycap.width,
          closeTo(94.5 / 1080 * width, 0.6),
        );
      });
    }
  }

  testWidgets('only Enter and the main layer key are pills', (tester) async {
    final harness = await pumpKeymap(tester, UsEnKeymap.defaultKeymap);

    double radiusOf(String label) {
      final key = find.ancestor(
        of: find.text(label),
        matching: find.byType(LayeredKeyboardKey),
      );
      final boxes = tester.widgetList<AnimatedContainer>(
        find.descendant(of: key, matching: find.byType(AnimatedContainer)),
      );
      final radius =
          (boxes.first.decoration! as BoxDecoration).borderRadius!
              as BorderRadius;
      return radius.topLeft.x;
    }

    expect(radiusOf('?123'), greaterThanOrEqualTo(21));
    expect(radiusOf('q'), lessThanOrEqualTo(6));

    KeyboardRuntime.of(
      harness.controller,
    ).tapBinding(KeyBinding.layerTo('symbols'));
    await tester.pumpAndSettle();
    expect(radiusOf('ABC'), greaterThanOrEqualTo(21));
    expect(radiusOf(r'=\<'), lessThanOrEqualTo(6));
    expect(radiusOf('1 2\n3 4'), lessThanOrEqualTo(6));
  });
}
