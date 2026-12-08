import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/src/widgets/keyboard_body.dart';
import 'package:flutter_test/flutter_test.dart';

import 'keyboard_harness.dart';

const _pad = 'pad';
const _a = KeyBinding(action: KeyboardAction.character('a'), label: 'a');
const _region = TrackpadRegion(semanticLabel: 'Touch area');

const _layout = KeyboardLayout(
  'regions',
  ColumnNode([
    LayoutChild.flex(
      RowNode([
        LayoutChild.flex(KeySlot(KeyId('a')), 1),
        LayoutChild.flex(RegionSlot(_pad), 2),
      ]),
      1,
    ),
  ]),
);

KeyboardKeymap _keymap({
  Map<String, KeyboardRegion> regions = const {_pad: _region},
}) => KeyboardKeymap(
  name: 'regions',
  defaultLayerName: 'default',
  layouts: const {'regions': _layout},
  layers: {
    'default': KeyboardLayer(
      name: 'default',
      layoutId: 'regions',
      bindings: const {KeyId('a'): _a},
      regions: regions,
    ),
    // The same layout without the region, to remove it mid-touch.
    'plain': const KeyboardLayer(
      name: 'plain',
      layoutId: 'regions',
      bindings: {KeyId('a'): _a},
    ),
  },
);

class _RegionHarness {
  _RegionHarness(this.controller);

  final LayeredKeyboardController controller;
  final List<KeyboardRegionEvent> regionEvents = [];
  final List<LayeredKeyboardEvent> keyEvents = [];
}

Future<_RegionHarness> _pump(
  WidgetTester tester,
  KeyboardKeymap keymap, {
  double width = 400,
  double? height,
  double? bodyUnits,
  bool enableFocusNavigation = false,
}) async {
  final controller = LayeredKeyboardController(keymap: keymap);
  addTearDown(controller.dispose);
  final harness = _RegionHarness(controller);
  controller.addRegionEventListener(harness.regionEvents.add);
  controller.addKeyEventListener(harness.keyEvents.add);
  await pumpHosted(
    tester,
    LayeredKeyboard(
      controller: controller,
      theme: KeyboardThemes.gboardLight,
      feedback: KeyboardFeedback.none,
      height: height,
      bodyUnits: bodyUnits,
      enableFocusNavigation: enableFocusNavigation,
    ),
    width: width,
  );
  return harness;
}

Finder get _regionBox => find.byKey(const ValueKey('region:pad'));

/// The events emitted since [mark].
List<T> _after<T>(List<T> events, int mark) => events.sublist(mark);

void main() {
  group('trackpad events', () {
    testWidgets('a drag reports start, move and end, without a tap', (
      tester,
    ) async {
      final harness = await _pump(tester, _keymap());
      final center = tester.getCenter(_regionBox);

      final gesture = await tester.startGesture(center, pointer: 1);
      await tester.pump();
      expect(harness.regionEvents, [
        const RegionTouchStartEvent(regionId: _pad),
      ]);

      var mark = harness.regionEvents.length;
      await gesture.moveBy(const Offset(40, -12));
      await tester.pump();
      expect(_after(harness.regionEvents, mark), [
        const TrackpadMoveEvent(regionId: _pad, delta: Offset(40, -12)),
      ]);

      mark = harness.regionEvents.length;
      await gesture.up();
      await tester.pump();
      expect(_after(harness.regionEvents, mark), [
        const RegionTouchEndEvent(regionId: _pad),
      ]);
      expect(harness.keyEvents, isEmpty);
    });

    testWidgets('a still finger taps', (tester) async {
      final harness = await _pump(tester, _keymap());

      await tester.tapAt(tester.getCenter(_regionBox));
      await tester.pump();

      expect(harness.regionEvents, [
        const RegionTouchStartEvent(regionId: _pad),
        const TrackpadTapEvent(regionId: _pad),
        const RegionTouchEndEvent(regionId: _pad),
      ]);
    });

    testWidgets('two fingers scroll by their centroid delta', (tester) async {
      final harness = await _pump(tester, _keymap());
      final center = tester.getCenter(_regionBox);
      final first = await tester.startGesture(
        center - const Offset(20, 0),
        pointer: 1,
      );
      final second = await tester.startGesture(
        center + const Offset(20, 0),
        pointer: 2,
      );
      await tester.pump();
      expect(harness.regionEvents, [
        const RegionTouchStartEvent(regionId: _pad),
      ]);

      var mark = harness.regionEvents.length;
      await first.moveBy(const Offset(30, 10));
      await tester.pump();
      expect(_after(harness.regionEvents, mark), [
        const TrackpadScrollEvent(regionId: _pad, delta: Offset(15, 5)),
      ]);

      mark = harness.regionEvents.length;
      await second.moveBy(const Offset(20, 40));
      await tester.pump();
      expect(_after(harness.regionEvents, mark), [
        const TrackpadScrollEvent(regionId: _pad, delta: Offset(10, 20)),
      ]);

      mark = harness.regionEvents.length;
      await first.up();
      await tester.pump();
      expect(_after(harness.regionEvents, mark), isEmpty);
      await second.up();
      await tester.pump();
      expect(_after(harness.regionEvents, mark), [
        const RegionTouchEndEvent(regionId: _pad),
      ]);
    });

    testWidgets('two fingers tapping report a two-finger tap', (tester) async {
      final harness = await _pump(tester, _keymap());
      final center = tester.getCenter(_regionBox);
      final first = await tester.startGesture(
        center - const Offset(20, 0),
        pointer: 1,
      );
      final second = await tester.startGesture(
        center + const Offset(20, 0),
        pointer: 2,
      );
      await tester.pump();

      await first.up();
      await tester.pump();
      await second.up();
      await tester.pump();

      expect(harness.regionEvents, [
        const RegionTouchStartEvent(regionId: _pad),
        const TrackpadTwoFingerTapEvent(regionId: _pad),
        const RegionTouchEndEvent(regionId: _pad),
      ]);
    });

    testWidgets('jitter within the slop keeps a two-finger tap', (
      tester,
    ) async {
      final harness = await _pump(tester, _keymap());
      final center = tester.getCenter(_regionBox);
      final first = await tester.startGesture(
        center - const Offset(20, 0),
        pointer: 1,
      );
      final second = await tester.startGesture(
        center + const Offset(20, 0),
        pointer: 2,
      );
      await tester.pump();
      await first.moveBy(const Offset(1, 1));
      await second.moveBy(const Offset(-1, 0));
      await tester.pump();

      await first.up();
      await second.up();
      await tester.pump();

      expect(
        harness.regionEvents,
        contains(const TrackpadTwoFingerTapEvent(regionId: _pad)),
      );
      expect(
        harness.regionEvents.last,
        const RegionTouchEndEvent(regionId: _pad),
      );
    });

    testWidgets('a cancel ends without a tap', (tester) async {
      final harness = await _pump(tester, _keymap());

      final gesture = await tester.startGesture(
        tester.getCenter(_regionBox),
        pointer: 1,
      );
      await tester.pump();
      await gesture.cancel();
      await tester.pump();

      expect(harness.regionEvents, [
        const RegionTouchStartEvent(regionId: _pad),
        const RegionTouchEndEvent(regionId: _pad),
      ]);
    });
  });

  group('region ownership', () {
    testWidgets('an unbound region draws nothing and takes no touches', (
      tester,
    ) async {
      final harness = await _pump(tester, _keymap(regions: const {}));
      final body = tester.getRect(find.byType(KeyboardBody));
      expect(_regionBox, findsNothing);

      await tester.tapAt(Offset(body.right - 20, body.center.dy));
      await tester.pumpAndSettle();

      expect(harness.regionEvents, isEmpty);
      expect(harness.keyEvents, isEmpty);
    });

    testWidgets('a region over a key wins the touch there', (tester) async {
      final harness = await _pump(tester, _overlapKeymap(regionLast: true));
      final body = tester.getRect(find.byType(KeyboardBody));
      final overlap = Offset(body.center.dx - 25, body.center.dy);

      await tester.tapAt(overlap);
      await tester.pumpAndSettle();

      expect(harness.regionEvents, [
        const RegionTouchStartEvent(regionId: _pad),
        const TrackpadTapEvent(regionId: _pad),
        const RegionTouchEndEvent(regionId: _pad),
      ]);
      expect(harness.keyEvents, isEmpty);
    });

    testWidgets('a key over a region wins the touch there', (tester) async {
      final harness = await _pump(tester, _overlapKeymap(regionLast: false));
      final body = tester.getRect(find.byType(KeyboardBody));
      final overlap = Offset(body.center.dx - 25, body.center.dy);

      await tester.tapAt(overlap);
      await tester.pumpAndSettle();

      expect(
        harness.keyEvents.where(
          (event) => event.type == LayeredKeyboardEventType.keyTap,
        ),
        hasLength(1),
      );
      expect(harness.regionEvents, isEmpty);
    });

    testWidgets('a drag from a region over keys types nothing', (tester) async {
      final harness = await _pump(tester, _overlapKeymap(regionLast: true));
      final body = tester.getRect(find.byType(KeyboardBody));
      final center = Offset(body.center.dx - 25, body.center.dy);

      final gesture = await tester.startGesture(center, pointer: 1);
      await tester.pump();
      await gesture.moveBy(const Offset(40, 0));
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();

      expect(
        harness.keyEvents,
        isEmpty,
        reason: 'a pointer bound to a region never presses a key',
      );
      expect(harness.controller.pressedKeys.value, isEmpty);
      expect(harness.regionEvents.whereType<TrackpadMoveEvent>(), hasLength(1));
    });

    testWidgets('a region drag does not scroll the pinned grid', (
      tester,
    ) async {
      final harness = await _pump(tester, _tallKeymap(), height: 200);
      final scroll = tester
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position;
      expect(scroll.maxScrollExtent, greaterThan(0));

      final gesture = await tester.startGesture(
        tester.getCenter(_regionBox),
        pointer: 1,
      );
      await tester.pump();
      await gesture.moveBy(const Offset(0, -40));
      await tester.pump();
      await gesture.moveBy(const Offset(0, -40));
      await tester.pump();

      expect(
        scroll.pixels,
        0,
        reason: 'the region owns its drag, not the grid',
      );
      expect(harness.regionEvents.whereType<TrackpadMoveEvent>(), hasLength(2));

      await gesture.up();
      await tester.pumpAndSettle();
    });

    testWidgets('a removed region still ends its touch exactly once', (
      tester,
    ) async {
      final harness = await _pump(tester, _keymap());
      final gesture = await tester.startGesture(
        tester.getCenter(_regionBox),
        pointer: 1,
      );
      await tester.pump();

      harness.controller.switchLayer('plain');
      await tester.pumpAndSettle();
      expect(_regionBox, findsNothing);
      expect(
        harness.regionEvents.whereType<RegionTouchEndEvent>(),
        isEmpty,
        reason: 'the touch is not over while the finger is down',
      );

      await gesture.moveBy(const Offset(5, 5));
      await tester.pump();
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
      expect(harness.regionEvents.whereType<TrackpadTapEvent>(), isEmpty);

      await tester.pumpAndSettle();
      expect(
        harness.regionEvents.whereType<RegionTouchEndEvent>(),
        hasLength(1),
        reason: 'the lift after removal adds nothing',
      );
    });

    testWidgets('disposing the keyboard ends a held touch', (tester) async {
      final controller = LayeredKeyboardController(keymap: _keymap());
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

      final gesture = await tester.startGesture(
        tester.getCenter(_regionBox),
        pointer: 1,
      );
      await tester.pump();

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      expect(events, [
        const RegionTouchStartEvent(regionId: _pad),
        const RegionTouchEndEvent(regionId: _pad),
      ]);

      await gesture.up();
      await tester.pumpAndSettle();
      expect(
        events.whereType<RegionTouchEndEvent>(),
        hasLength(1),
        reason: 'the pointer up after disposal adds nothing',
      );
    });
  });

  group('region accessibility', () {
    testWidgets('the region has a label and no focus', (tester) async {
      final harness = await _pump(
        tester,
        _keymap(),
        enableFocusNavigation: true,
      );
      final handle = tester.ensureSemantics();
      final primaryBefore = FocusManager.instance.primaryFocus;

      expect(find.semantics.byLabel('Touch area'), findsOneWidget);
      final data = tester
          .getSemantics(
            find.descendant(of: _regionBox, matching: find.byType(Semantics)),
          )
          .getSemanticsData();
      expect(data.label, 'Touch area');
      expect(data.hasAction(SemanticsAction.focus), isFalse);
      expect(data.hasAction(SemanticsAction.tap), isFalse);
      expect(
        find.descendant(of: _regionBox, matching: find.byType(Focus)),
        findsNothing,
        reason: 'a trackpad cannot be operated by a D-pad',
      );

      await tester.tapAt(tester.getCenter(_regionBox));
      await tester.pumpAndSettle();

      expect(FocusManager.instance.primaryFocus, primaryBefore);
      expect(harness.controller.focusedKey, isNull);
      handle.dispose();
    });
  });
}

KeyboardKeymap _overlapKeymap({required bool regionLast}) {
  const key = PlacedChild(KeySlot(KeyId('a')), x: 0, y: 0, width: 1, height: 1);
  const region = PlacedChild(RegionSlot(_pad), x: 0, y: 0, width: 1, height: 1);
  return KeyboardKeymap(
    name: 'overlap',
    defaultLayerName: 'default',
    layouts: {
      'overlap': KeyboardLayout(
        'overlap',
        CanvasNode(
          width: 2,
          height: 1,
          children: regionLast ? [key, region] : [region, key],
        ),
      ),
    },
    layers: {
      'default': const KeyboardLayer(
        name: 'default',
        layoutId: 'overlap',
        bindings: {KeyId('a'): _a},
        regions: {_pad: _region},
      ),
    },
  );
}

KeyboardKeymap _tallKeymap() {
  const row = RowNode([
    LayoutChild.flex(RegionSlot(_pad), 1),
    LayoutChild.flex(KeySlot(KeyId('a')), 1),
  ]);
  return const KeyboardKeymap(
    name: 'tall',
    defaultLayerName: 'default',
    layouts: {
      'tall': KeyboardLayout(
        'tall',
        ColumnNode([
          LayoutChild.flex(row, 1),
          LayoutChild.flex(RowNode([]), 1),
          LayoutChild.flex(RowNode([]), 1),
          LayoutChild.flex(RowNode([]), 1),
          LayoutChild.flex(RowNode([]), 1),
          LayoutChild.flex(RowNode([]), 1),
        ]),
        pinnedRoot: RowNode([LayoutChild.flex(KeySlot(KeyId('pinned')), 4)]),
      ),
    },
    layers: {
      'default': KeyboardLayer(
        name: 'default',
        layoutId: 'tall',
        bindings: {KeyId('a'): _a, KeyId('pinned'): _a},
        regions: {_pad: _region},
      ),
    },
  );
}
