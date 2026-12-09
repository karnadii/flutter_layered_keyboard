import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';

import 'region_harness.dart';

const _pad = 'pad';

const _padLayout = KeyboardLayout(
  'regions',
  RowNode([LayoutChild.flex(RegionSlot(_pad), 1)]),
);

const _trackpad = TrackpadRegion();

/// The region is in the scrolling key area of this layout.
const _regionInScrolling = KeyboardLayout(
  'scrolling',
  ColumnNode([
    LayoutChild.flex(RegionSlot(_pad), 1),
    LayoutChild.flex(RowNode([]), 1),
  ]),
);

/// The same region id, but in the pinned rows.
const _regionInPinned = KeyboardLayout(
  'pinned',
  ColumnNode([LayoutChild.flex(RowNode([]), 1)]),
  pinnedRoot: RowNode([LayoutChild.flex(RegionSlot(_pad), 1)]),
);

KeyboardKeymap _keymap({
  Map<String, KeyboardRegion> baseRegions = const {_pad: _trackpad},
  Map<String, KeyboardRegion>? overlayRegions,
  String overlayName = 'overlay',
  String overlayLayoutId = 'regions',
}) => KeyboardKeymap(
  name: 'regions',
  defaultLayerName: 'default',
  layouts: const {'regions': _padLayout},
  layers: {
    'default': KeyboardLayer(
      name: 'default',
      layoutId: 'regions',
      bindings: const {},
      regions: baseRegions,
    ),
    overlayName: KeyboardLayer(
      name: overlayName,
      layoutId: overlayLayoutId,
      bindings: const {},
      regions: overlayRegions ?? const {},
    ),
  },
);

void main() {
  group('region engine lifecycle', () {
    testWidgets('an engine exists as soon as a layer binds its region', (
      tester,
    ) async {
      final harness = await pumpRegionKeyboard(
        tester,
        layout: _padLayout,
        regions: const {_pad: _trackpad},
      );

      expect(harness.controller.regionEngines.engineFor(_pad), isNotNull);

      harness.controller.switchLayer('plain');
      await tester.pump();
      expect(harness.controller.regionEngines.engineFor(_pad), isNull);

      harness.controller.switchLayer('default');
      await tester.pump();
      expect(harness.controller.regionEngines.engineFor(_pad), isNotNull);

      harness.controller.keymap = _keymap(
        baseRegions: const {_pad: JoystickRegion(output: StickOutput.arrows())},
      );
      await tester.pump();
      expect(
        harness.controller.regionEngines.engineFor(_pad)!.region,
        isA<JoystickRegion>(),
      );
    });

    testWidgets('engine state survives a surface re-mount', (tester) async {
      final harness = await pumpRegionKeymap(
        tester,
        const KeyboardKeymap(
          name: 'remount',
          defaultLayerName: 'default',
          layouts: {'scrolling': _regionInScrolling, 'pinned': _regionInPinned},
          layers: {
            'default': KeyboardLayer(
              name: 'default',
              layoutId: 'scrolling',
              bindings: {},
              regions: {_pad: JoystickRegion(output: StickOutput.arrows())},
            ),
            'moved': KeyboardLayer(
              name: 'moved',
              layoutId: 'pinned',
              bindings: {},
              regions: {_pad: KeyboardRegion.transparent()},
            ),
          },
        ),
      );
      final rect = tester.getRect(regionBox(_pad));
      final radius = math.min(rect.width, rect.height) / 2;
      final gesture = await tester.startGesture(rect.center);
      await tester.pump();

      final engine = harness.controller.regionEngines.engineFor(_pad);
      expect(engine, isNotNull);
      await gesture.moveBy(Offset(radius * 0.5, 0));
      await tester.pump();
      expect(engine!.visuals.vector.dx, greaterThan(0));
      final moves = harness.regionEvents.whereType<JoystickMoveEvent>().length;

      // The region moves from the scrolling body to the pinned rows, so its
      // widget is disposed and a new one is mounted while the finger stays.
      // The layer above keeps it through a transparent binding.
      harness.controller.toggleLayer('moved');
      await tester.pumpAndSettle();

      expect(harness.controller.regionEngines.engineFor(_pad), same(engine));
      expect(engine.visuals.vector.dx, greaterThan(0));
      await gesture.moveBy(Offset(0, radius * 0.5));
      await tester.pump();
      expect(
        harness.regionEvents.whereType<JoystickMoveEvent>().length,
        greaterThan(moves),
      );

      await gesture.up();
      await tester.pumpAndSettle();
    });
  });

  group('per-finger forwarding', () {
    testWidgets('a lift is forwarded while another finger stays down', (
      tester,
    ) async {
      final harness = await pumpRegionKeyboard(
        tester,
        layout: _padLayout,
        regions: const {_pad: _trackpad},
      );
      final centre = regionCenter(tester, _pad);
      final first = await tester.startGesture(
        centre - const Offset(20, 0),
        pointer: 1,
      );
      final second = await tester.startGesture(
        centre + const Offset(20, 0),
        pointer: 2,
      );
      await tester.pump();
      final mark = harness.regionEvents.length;

      await first.up();
      await tester.pump();
      expect(harness.regionEvents, hasLength(mark));

      // One finger is left, so this is pointer motion, not a two-finger
      // scroll. It only happens if the engine saw the first lift.
      await second.moveBy(const Offset(30, 0));
      await tester.pump();
      expect(harness.regionEventsAfter(mark), [
        const TrackpadMoveEvent(regionId: _pad, delta: Offset(30, 0)),
      ]);

      await second.up();
      await tester.pump();
      expect(
        harness.regionEvents.whereType<RegionTouchEndEvent>(),
        hasLength(1),
      );
    });

    testWidgets('a cancel is forwarded while another finger stays down', (
      tester,
    ) async {
      final harness = await pumpRegionKeyboard(
        tester,
        layout: _padLayout,
        regions: const {_pad: _trackpad},
      );
      final centre = regionCenter(tester, _pad);
      final first = await tester.startGesture(
        centre - const Offset(20, 0),
        pointer: 1,
      );
      final second = await tester.startGesture(
        centre + const Offset(20, 0),
        pointer: 2,
      );
      await tester.pump();
      final mark = harness.regionEvents.length;

      await first.cancel();
      await tester.pump();
      expect(harness.regionEvents, hasLength(mark));

      await second.moveBy(const Offset(30, 0));
      await tester.pump();
      expect(harness.regionEventsAfter(mark), [
        const TrackpadMoveEvent(regionId: _pad, delta: Offset(30, 0)),
      ]);

      await second.cancel();
      await tester.pump();
      expect(
        harness.regionEvents.whereType<RegionTouchEndEvent>(),
        hasLength(1),
      );
      expect(harness.regionEvents.whereType<TrackpadTapEvent>(), isEmpty);
    });

    testWidgets('contacts carry pressure, radius and time', (tester) async {
      final harness = await pumpRegionKeyboard(
        tester,
        layout: _padLayout,
        regions: const {_pad: _trackpad},
      );
      final rect = tester.getRect(regionBox(_pad));
      final centre = rect.center;
      const pointer = 7;

      await tester.sendEventToBinding(
        PointerDownEvent(
          pointer: pointer,
          position: centre,
          viewId: tester.view.viewId,
          pressure: 0.5,
          pressureMin: 0.1,
          pressureMax: 0.9,
          radiusMajor: 3.5,
          timeStamp: const Duration(milliseconds: 123),
        ),
      );
      await tester.pump();

      final engine = harness.controller.regionEngines.engineFor(_pad)!;
      var contact = engine.contacts[pointer]!;
      expect(contact.localPosition, centre - rect.topLeft);
      expect(contact.regionRect, rect);
      expect(contact.pressure, 0.5);
      expect(contact.pressureMin, 0.1);
      expect(contact.pressureMax, 0.9);
      expect(contact.radiusMajor, 3.5);
      expect(contact.timeStamp, const Duration(milliseconds: 123));

      await tester.sendEventToBinding(
        PointerMoveEvent(
          pointer: pointer,
          position: centre + const Offset(20, 0),
          delta: const Offset(20, 0),
          viewId: tester.view.viewId,
          pressure: 0.6,
          pressureMin: 0.1,
          pressureMax: 0.9,
          radiusMajor: 4,
          timeStamp: const Duration(milliseconds: 200),
        ),
      );
      await tester.pump();
      contact = engine.contacts[pointer]!;
      expect(
        contact.localPosition,
        centre + const Offset(20, 0) - rect.topLeft,
      );
      expect(contact.delta, const Offset(20, 0));
      expect(contact.pressure, 0.6);
      expect(contact.radiusMajor, 4);
      expect(contact.timeStamp, const Duration(milliseconds: 200));

      await tester.sendEventToBinding(
        PointerUpEvent(
          pointer: pointer,
          position: centre + const Offset(20, 0),
          viewId: tester.view.viewId,
        ),
      );
      await tester.pump();
      expect(engine.contacts, isEmpty);
    });
  });

  group('region layers', () {
    testWidgets('a transparent region falls through to a lower layer', (
      tester,
    ) async {
      final harness = await pumpRegionKeymap(
        tester,
        _keymap(overlayRegions: const {_pad: KeyboardRegion.transparent()}),
      );
      harness.controller.toggleLayer('overlay');
      await tester.pump();

      await tester.tapAt(regionCenter(tester, _pad));
      await tester.pump();

      expect(harness.regionEvents, [
        const RegionTouchStartEvent(regionId: _pad),
        const TrackpadTapEvent(regionId: _pad),
        const RegionTouchEndEvent(regionId: _pad),
      ]);
    });

    testWidgets('a transparent region on a momentary layer keeps the '
        'trackpad underneath', (tester) async {
      final harness = await pumpRegionKeymap(
        tester,
        _keymap(
          overlayName: 'fn',
          overlayRegions: const {_pad: KeyboardRegion.transparent()},
        ),
      );
      const fn = KeyBinding(
        action: KeyboardAction.layerMomentary('fn'),
        label: 'fn',
      );
      harness.controller.pressKey(fn);
      await tester.pump();

      final gesture = await tester.startGesture(
        regionCenter(tester, _pad),
        pointer: 1,
      );
      await tester.pump();
      await gesture.moveBy(const Offset(30, 0));
      await tester.pump();
      expect(harness.regionEvents.whereType<TrackpadMoveEvent>(), hasLength(1));

      harness.controller.releaseKey(fn);
      await tester.pump();
      expect(
        harness.regionEvents.whereType<RegionTouchEndEvent>(),
        isEmpty,
        reason: 'the layer change does not end the touch',
      );

      await gesture.moveBy(const Offset(30, 0));
      await tester.pump();
      expect(harness.regionEvents.whereType<TrackpadMoveEvent>(), hasLength(2));

      await gesture.up();
      await tester.pump();
      expect(
        harness.regionEvents.whereType<RegionTouchEndEvent>(),
        hasLength(1),
      );
    });

    testWidgets('keepUntilLift keeps the engine across a momentary layer', (
      tester,
    ) async {
      final harness = await pumpRegionKeymap(
        tester,
        _keymap(overlayName: 'fn', overlayRegions: const {_pad: DPadRegion()}),
      );
      const fn = KeyBinding(
        action: KeyboardAction.layerMomentary('fn'),
        label: 'fn',
      );
      final gesture = await tester.startGesture(
        regionCenter(tester, _pad),
        pointer: 1,
      );
      await tester.pump();
      await gesture.moveBy(const Offset(30, 0));
      await tester.pump();
      final engine = harness.controller.regionEngines.engineFor(_pad);

      harness.controller.pressKey(fn);
      await tester.pump();
      expect(harness.controller.regionEngines.engineFor(_pad), same(engine));
      expect(harness.regionEvents.whereType<RegionTouchEndEvent>(), isEmpty);

      await gesture.moveBy(const Offset(30, 0));
      await tester.pump();
      expect(harness.regionEvents.whereType<TrackpadMoveEvent>(), hasLength(2));

      harness.controller.releaseKey(fn);
      await tester.pump();
      await gesture.up();
      await tester.pump();
      expect(
        harness.regionEvents.whereType<RegionTouchEndEvent>(),
        hasLength(1),
      );
    });

    testWidgets('keepUntilLift keeps the engine when the slot disappears', (
      tester,
    ) async {
      final harness = await pumpRegionKeyboard(
        tester,
        layout: _padLayout,
        regions: const {_pad: _trackpad},
      );
      final gesture = await tester.startGesture(
        regionCenter(tester, _pad),
        pointer: 1,
      );
      await tester.pump();
      await gesture.moveBy(const Offset(30, 0));
      await tester.pump();
      final engine = harness.controller.regionEngines.engineFor(_pad);

      harness.controller.switchLayer('plain');
      await tester.pumpAndSettle();
      expect(regionBox(_pad), findsNothing);
      expect(harness.controller.regionEngines.engineFor(_pad), same(engine));

      await gesture.moveBy(const Offset(30, 0));
      await tester.pump();
      expect(harness.regionEvents.whereType<TrackpadMoveEvent>(), hasLength(2));
      expect(harness.regionEvents.whereType<RegionTouchEndEvent>(), isEmpty);

      await gesture.up();
      await tester.pumpAndSettle();
      expect(
        harness.regionEvents.whereType<RegionTouchEndEvent>(),
        hasLength(1),
      );
    });

    testWidgets('handOver ends the old engine and starts the new binding', (
      tester,
    ) async {
      final harness = await pumpRegionKeymap(
        tester,
        _keymap(
          baseRegions: const {
            _pad: TrackpadRegion(layerChange: RegionLayerChange.handOver),
          },
          overlayName: 'fn',
          overlayRegions: const {
            _pad: JoystickRegion(output: StickOutput.arrows()),
          },
        ),
      );
      const fn = KeyBinding(
        action: KeyboardAction.layerMomentary('fn'),
        label: 'fn',
      );
      final gesture = await tester.startGesture(
        regionCenter(tester, _pad),
        pointer: 1,
      );
      await tester.pump();
      await gesture.moveBy(const Offset(30, 0));
      await tester.pump();
      final oldEngine = harness.controller.regionEngines.engineFor(_pad);
      final mark = harness.regionEvents.length;

      harness.controller.pressKey(fn);
      await tester.pump();

      final newEngine = harness.controller.regionEngines.engineFor(_pad);
      expect(newEngine, isNot(same(oldEngine)));
      expect(oldEngine!.isDisposed, isTrue);
      final after = harness.regionEventsAfter(mark);
      expect(after.take(2).toList(), [
        const RegionTouchEndEvent(regionId: _pad),
        const RegionTouchStartEvent(regionId: _pad),
      ]);
      expect(
        after.whereType<JoystickMoveEvent>(),
        isNotEmpty,
        reason: 'the held finger is replayed as a fresh contact',
      );

      await gesture.moveBy(const Offset(30, 0));
      await tester.pump();
      expect(harness.regionEvents.whereType<JoystickMoveEvent>(), isNotEmpty);

      await gesture.up();
      await tester.pump();
      expect(
        harness.regionEvents.whereType<RegionTouchEndEvent>(),
        hasLength(2),
        reason: 'the old and the new sequence each end once',
      );
    });

    testWidgets('handOver to a layer without a binding ends the touch', (
      tester,
    ) async {
      final harness = await pumpRegionKeymap(
        tester,
        _keymap(
          baseRegions: const {
            _pad: TrackpadRegion(layerChange: RegionLayerChange.handOver),
          },
          overlayName: 'plain',
        ),
      );
      final gesture = await tester.startGesture(
        regionCenter(tester, _pad),
        pointer: 1,
      );
      await tester.pump();
      final mark = harness.regionEvents.length;

      harness.controller.switchLayer('plain');
      await tester.pump();

      expect(harness.controller.regionEngines.engineFor(_pad), isNull);
      expect(harness.regionEventsAfter(mark), [
        const RegionTouchEndEvent(regionId: _pad),
      ]);

      await gesture.up();
      await tester.pump();
      expect(
        harness.regionEvents.whereType<RegionTouchEndEvent>(),
        hasLength(1),
      );
    });
  });

  testWidgets('no region events after the controller is disposed', (
    tester,
  ) async {
    final harness = await pumpRegionKeyboard(
      tester,
      layout: _padLayout,
      regions: const {_pad: _trackpad},
    );
    final gesture = await tester.startGesture(
      regionCenter(tester, _pad),
      pointer: 1,
    );
    await tester.pump();
    final mark = harness.regionEvents.length;

    harness.controller.dispose();
    await gesture.moveBy(const Offset(30, 0));
    await gesture.up();
    await tester.pump();

    expect(harness.regionEvents, hasLength(mark));
  });
}
