import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/src/widgets/key_face.dart';
import 'package:flutter_test/flutter_test.dart';

import 'keyboard_harness.dart';

final _stick = find.byKey(
  const ValueKey('sensor:${UsEnKeymap.pointingStickId}'),
);

List<String> _typed(KeyboardHarness harness) => [
  for (final event in harness.events)
    if (event.type == LayeredKeyboardEventType.keyTap)
      if (event.effectiveAction case CharacterAction(character: final value))
        value,
];

RenderKeyFace _face(WidgetTester tester, String label) =>
    tester.renderObject(
          find.ancestor(of: find.text(label), matching: find.byType(KeyFace)),
        )
        as RenderKeyFace;

/// The hint's rect: the top-row legend that is drawn.
Rect? _hintRect(RenderKeyFace face) =>
    face.legendRect(KeyLegendPosition.topRight) ??
    face.legendRect(KeyLegendPosition.topCenter) ??
    face.legendRect(KeyLegendPosition.topLeft);

void main() {
  group('UsEnKeymap.withPointingStick', () {
    testWidgets('sits between G, H, V and B by default', (tester) async {
      await pumpKeymap(
        tester,
        UsEnKeymap.build(pointingStick: PointingStickPlacement.ghvb),
      );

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
      await pumpKeymap(tester, UsEnKeymap.standard);
      final before = [
        for (final letter in 'qghvbm'.split(''))
          tester.getRect(find.text(letter)),
      ];
      await pumpKeymap(
        tester,
        UsEnKeymap.build(pointingStick: PointingStickPlacement.ghvb),
      );
      final after = [
        for (final letter in 'qghvbm'.split(''))
          tester.getRect(find.text(letter)),
      ];

      expect(after, before);
    });

    testWidgets('a push sends arrows and types nothing', (tester) async {
      final harness = await pumpKeymap(
        tester,
        UsEnKeymap.build(pointingStick: PointingStickPlacement.ghvb),
      );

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
      final harness = await pumpKeymap(
        tester,
        UsEnKeymap.build(pointingStick: PointingStickPlacement.ghvb),
      );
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
      await pumpKeymap(
        tester,
        UsEnKeymap.build(pointingStick: PointingStickPlacement.ghvb),
      );

      for (final (letter, isLeft) in [
        ('v', true),
        ('b', false),
        ('g', false),
      ]) {
        final face = _face(tester, letter);
        expect(
          _hintRect(face)!.center.dx < face.size.width / 2,
          isLeft,
          reason: letter,
        );
      }
    });

    /// Where the hint of [letter] is, from -1 at the left edge to 1.
    double hintPlace(WidgetTester tester, String letter) {
      final face = _face(tester, letter);
      return _hintRect(face)!.center.dx / (face.size.width / 2) - 1;
    }

    testWidgets('a hint between two cut corners is centered', (tester) async {
      await pumpKeymap(
        tester,
        UsEnKeymap.build(
          pointingStick: PointingStickPlacement.ghvb,
        ).withFloatingSensor(
          const FloatingSensor('menu', between: ['f', 'g', 'c', 'v']),
          const RadialMenuSensor(label: 'M'),
        ),
      );
      expect(hintPlace(tester, 'v'), closeTo(0, 0.05));
      // Their hints are at the top, away from the bites.
      expect(hintPlace(tester, 'g'), greaterThan(0.4));
      expect(hintPlace(tester, 'c'), lessThan(-0.4));
      expect(hintPlace(tester, 'b'), greaterThan(0.4));
    });

    testWidgets('a stretched keyboard keeps hints beside its bites', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await pumpKeymap(
        tester,
        UsEnKeymap.build(
          pointingStick: PointingStickPlacement.ghvb,
        ).withFloatingSensor(
          const FloatingSensor('menu', between: ['f', 'g', 'c', 'v']),
          const RadialMenuSensor(label: 'M'),
        ),
        width: 1200,
      );
      expect(tester.takeException(), isNull);
      expect(hintPlace(tester, 'v'), closeTo(0, 0.05));
    });

    testWidgets('the theme and a key can align the hint', (tester) async {
      const alternates = [
        KeyAlternate(action: KeyboardAction.character('1'), label: '1'),
      ];
      KeyBinding key(String letter) => KeyBinding(
        action: KeyboardAction.character(letter),
        label: letter,
        alternates: alternates,
      );
      for (final (position, isRight) in [
        (KeyLegendPosition.topLeft, (double place) => place < -0.4),
        (KeyLegendPosition.topCenter, (double place) => place.abs() < 0.05),
        (KeyLegendPosition.topRight, (double place) => place > 0.4),
      ]) {
        await pumpRows(
          tester,
          [
            [
              for (final letter in ['a', 'e', 'o', 'u', 'n', 'm', 's', 'r'])
                key(letter),
            ],
          ],
          theme: KeyboardTheme.materialLight.copyWith(
            legendLayout: KeyLegendLayout(hintPosition: position),
          ),
        );
        expect(isRight(hintPlace(tester, 'a')), isTrue, reason: position.name);
      }
    });

    testWidgets('can sit between F, G, C and V', (tester) async {
      await pumpKeymap(
        tester,
        UsEnKeymap.build(pointingStick: PointingStickPlacement.fgcv),
      );

      final stick = tester.getCenter(_stick).dx;
      expect(stick, greaterThan(tester.getCenter(find.text('f')).dx));
      expect(stick, lessThan(tester.getCenter(find.text('g')).dx));
    });

    testWidgets('keeps every hint at its largest size', (tester) async {
      for (final placement in PointingStickPlacement.values) {
        await pumpKeymap(
          tester,
          UsEnKeymap.build(
            pointingStick: placement,
            pointingStickSize: UsEnKeymap.maxPointingStickSize,
          ),
        );
        for (final letter in placement.name.split('')) {
          expect(_hintRect(_face(tester, letter)), isNotNull, reason: letter);
        }
      }
    });

    testWidgets('size scales the stick', (tester) async {
      Future<double> widthAt(double size) async {
        await pumpKeymap(
          tester,
          UsEnKeymap.build(
            pointingStick: PointingStickPlacement.ghvb,
            pointingStickSize: size,
          ),
        );
        return tester.getSize(_stick).width;
      }

      final small = await widthAt(0.5);
      expect(await widthAt(0.75), closeTo(small * 1.5, 0.01));
    });

    test('rejects a size out of range', () {
      for (final size in [0.0, 0.49, 0.91, double.nan]) {
        expect(
          () => UsEnKeymap.build(
            pointingStick: PointingStickPlacement.ghvb,
            pointingStickSize: size,
          ),
          throwsRangeError,
        );
      }
    });
  });
}
