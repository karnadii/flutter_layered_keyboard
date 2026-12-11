import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';

import 'keyboard_harness.dart';

/// Keys sink when they are pressed and spring back.
void main() {
  final keys = [
    [KeyBinding.char('a'), KeyBinding.char('b')],
  ];

  /// The painted width of the keycap that shows [label].
  double keycapWidth(WidgetTester tester, String label) {
    final keycap = find.descendant(
      of: find.ancestor(
        of: find.text(label),
        matching: find.byType(LayeredKeyboardKey),
      ),
      matching: find.byType(AnimatedContainer),
    );
    final box = tester.renderObject<RenderBox>(keycap);
    return MatrixUtils.transformRect(
      box.getTransformTo(null),
      Offset.zero & box.size,
    ).width;
  }

  testWidgets('a pressed key sinks and springs back', (tester) async {
    await pumpRows(tester, keys);
    final atRest = keycapWidth(tester, 'a');
    final gesture = await tester.startGesture(tester.getCenter(find.text('a')));
    await tester.pumpAndSettle();
    expect(keycapWidth(tester, 'a'), lessThan(atRest - 2));
    expect(keycapWidth(tester, 'b'), moreOrLessEquals(atRest));

    await gesture.up();
    await tester.pumpAndSettle();
    expect(keycapWidth(tester, 'a'), moreOrLessEquals(atRest));
  });

  testWidgets('a tap shorter than the way down still sinks all the way', (
    tester,
  ) async {
    await pumpRows(tester, keys);
    final atRest = keycapWidth(tester, 'a');
    final gesture = await tester.startGesture(tester.getCenter(find.text('a')));
    await tester.pump();
    await gesture.up();
    await tester.pump();

    var smallest = atRest;
    for (var frame = 0; frame < 40; frame++) {
      await tester.pump(const Duration(milliseconds: 10));
      final width = keycapWidth(tester, 'a');
      if (width < smallest) smallest = width;
    }
    expect(smallest, lessThan(atRest - 2));
    expect(keycapWidth(tester, 'a'), moreOrLessEquals(atRest));
  });

  group('a key that takes the place of another', () {
    const theme = KeyboardThemes.materialLight;
    final keymap = KeyboardKeymap(
      name: 'swap',
      defaultLayerName: 'actions',
      layers: {
        'actions': KeyboardLayer.rows('actions', [
          [const KeyBinding.enter(), const KeyBinding.backspace()],
        ]),
        'letters': KeyboardLayer.rows('letters', keys),
      },
    );

    Color? fill(WidgetTester tester, int index) {
      final box = tester.widget<DecoratedBox>(
        find
            .descendant(
              of: find.descendant(
                of: find.byType(LayeredKeyboardKey).at(index),
                matching: find.byType(AnimatedContainer),
              ),
              matching: find.byType(DecoratedBox),
            )
            .first,
      );
      return (box.decoration as BoxDecoration).color;
    }

    testWidgets('has its own color at once', (tester) async {
      final harness = await pumpKeymap(tester, keymap, theme: theme);
      expect(fill(tester, 0), theme.primaryKeyColor);
      expect(fill(tester, 1), theme.actionKeyColor);

      harness.controller.switchLayer('letters');
      await tester.pump();
      expect(fill(tester, 0), theme.keyColor);
      expect(fill(tester, 1), theme.keyColor);

      await tester.pump(const Duration(milliseconds: 50));
      expect(fill(tester, 0), theme.keyColor);
      await tester.pumpAndSettle();
    });

    testWidgets('still fades after a press of its own', (tester) async {
      await pumpKeymap(
        tester,
        keymap.copyWith(defaultLayerName: 'letters'),
        theme: theme,
      );
      final gesture = await tester.startGesture(
        tester.getCenter(find.text('a')),
      );
      await tester.pump();
      expect(fill(tester, 0), theme.keyPressedColor);
      await gesture.up();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 40));
      expect(fill(tester, 0), isNot(theme.keyPressedColor));
      expect(fill(tester, 0), isNot(theme.keyColor));
      await tester.pumpAndSettle();
      expect(fill(tester, 0), theme.keyColor);
    });
  });

  testWidgets('keys stay still with reduced motion', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await pumpRows(tester, keys);
    final atRest = keycapWidth(tester, 'a');
    final gesture = await tester.startGesture(tester.getCenter(find.text('a')));
    await tester.pump(const Duration(milliseconds: 60));
    expect(keycapWidth(tester, 'a'), atRest);
    await gesture.up();
    await tester.pumpAndSettle();
  });
}
