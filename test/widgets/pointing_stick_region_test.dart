import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';

import 'keyboard_harness.dart';
import 'region_harness.dart';

const _pad = 'pad';
const _key = 'a';
const _a = KeyBinding(action: KeyboardAction.character('a'), label: 'a');

const _layout = KeyboardLayout(
  'regions',
  RowNode([LayoutChild.flex(RegionSlot(_pad), 1)]),
);

Future<RegionHarness> _pump(
  WidgetTester tester, {
  PointingStickRegion region = const PointingStickRegion(),
  KeyboardFeedback feedback = KeyboardFeedback.none,
}) => pumpRegionKeyboard(
  tester,
  layout: _layout,
  regions: {_pad: region},
  feedback: feedback,
);

void main() {
  group('pointing stick region', () {
    testWidgets('picks the 4-way sector of the offset', (tester) async {
      final harness = await _pump(tester);
      final centre = regionCenter(tester, _pad);

      final gesture = await tester.startGesture(centre);
      await tester.pump();
      await gesture.moveTo(centre + const Offset(40, 0));
      await tester.pump();
      await gesture.moveTo(centre + const Offset(0, -40));
      await tester.pump();
      await gesture.moveTo(centre + const Offset(-40, 0));
      await tester.pump();
      await gesture.moveTo(centre + const Offset(0, 40));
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

    testWidgets('repeats faster the further the finger is', (tester) async {
      final harness = await _pump(
        tester,
        region: const PointingStickRegion(
          slowInterval: Duration(milliseconds: 1000),
          fastInterval: Duration(milliseconds: 100),
          slowDistance: 0,
          fastDistance: 100,
        ),
      );
      final centre = regionCenter(tester, _pad);

      final gesture = await tester.startGesture(centre);
      await tester.pump();
      // 50 px is half way, so the interval is 550 ms.
      await gesture.moveBy(const Offset(50, 0));
      await tester.pump();
      expect(harness.tappedActionsAfter(0), [
        const KeyboardAction.arrowRight(),
      ]);

      await tester.pump(const Duration(milliseconds: 500));
      expect(harness.repeatedActionsAfter(0), isEmpty);
      await tester.pump(const Duration(milliseconds: 60));
      expect(harness.repeatedActionsAfter(0), [
        const KeyboardAction.arrowRight(),
      ]);

      // Switching sector at 100 px restarts the repeat at 100 ms.
      await gesture.moveBy(const Offset(0, -100));
      await tester.pump();
      expect(harness.tappedActionsAfter(0), [
        const KeyboardAction.arrowRight(),
        const KeyboardAction.arrowUp(),
      ]);
      await tester.pump(const Duration(milliseconds: 110));
      expect(harness.repeatedActionsAfter(0), [
        const KeyboardAction.arrowRight(),
        const KeyboardAction.arrowUp(),
      ]);

      await gesture.up();
      await tester.pump();
    });

    testWidgets('stays quiet inside the dead zone', (tester) async {
      final harness = await _pump(tester);
      final centre = regionCenter(tester, _pad);

      final gesture = await tester.startGesture(centre);
      await tester.pump();
      await gesture.moveBy(const Offset(2, 0));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      expect(harness.tappedActionsAfter(0), isEmpty);
      expect(harness.repeatedActionsAfter(0), isEmpty);

      await gesture.up();
      await tester.pump();
    });

    testWidgets('dims while held and releases the dim on removal', (
      tester,
    ) async {
      final harness = await _pump(tester);
      final centre = regionCenter(tester, _pad);

      final gesture = await tester.startGesture(centre);
      await tester.pump();
      expect(harness.controller.shouldDim, isTrue);

      await gesture.moveBy(const Offset(40, 0));
      await tester.pump();
      expect(harness.tappedActionsAfter(0), [
        const KeyboardAction.arrowRight(),
      ]);

      harness.controller.switchLayer('plain');
      await tester.pumpAndSettle();
      expect(regionBox(_pad), findsNothing);
      expect(harness.controller.shouldDim, isFalse);

      final repeats = harness.repeatedActionsAfter(0).length;
      await tester.pump(const Duration(seconds: 2));
      expect(
        harness.repeatedActionsAfter(0),
        hasLength(repeats),
        reason: 'the repeat timer stops with the region',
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
      expect(harness.controller.shouldDim, isFalse);
    });

    testWidgets('releases the dim when the keyboard is disposed', (
      tester,
    ) async {
      final controller = LayeredKeyboardController(
        keymap: const KeyboardKeymap(
          name: 'regions',
          defaultLayerName: 'default',
          layouts: {'regions': _layout},
          layers: {
            'default': KeyboardLayer(
              name: 'default',
              layoutId: 'regions',
              bindings: {},
              regions: {_pad: PointingStickRegion()},
            ),
          },
        ),
      );
      addTearDown(controller.dispose);
      final events = <KeyboardRegionEvent>[];
      controller.addRegionEventListener(events.add);
      await pumpHosted(
        tester,
        LayeredKeyboard(
          controller: controller,
          theme: KeyboardThemes.gboardLight,
          feedback: KeyboardFeedback.none,
        ),
      );

      final gesture = await tester.startGesture(regionCenter(tester, _pad));
      await tester.pump();
      expect(controller.shouldDim, isTrue);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      expect(controller.shouldDim, isFalse);
      expect(events.whereType<RegionTouchEndEvent>(), hasLength(1));

      await gesture.up();
      await tester.pumpAndSettle();
      expect(events.whereType<RegionTouchEndEvent>(), hasLength(1));
    });

    testWidgets('shows its arrow pad while held and removes it after', (
      tester,
    ) async {
      await _pump(tester);
      final centre = regionCenter(tester, _pad);
      const overlayKey = ValueKey('pointing-stick-overlay');

      final gesture = await tester.startGesture(centre);
      await tester.pump();
      expect(find.byKey(overlayKey), findsOneWidget);

      await gesture.moveBy(const Offset(40, 20));
      await tester.pump();
      expect(find.byKey(overlayKey), findsOneWidget);

      await gesture.up();
      await tester.pump();
      expect(find.byKey(overlayKey), findsNothing);
    });

    testWidgets('reports through KeyboardFeedback with the arrow binding', (
      tester,
    ) async {
      final feedback = RecordingFeedback();
      await _pump(tester, feedback: feedback);
      final centre = regionCenter(tester, _pad);

      final gesture = await tester.startGesture(centre);
      await tester.pump();
      await gesture.moveBy(const Offset(40, 0));
      await tester.pump();

      expect(feedback.types, contains(KeyboardFeedbackType.press));
      expect(feedback.keys.last!.action, const KeyboardAction.arrowRight());

      await gesture.up();
      await tester.pump();
    });

    testWidgets('offers screen reader actions for its directions', (
      tester,
    ) async {
      final harness = await _pump(
        tester,
        region: const PointingStickRegion(semanticLabel: 'Stick'),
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

      expect(data.label, 'Stick');
      expect(labels, containsAll(['Up', 'Down', 'Left', 'Right']));
      expect(data.hasAction(SemanticsAction.focus), isFalse);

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

    testWidgets('a finger that starts on the stick types no key below it', (
      tester,
    ) async {
      final harness = await pumpRegionKeyboard(
        tester,
        layout: const KeyboardLayout(
          'overlap',
          CanvasNode(
            width: 2,
            height: 1,
            children: [
              PlacedChild(
                KeySlot(KeyId(_key)),
                x: 0,
                y: 0,
                width: 1,
                height: 1,
              ),
              PlacedChild(RegionSlot(_pad), x: 0, y: 0, width: 1, height: 1),
            ],
          ),
        ),
        regions: const {_pad: PointingStickRegion()},
        bindings: const {KeyId(_key): _a},
      );
      final centre = regionCenter(tester, _pad);

      final gesture = await tester.startGesture(centre);
      await tester.pump();
      await gesture.moveBy(const Offset(40, 0));
      await tester.pump();
      await gesture.up();
      await tester.pump();

      expect(harness.tappedActionsAfter(0), [
        const KeyboardAction.arrowRight(),
      ]);
    });
  });
}
