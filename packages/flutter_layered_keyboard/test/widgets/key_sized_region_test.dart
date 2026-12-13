import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/src/widgets/region_face.dart';
import 'package:flutter_layered_keyboard/src/widgets/region_painters.dart';
import 'package:flutter_test/flutter_test.dart';

import 'keyboard_harness.dart';

final _stick = find.byKey(
  const ValueKey('region:${UsEnKeymap.pointingStickId}'),
);

/// The painted keycap of the letter [label].
Rect _keycap(WidgetTester tester, String label) => tester.getRect(
  find
      .ancestor(of: find.text(label), matching: find.byType(AnimatedContainer))
      .first,
);

void main() {
  group('a region in a key\'s place', () {
    testWidgets('is drawn as large as the keys beside it', (tester) async {
      for (final width in [320.0, 400.0, 800.0]) {
        await pumpKeymap(
          tester,
          UsEnKeymap.build(pointingStick: PointingStickPlacement.key),
          width: width,
        );

        final face = tester.getRect(find.byType(RegionFace));
        final left = _keycap(tester, 'g');
        final right = _keycap(tester, 'h');
        expect(face.width, moreOrLessEquals(left.width, epsilon: 0.01));
        expect(face.height, moreOrLessEquals(left.height, epsilon: 0.01));
        expect(face.top, moreOrLessEquals(left.top, epsilon: 0.01));
        expect(
          face.left - left.right,
          moreOrLessEquals(right.left - face.right, epsilon: 0.01),
        );
      }
    });

    testWidgets('has the shadow of a keycap', (tester) async {
      await pumpKeymap(
        tester,
        UsEnKeymap.build(pointingStick: PointingStickPlacement.key),
      );

      final plate = tester
          .widgetList<CustomPaint>(
            find.descendant(
              of: find.byType(RegionFace),
              matching: find.byType(CustomPaint),
            ),
          )
          .map((paint) => paint.painter)
          .whereType<RegionPlatePainter>()
          .single;
      expect(plate.shadows, isNotEmpty);
    });

    testWidgets('takes touches in the gap around it', (tester) async {
      final harness = await pumpKeymap(
        tester,
        UsEnKeymap.build(pointingStick: PointingStickPlacement.key),
      );

      final cell = tester.getRect(_stick);
      final gesture = await tester.startGesture(
        cell.centerRight - const Offset(1, 0),
      );
      await gesture.moveBy(const Offset(40, 0));
      await tester.pump(const Duration(milliseconds: 50));
      await gesture.up();
      await tester.pumpAndSettle();

      expect(
        harness.events.map((event) => event.effectiveAction),
        contains(const KeyboardAction.arrowRight()),
      );
    });
  });

  group('UsEnKeymap.withPointingStickKey', () {
    testWidgets('keeps every letter and its width', (tester) async {
      await pumpKeymap(tester, UsEnKeymap.standard);
      final width = _keycap(tester, 'g').width;
      await pumpKeymap(
        tester,
        UsEnKeymap.build(pointingStick: PointingStickPlacement.key),
      );

      for (final letter in 'qwertyuiopasdfghjklzxcvbnm'.split('')) {
        expect(
          _keycap(tester, letter).width,
          moreOrLessEquals(width, epsilon: 0.01),
          reason: letter,
        );
      }
    });
  });

  test('RowSensor compares by id and width', () {
    expect(const RowSensor('a'), const RowSensor('a'));
    expect(const RowSensor('a'), isNot(const RowSensor('b')));
    expect(const RowSensor('a'), isNot(const RowSensor('a', flex: 2)));
  });
}
