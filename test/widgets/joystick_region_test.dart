import 'dart:math' as math;

import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';

import 'region_harness.dart';

const _pad = 'pad';

const _layout = KeyboardLayout(
  'regions',
  RowNode([LayoutChild.flex(RegionSlot(_pad), 1)]),
);

Future<RegionHarness> _pump(
  WidgetTester tester, {
  JoystickRegion region = const JoystickRegion(),
}) => pumpRegionKeyboard(tester, layout: _layout, regions: {_pad: region});

List<JoystickMoveEvent> _moves(RegionHarness harness) =>
    harness.regionEvents.whereType<JoystickMoveEvent>().toList();

void main() {
  group('joystick region', () {
    testWidgets('reports the vector from the centre, normalised to the '
        'inscribed circle', (tester) async {
      final harness = await _pump(tester);
      final rect = tester.getRect(regionBox(_pad));
      final radius = math.min(rect.width, rect.height) / 2;

      final gesture = await tester.startGesture(rect.center);
      await tester.pump();
      expect(_moves(harness), isEmpty, reason: 'the centre is the zero vector');

      await gesture.moveBy(Offset(radius * 0.5, 0));
      await tester.pump();
      expect(_moves(harness), hasLength(1));
      expect(_moves(harness).single.vector.dx, closeTo(0.5, 1e-9));
      expect(_moves(harness).single.vector.dy, closeTo(0, 1e-9));

      await gesture.up();
      await tester.pump();
    });

    testWidgets('clamps a vector past the edge to length one', (tester) async {
      final harness = await _pump(tester);
      final rect = tester.getRect(regionBox(_pad));
      final radius = math.min(rect.width, rect.height) / 2;

      final gesture = await tester.startGesture(rect.center);
      await tester.pump();
      await gesture.moveBy(Offset(radius * 3, radius * 2));
      await tester.pump();

      final vector = _moves(harness).single.vector;
      expect(vector.distance, closeTo(1, 1e-9));
      expect(vector.dx, closeTo(3 / math.sqrt(13), 1e-9));
      expect(vector.dy, closeTo(2 / math.sqrt(13), 1e-9));

      await gesture.up();
      await tester.pump();
    });

    testWidgets('a finger inside the dead zone reports zero', (tester) async {
      final harness = await _pump(
        tester,
        region: const JoystickRegion(deadZone: 0.5),
      );
      final rect = tester.getRect(regionBox(_pad));
      final radius = math.min(rect.width, rect.height) / 2;

      final gesture = await tester.startGesture(rect.center);
      await tester.pump();
      await gesture.moveBy(Offset(radius * 0.25, 0));
      await tester.pump();
      expect(_moves(harness), isEmpty);

      await gesture.moveBy(Offset(radius * 0.5, 0));
      await tester.pump();
      expect(_moves(harness).last.vector.dx, closeTo(0.75, 1e-9));

      await gesture.moveBy(Offset(-radius * 0.5, 0));
      await tester.pump();
      expect(_moves(harness).last.vector, Offset.zero);

      final count = _moves(harness).length;
      await gesture.moveBy(Offset(-radius * 0.1, 0));
      await tester.pump();
      expect(
        _moves(harness),
        hasLength(count),
        reason: 'a vector that stays zero is not reported again',
      );

      await gesture.up();
      await tester.pump();
    });

    testWidgets('a non-square region uses the shorter side as its radius', (
      tester,
    ) async {
      final harness = await _pump(tester);
      final rect = tester.getRect(regionBox(_pad));
      final radius = math.min(rect.width, rect.height) / 2;
      expect(rect.width, isNot(rect.height));

      final gesture = await tester.startGesture(rect.center);
      await tester.pump();
      await gesture.moveBy(Offset(radius, 0));
      await tester.pump();
      expect(_moves(harness).last.vector.dx, closeTo(1, 1e-9));
      expect(_moves(harness).last.vector.dy, closeTo(0, 1e-9));

      await gesture.moveBy(Offset(-radius, radius));
      await tester.pump();
      expect(_moves(harness).last.vector.dx, closeTo(0, 1e-9));
      expect(_moves(harness).last.vector.dy, closeTo(1, 1e-9));

      await gesture.up();
      await tester.pump();
    });

    testWidgets('reports a change only once and springs back on release', (
      tester,
    ) async {
      final harness = await _pump(tester);
      final rect = tester.getRect(regionBox(_pad));
      final radius = math.min(rect.width, rect.height) / 2;
      final offset = Offset(radius * 0.5, radius * 0.25);

      final gesture = await tester.startGesture(rect.center);
      await tester.pump();
      await gesture.moveBy(offset);
      await tester.pump();
      expect(_moves(harness), hasLength(1));

      await gesture.moveTo(rect.center + offset);
      await tester.pump();
      expect(_moves(harness), hasLength(1), reason: 'the vector is unchanged');

      await gesture.moveBy(-offset);
      await tester.pump();
      expect(_moves(harness).last.vector, Offset.zero);

      await gesture.moveBy(offset);
      await tester.pump();
      expect(_moves(harness).last.vector.distance, greaterThan(0));

      await gesture.up();
      await tester.pump();
      expect(_moves(harness).last.vector, Offset.zero);
      expect(
        harness.regionEvents.last,
        const RegionTouchEndEvent(regionId: _pad),
      );
    });

    testWidgets('a press away from the centre reports its vector at once', (
      tester,
    ) async {
      final harness = await _pump(tester);
      final rect = tester.getRect(regionBox(_pad));
      final radius = math.min(rect.width, rect.height) / 2;

      final gesture = await tester.startGesture(
        rect.center + Offset(radius * 0.5, 0),
      );
      await tester.pump();
      expect(_moves(harness), hasLength(1));
      expect(_moves(harness).single.vector.dx, closeTo(0.5, 1e-9));

      await gesture.up();
      await tester.pump();
    });

    testWidgets('a removed region still ends its touch exactly once', (
      tester,
    ) async {
      final harness = await _pump(tester);
      final rect = tester.getRect(regionBox(_pad));
      final radius = math.min(rect.width, rect.height) / 2;

      final gesture = await tester.startGesture(rect.center);
      await tester.pump();
      await gesture.moveBy(Offset(radius * 0.5, 0));
      await tester.pump();

      harness.controller.switchLayer('plain');
      await tester.pumpAndSettle();
      expect(
        harness.regionEvents.whereType<RegionTouchEndEvent>(),
        isEmpty,
        reason: 'the touch is not over while the finger is down',
      );

      await gesture.up();
      await tester.pumpAndSettle();
      expect(
        harness.regionEvents.whereType<RegionTouchStartEvent>(),
        hasLength(1),
      );
      expect(
        harness.regionEvents.whereType<RegionTouchEndEvent>(),
        hasLength(1),
      );
      expect(_moves(harness).last.vector, Offset.zero);
    });

    testWidgets('has a label but no actions and no focus', (tester) async {
      await _pump(tester);
      final handle = tester.ensureSemantics();
      final semantics = find.descendant(
        of: regionBox(_pad),
        matching: find.byType(Semantics),
      );
      final data = tester.getSemantics(semantics).getSemanticsData();

      expect(data.label, 'Joystick');
      expect(data.customSemanticsActionIds ?? const <int>[], isEmpty);
      expect(data.hasAction(SemanticsAction.focus), isFalse);
      expect(
        find.descendant(of: regionBox(_pad), matching: find.byType(Focus)),
        findsNothing,
      );
      handle.dispose();
    });
  });
}
