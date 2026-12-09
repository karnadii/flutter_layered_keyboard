import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/src/widgets/key_face.dart';
import 'package:flutter_test/flutter_test.dart';

import 'keyboard_harness.dart';

final _stick = find.byKey(
  const ValueKey('region:${UsEnKeymap.pointingStickId}'),
);

List<String> _typed(KeyboardHarness harness) => [
  for (final event in harness.events)
    if (event.type == LayeredKeyboardEventType.keyTap)
      if (event.effectiveAction case CharacterAction(:final value)) value,
];

RenderKeyFace _face(WidgetTester tester, String label) => tester.renderObject(
  find.ancestor(of: find.text(label), matching: find.byType(KeyFace)),
) as RenderKeyFace;

void main() {
  group('UsEnKeymap.withPointingStick', () {
    testWidgets('sits between G, H, V and B by default', (tester) async {
      await pumpKeymap(tester, UsEnKeymap.withPointingStick());

      final centers = [
        'g',
        'h',
        'v',
        'b',
      ].map((letter) => tester.getCenter(find.text(letter)));
      final stick = tester.getCenter(_stick);
      expect(centers.where((center) => center.dx < stick.dx), hasLength(2));
      expect(centers.where((center) => center.dy < stick.dy), hasLength(2));
    });

    testWidgets('moves no key', (tester) async {
      await pumpKeymap(tester, UsEnKeymap.defaultKeymap);
      final before = [
        for (final letter in 'qghvbm'.split(''))
          tester.getRect(find.text(letter)),
      ];
      await pumpKeymap(tester, UsEnKeymap.withPointingStick());
      final after = [
        for (final letter in 'qghvbm'.split(''))
          tester.getRect(find.text(letter)),
      ];

      expect(after, before);
    });

    testWidgets('a push sends arrows and types nothing', (tester) async {
      final harness = await pumpKeymap(tester, UsEnKeymap.withPointingStick());

      final gesture = await tester.startGesture(tester.getCenter(_stick));
      await gesture.moveBy(const Offset(40, 0));
      await tester.pump(const Duration(milliseconds: 50));
      await gesture.up();
      await tester.pumpAndSettle();

      expect(_typed(harness), isEmpty);
      expect(
        harness.events.map((event) => event.effectiveAction),
        contains(const KeyboardAction.arrowRight()),
      );
    });

    testWidgets('the cut keys still type, up to the edge of the stick', (
      tester,
    ) async {
      final harness = await pumpKeymap(tester, UsEnKeymap.withPointingStick());
      for (final letter in 'ghvb'.split('')) {
        await tester.tap(find.text(letter));
        await tester.pump();
      }
      expect(_typed(harness), ['g', 'h', 'v', 'b']);

      // In the bite, beside the stick.
      final bounds = tester.getRect(_stick);
      final direction = Offset.fromDirection(0.75, bounds.width / 2 + 2);
      await tester.tapAt(bounds.center + direction);
      await tester.pumpAndSettle();
      expect(_typed(harness).last, 'b');
    });

    testWidgets('a hint moves out of a cut corner', (tester) async {
      await pumpKeymap(tester, UsEnKeymap.withPointingStick());

      for (final (letter, isLeft) in [
        ('v', true),
        ('b', false),
        ('g', false),
      ]) {
        final face = _face(tester, letter);
        expect(
          face.hintRect!.center.dx < face.size.width / 2,
          isLeft,
          reason: letter,
        );
      }
    });

    testWidgets('can sit between F, G, C and V', (tester) async {
      await pumpKeymap(
        tester,
        UsEnKeymap.withPointingStick(placement: PointingStickPlacement.fgcv),
      );

      final stick = tester.getCenter(_stick).dx;
      expect(stick, greaterThan(tester.getCenter(find.text('f')).dx));
      expect(stick, lessThan(tester.getCenter(find.text('g')).dx));
    });

    testWidgets('keeps every hint at its largest size', (tester) async {
      for (final placement in PointingStickPlacement.values) {
        await pumpKeymap(
          tester,
          UsEnKeymap.withPointingStick(
            placement: placement,
            size: UsEnKeymap.maxPointingStickSize,
          ),
        );
        for (final letter in placement.name.split('')) {
          expect(_face(tester, letter).hintRect, isNotNull, reason: letter);
        }
      }
    });

    testWidgets('size scales the stick', (tester) async {
      Future<double> widthAt(double size) async {
        await pumpKeymap(tester, UsEnKeymap.withPointingStick(size: size));
        return tester.getSize(_stick).width;
      }

      final small = await widthAt(0.5);
      expect(await widthAt(0.75), closeTo(small * 1.5, 0.01));
    });

    test('rejects a size out of range', () {
      for (final size in [0.0, 0.49, 0.91, double.nan]) {
        expect(
          () => UsEnKeymap.withPointingStick(size: size),
          throwsRangeError,
        );
      }
    });
  });
}
