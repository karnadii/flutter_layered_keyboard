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

const _fastRepeat = KeyboardRepeatConfig(
  initialDelay: Duration(milliseconds: 100),
  startInterval: Duration(milliseconds: 50),
  intervalStep: Duration.zero,
  rampTicks: 0,
  minInterval: Duration(milliseconds: 50),
);

Future<RegionHarness> _pump(
  WidgetTester tester, {
  DPadRegion region = const DPadRegion(),
  KeyboardRepeatConfig repeatConfig = const KeyboardRepeatConfig(),
  bool enableFocusNavigation = false,
}) => pumpRegionKeyboard(
  tester,
  layout: _layout,
  regions: {_pad: region},
  repeatConfig: repeatConfig,
  enableFocusNavigation: enableFocusNavigation,
);

void main() {
  group('D-pad region', () {
    testWidgets('each sector types its arrow', (tester) async {
      final harness = await _pump(tester);
      final centre = regionCenter(tester, _pad);

      final gesture = await tester.startGesture(centre + const Offset(20, 0));
      await tester.pump();
      await gesture.moveTo(centre + const Offset(0, -20));
      await tester.pump();
      await gesture.moveTo(centre + const Offset(-20, 0));
      await tester.pump();
      await gesture.moveTo(centre + const Offset(0, 20));
      await tester.pump();

      expect(harness.tappedActionsAfter(0), [
        const KeyboardAction.arrowRight(),
        const KeyboardAction.arrowUp(),
        const KeyboardAction.arrowLeft(),
        const KeyboardAction.arrowDown(),
      ]);

      await gesture.up();
      await tester.pump();
    });

    testWidgets('repeats with the keymap timing and switches at once', (
      tester,
    ) async {
      final harness = await _pump(tester, repeatConfig: _fastRepeat);
      final centre = regionCenter(tester, _pad);

      final gesture = await tester.startGesture(centre + const Offset(20, 0));
      await tester.pump();
      expect(harness.tappedActionsAfter(0), [
        const KeyboardAction.arrowRight(),
      ]);

      await tester.pump(const Duration(milliseconds: 90));
      expect(harness.repeatedActionsAfter(0), isEmpty);
      await tester.pump(const Duration(milliseconds: 20));
      expect(harness.repeatedActionsAfter(0), [
        const KeyboardAction.arrowRight(),
      ]);
      await tester.pump(const Duration(milliseconds: 50));
      expect(harness.repeatedActionsAfter(0), [
        const KeyboardAction.arrowRight(),
        const KeyboardAction.arrowRight(),
      ]);

      await gesture.moveTo(centre + const Offset(0, -20));
      await tester.pump();
      expect(harness.tappedActionsAfter(0), [
        const KeyboardAction.arrowRight(),
        const KeyboardAction.arrowUp(),
      ]);
      await tester.pump(const Duration(milliseconds: 100));
      expect(
        harness.repeatedActionsAfter(0).last,
        const KeyboardAction.arrowUp(),
      );

      await gesture.up();
      await tester.pump();
    });

    testWidgets('the centre stops repeating', (tester) async {
      final harness = await _pump(
        tester,
        region: const DPadRegion(centerAction: KeyboardAction.enter()),
        repeatConfig: _fastRepeat,
      );
      final centre = regionCenter(tester, _pad);

      final gesture = await tester.startGesture(centre + const Offset(20, 0));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 110));
      expect(harness.repeatedActionsAfter(0), isNotEmpty);

      await gesture.moveTo(centre);
      await tester.pump();
      final repeats = harness.repeatedActionsAfter(0).length;
      await tester.pump(const Duration(milliseconds: 500));
      expect(harness.repeatedActionsAfter(0), hasLength(repeats));

      await gesture.up();
      await tester.pump();
    });

    testWidgets('stops repeating when the region is removed', (tester) async {
      final harness = await _pump(tester, repeatConfig: _fastRepeat);
      final centre = regionCenter(tester, _pad);

      final gesture = await tester.startGesture(centre + const Offset(20, 0));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 110));
      final repeats = harness.repeatedActionsAfter(0).length;
      expect(repeats, greaterThan(0));

      harness.controller.switchLayer('plain');
      await tester.pumpAndSettle();
      final repeatsAfterRemoval = harness.repeatedActionsAfter(0).length;
      await tester.pump(const Duration(milliseconds: 500));
      expect(
        harness.repeatedActionsAfter(0),
        hasLength(repeatsAfterRemoval),
        reason: 'the repeat timer stops with the region',
      );

      await gesture.up();
      await tester.pumpAndSettle();
      expect(
        harness.regionEvents.whereType<RegionTouchEndEvent>(),
        hasLength(1),
      );
    });

    testWidgets('the centre action fires on release inside it', (tester) async {
      final harness = await _pump(
        tester,
        region: const DPadRegion(centerAction: KeyboardAction.enter()),
      );
      final centre = regionCenter(tester, _pad);

      var gesture = await tester.startGesture(centre);
      await tester.pump();
      expect(harness.tappedActionsAfter(0), isEmpty);
      await gesture.up();
      await tester.pump();
      expect(harness.tappedActionsAfter(0), [const KeyboardAction.enter()]);

      final mark = harness.keyEvents.length;
      gesture = await tester.startGesture(centre);
      await tester.pump();
      await gesture.moveTo(centre + const Offset(20, 0));
      await tester.pump();
      await gesture.up();
      await tester.pump();
      expect(harness.tappedActionsAfter(mark), [
        const KeyboardAction.arrowRight(),
      ], reason: 'releasing outside the centre does not tap it');
    });

    testWidgets('without a centre action the centre types nothing', (
      tester,
    ) async {
      final harness = await _pump(tester);
      final centre = regionCenter(tester, _pad);

      final gesture = await tester.startGesture(centre);
      await tester.pump();
      await gesture.up();
      await tester.pump();

      expect(harness.tappedActionsAfter(0), isEmpty);
    });

    testWidgets('offers screen reader actions for its parts', (tester) async {
      final harness = await _pump(
        tester,
        region: const DPadRegion(centerAction: KeyboardAction.enter()),
        enableFocusNavigation: true,
      );
      final handle = tester.ensureSemantics();
      final semantics = find.descendant(
        of: regionBox(_pad),
        matching: find.byType(Semantics),
      );
      final node = tester.getSemantics(semantics);
      final data = node.getSemanticsData();

      final actionIds = data.customSemanticsActionIds ?? const <int>[];
      final labels = actionIds
          .map(CustomSemanticsAction.getAction)
          .map((action) => action?.label)
          .toSet();
      expect(labels, containsAll(['Up', 'Down', 'Left', 'Right', 'Enter']));
      expect(data.hasAction(SemanticsAction.focus), isFalse);
      expect(
        find.descendant(of: regionBox(_pad), matching: find.byType(Focus)),
        findsNothing,
        reason: 'the keyboard D-pad already moves between keys',
      );

      final upId = actionIds.firstWhere(
        (id) => CustomSemanticsAction.getAction(id)?.label == 'Up',
      );
      tester.binding.renderViews.first.owner!.semanticsOwner!.performAction(
        node.id,
        SemanticsAction.customAction,
        upId,
      );
      await tester.pump();
      expect(harness.tappedActionsAfter(0), [const KeyboardAction.arrowUp()]);

      handle.dispose();
    });
  });
}
