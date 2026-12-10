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
