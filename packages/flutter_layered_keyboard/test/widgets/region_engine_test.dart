import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/src/controller/keyboard_runtime.dart';
import 'package:flutter_test/flutter_test.dart';

import '../devices/fake_device_output.dart';
import 'region_harness.dart';

const _pad = 'pad';

const _padLayout = KeyboardLayout(
  'regions',
  RowNode([LayoutChild.flex(RegionSlot(_pad), 1)]),
);

const _touchpad = Control(TouchpadSensor(), TouchpadBinding());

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
  KeyboardSensor sensor = const TouchpadSensor(),
  SensorBinding base = const TouchpadBinding(),
  SensorBinding? overlay,
  String overlayName = 'overlay',
}) => layeredSensorKeymap(
  _padLayout,
  {_pad: sensor},
  [
    sensorLayer('default', {_pad: base}),
    sensorLayer(overlayName, {_pad: ?overlay}),
  ],
);

/// A pumped keyboard with a mouse and its device events.
class _Harness {
  _Harness(this.region, this.devices);

  final RegionHarness region;
  final FakeDeviceOutput devices;

  LayeredKeyboardController get controller => region.controller;

  List<({double dx, double dy})> get motions => devices.mouseMoves;

  List<({MouseButton button, bool isPressed})> get buttons =>
      devices.mouseButtonEvents;
}

Future<_Harness> _pump(
  WidgetTester tester, {
  KeyboardKeymap? keymap,
  KeyboardLayout? layout,
  Map<String, Control> regions = const {_pad: _touchpad},
  double? height,
}) async {
  final devices = FakeDeviceOutput(mouseButtons: 3);
  addTearDown(devices.dispose);
  final harness = keymap != null
      ? await pumpRegionKeymap(tester, keymap, deviceOutput: devices)
      : await pumpRegionKeyboard(
          tester,
          layout: layout ?? _padLayout,
          controls: regions,
          deviceOutput: devices,
          height: height,
        );
  return _Harness(harness, devices);
}

void main() {
  group('region engine lifecycle', () {
    testWidgets('every sensor has an engine on every layer', (tester) async {
      final harness = await _pump(tester);
      final engine = KeyboardRuntime.of(
        harness.controller,
      ).sensorEngines.engineFor(_pad);
      expect(engine, isNotNull);

      harness.controller.switchLayer('plain');
      await tester.pump();
      expect(
        KeyboardRuntime.of(harness.controller).sensorEngines.engineFor(_pad),
        same(engine),
      );

      harness.controller.keymap = _keymap(
        sensor: const JoystickSensor(),
        base: const DirectionBinding.arrows(),
      );
      await tester.pump();
      expect(
        KeyboardRuntime.of(
          harness.controller,
        ).sensorEngines.engineFor(_pad)!.sensor,
        isA<JoystickSensor>(),
      );
      expect(engine!.isDisposed, isTrue);
    });

    testWidgets('engine state survives a surface re-mount', (tester) async {
      final harness = await _pump(
        tester,
        keymap: const KeyboardKeymap(
          name: 'remount',
          defaultLayerName: 'default',
          layouts: {'scrolling': _regionInScrolling, 'pinned': _regionInPinned},
          layers: {
            'default': KeyboardLayer(
              name: 'default',
              layoutId: 'scrolling',
              bindings: {},
              sensorBindings: {_pad: DirectionBinding.arrows()},
            ),
            'moved': KeyboardLayer(
              name: 'moved',
              layoutId: 'pinned',
              bindings: {},
            ),
          },
          sensors: {_pad: JoystickSensor()},
        ),
      );
      final rect = tester.getRect(regionBox(_pad));
      final radius = math.min(rect.width, rect.height) / 2;
      final gesture = await tester.startGesture(rect.center);
      await tester.pump();

      final engine = KeyboardRuntime.of(
        harness.controller,
      ).sensorEngines.engineFor(_pad);
      expect(engine, isNotNull);
      await gesture.moveBy(Offset(radius * 0.5, 0));
      await tester.pump();
      expect(engine!.visuals.vector.dx, greaterThan(0));

      // The region moves from the scrolling body to the pinned rows, so its
      // widget is disposed and a new one is mounted while the finger stays.
      // The layer above keeps what the layer below binds.
      harness.controller.toggleLayer('moved');
      await tester.pumpAndSettle();

      expect(
        KeyboardRuntime.of(harness.controller).sensorEngines.engineFor(_pad),
        same(engine),
      );
      expect(engine.visuals.vector.dx, greaterThan(0));
      await gesture.moveBy(Offset(0, radius * 0.5));
      await tester.pump();
      expect(engine.visuals.vector.dy, greaterThan(0));

      await gesture.up();
      await tester.pumpAndSettle();
    });
  });

  group('per-finger forwarding', () {
    testWidgets('a lift is forwarded while another finger stays down', (
      tester,
    ) async {
      final harness = await _pump(tester);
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
      final engine = KeyboardRuntime.of(
        harness.controller,
      ).sensorEngines.engineFor(_pad)!;
      expect(engine.pointerCount, 2);

      await first.up();
      await tester.pump();
      // The lift is forwarded even though the other finger stays down.
      expect(engine.pointerCount, 1);
      expect(engine.hasContacts, isTrue);

      await second.up();
      await tester.pump();
      expect(engine.isSequenceActive, isFalse);
      // Let the tap's held-release timer (the minimum tap duration) fire,
      // so no timer is pending when the test ends; a plain pump does not
      // advance the fake clock on every Flutter version.
      await tester.pump(const Duration(milliseconds: 20));
    });

    testWidgets('a cancel is forwarded while another finger stays down', (
      tester,
    ) async {
      final harness = await _pump(tester);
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
      final engine = KeyboardRuntime.of(
        harness.controller,
      ).sensorEngines.engineFor(_pad)!;

      await first.cancel();
      await tester.pump();
      // The cancel is forwarded even though the other finger stays down.
      expect(engine.pointerCount, 1);
      expect(engine.hasContacts, isTrue);

      await second.cancel();
      await tester.pump();
      expect(harness.buttons, isEmpty);
    });

    testWidgets('contacts carry pressure, radius and time', (tester) async {
      final harness = await _pump(tester);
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

      final engine = KeyboardRuntime.of(
        harness.controller,
      ).sensorEngines.engineFor(_pad)!;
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
    testWidgets('an unbound sensor falls through to a lower layer', (
      tester,
    ) async {
      final harness = await _pump(tester, keymap: _keymap());
      harness.controller.toggleLayer('overlay');
      await tester.pump();

      await tester.tapAt(regionCenter(tester, _pad));
      await tester.pump();

      expect(harness.buttons, [(button: MouseButton.left, isPressed: true)]);
      await tester.pump(const Duration(milliseconds: 20));
      expect(harness.buttons, [
        (button: MouseButton.left, isPressed: true),
        (button: MouseButton.left, isPressed: false),
      ]);
    });

    testWidgets('an unbound sensor on a momentary layer keeps the '
        'touchpad underneath', (tester) async {
      final harness = await _pump(tester, keymap: _keymap(overlayName: 'fn'));
      const fn = KeyBinding(
        action: KeyboardAction.layerMomentary('fn'),
        label: 'fn',
      );
      KeyboardRuntime.of(harness.controller).pressBinding(fn);
      await tester.pump();

      final gesture = await tester.startGesture(
        regionCenter(tester, _pad),
        pointer: 1,
      );
      await tester.pump(const Duration(milliseconds: 40));
      await gesture.moveBy(const Offset(30, 0));
      await tester.pump();
      expect(harness.motions, hasLength(1));

      KeyboardRuntime.of(harness.controller).releaseBinding(fn);
      await tester.pump();
      expect(
        KeyboardRuntime.of(
          harness.controller,
        ).sensorEngines.engineFor(_pad)!.hasContacts,
        isTrue,
        reason: 'the layer change does not end the touch',
      );

      await gesture.moveBy(const Offset(30, 0));
      await tester.pump();
      expect(harness.motions, hasLength(2));

      await gesture.up();
      await tester.pump();
      expect(
        KeyboardRuntime.of(
          harness.controller,
        ).sensorEngines.engineFor(_pad)!.isSequenceActive,
        isFalse,
      );
    });

    testWidgets('a held touch follows a momentary layer and back', (
      tester,
    ) async {
      final harness = await _pump(
        tester,
        keymap: _keymap(
          overlayName: 'fn',
          overlay: const TouchpadBinding(motion: TouchpadMotion.scroll),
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
      await tester.pump(const Duration(milliseconds: 40));
      await gesture.moveBy(const Offset(30, 0));
      await tester.pump();
      expect(harness.motions, hasLength(1));

      KeyboardRuntime.of(harness.controller).pressBinding(fn);
      await tester.pump();
      await gesture.moveBy(const Offset(0, -30));
      await tester.pump();
      expect(harness.motions, hasLength(1));
      expect(harness.devices.mouseScrolls, isNotEmpty);

      KeyboardRuntime.of(harness.controller).releaseBinding(fn);
      await tester.pump();
      await gesture.moveBy(const Offset(30, 0));
      await tester.pump();
      expect(harness.motions, hasLength(2));
      await gesture.up();
      await tester.pump();
    });

    testWidgets('a held touch ends cleanly when its slot disappears', (
      tester,
    ) async {
      final harness = await _pump(tester);
      final gesture = await tester.startGesture(
        regionCenter(tester, _pad),
        pointer: 1,
      );
      await tester.pump(const Duration(milliseconds: 40));
      await gesture.moveBy(const Offset(30, 0));
      await tester.pump();
      final engine = KeyboardRuntime.of(
        harness.controller,
      ).sensorEngines.engineFor(_pad);

      harness.controller.switchLayer('plain');
      await tester.pumpAndSettle();
      expect(regionBox(_pad), findsNothing);
      expect(
        KeyboardRuntime.of(harness.controller).sensorEngines.engineFor(_pad),
        same(engine),
      );

      await gesture.moveBy(const Offset(30, 0));
      await tester.pump();
      expect(
        harness.motions,
        hasLength(1),
        reason: 'nothing on the new base layer says what the touchpad does',
      );

      await gesture.up();
      await tester.pumpAndSettle();
      expect(engine!.isSequenceActive, isFalse);
    });

    testWidgets('a disabled sensor does nothing on its layer', (tester) async {
      final harness = await _pump(
        tester,
        keymap: _keymap(
          sensor: const JoystickSensor(),
          base: const DirectionBinding.arrows(),
          overlay: const SensorBinding.none(),
        ),
      );
      Future<void> push() async {
        final gesture = await tester.startGesture(regionCenter(tester, _pad));
        await gesture.moveBy(const Offset(100, 0));
        await tester.pump();
        await gesture.up();
        await tester.pump(const Duration(seconds: 1));
      }

      harness.controller.toggleLayer('overlay');
      await tester.pump();
      await push();
      expect(harness.region.keyEvents, isEmpty);
      expect(harness.devices.eventCount, 0);

      harness.controller.toggleLayer('overlay');
      await tester.pump();
      await push();
      expect(harness.region.keyEvents, isNotEmpty);
    });
  });

  testWidgets('no device output after the controller is disposed', (
    tester,
  ) async {
    final harness = await _pump(tester);
    final gesture = await tester.startGesture(
      regionCenter(tester, _pad),
      pointer: 1,
    );
    await tester.pump();
    final mark = harness.devices.eventCount;

    harness.controller.dispose();
    await gesture.moveBy(const Offset(30, 0));
    await gesture.up();
    await tester.pump();

    expect(harness.devices.eventCount, mark);
  });
}
