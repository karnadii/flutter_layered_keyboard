import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';

import '../devices/device_harness.dart';
import 'region_harness.dart';

const _id = 'control';

const _layout = KeyboardLayout(
  'regions',
  RowNode([LayoutChild.flex(RegionSlot(_id), 1)]),
);

const _volumeUp = KeyboardAction.key(ConsumerKeys.volumeUp);
const _volumeDown = KeyboardAction.key(ConsumerKeys.volumeDown);
const _next = KeyboardAction.key(ConsumerKeys.scanNext);
const _previous = KeyboardAction.key(ConsumerKeys.scanPrevious);

const _volume = StepBinding(increase: _volumeUp, decrease: _volumeDown);
const _tracks = StepBinding(increase: _next, decrease: _previous);

KeyboardAction _act(String name) => KeyboardAction.character(name);

class _Harness {
  _Harness(this.region, this.devices, this.scheduler, this.events);

  final RegionHarness region;
  final EmulatedDevices devices;
  final FakeEmulationScheduler scheduler;
  final List<EmulatedDeviceEvent> events;

  LayeredKeyboardController get controller => region.controller;

  /// The keys that went down on the emulated keyboard.
  List<KeyboardAction> get pressed => [
    for (final event in events.whereType<EmulatedKeyEvent>())
      if (event.isPressed) KeyboardAction.key(event.key),
  ];

  List<KeyboardAction> get typed => region.tappedActionsAfter(0);

  Iterable<MouseMotionEvent> get motions => events.whereType();

  Iterable<MouseWheelEvent> get wheels => events.whereType();

  double axis(AuxiliaryAxis axis) =>
      devices.gamepad!.state.value.auxiliaryAxes[axis]!;

  /// Passes [milliseconds] in small steps on the devices and the test clock.
  Future<void> advance(WidgetTester tester, int milliseconds) async {
    for (var i = 0; i < milliseconds; i += 10) {
      scheduler.advance(const Duration(milliseconds: 10));
      await tester.pump(const Duration(milliseconds: 10));
    }
  }
}

/// Pumps [sensor] with what it does on the layer `base` and on each of
/// [upper].
Future<_Harness> _pump(
  WidgetTester tester,
  KeyboardSensor sensor,
  SensorBinding base,
  Map<String, SensorBinding?> upper, {
  Map<KeyId, KeyBinding> keys = const {},
}) async {
  final scheduler = FakeEmulationScheduler();
  final devices = EmulatedDevices(
    mouse: const EmulatedMouseConfig(hasHorizontalWheel: true),
    gamepad: const EmulatedGamepadConfig(
      auxiliaryAxes: {
        AuxiliaryAxis.slider: AuxiliaryAxisConfig(isBipolar: false),
        AuxiliaryAxis.dial: AuxiliaryAxisConfig(isBipolar: false),
      },
    ),
    clock: scheduler,
    scheduler: scheduler,
  );
  addTearDown(devices.dispose);
  final events = recordEvents(devices);
  final region = await pumpRegionKeymap(
    tester,
    layeredSensorKeymap(
      _layout,
      {_id: sensor},
      [
        sensorLayer('base', {_id: base}, keys),
        for (final MapEntry(:key, :value) in upper.entries)
          sensorLayer(key, {_id: ?value}),
      ],
    ),
    devices: devices,
    width: 240,
    height: 240,
  );
  return _Harness(region, devices, scheduler, events);
}

/// Moves [gesture] along the rim of a knob by [degrees] from [from].
Future<void> _turn(
  WidgetTester tester,
  TestGesture gesture,
  double from,
  double degrees,
) async {
  final steps = (degrees.abs() / 3).ceil();
  for (var step = 1; step <= steps; step++) {
    await gesture.moveTo(_rim(tester, from + degrees * step / steps));
  }
  await tester.pump();
}

Offset _rim(WidgetTester tester, double degrees) =>
    regionCenter(tester, _id) +
    Offset.fromDirection(degrees * math.pi / 180 - math.pi / 2, 80);

/// Pushes the region's middle by [offset] and leaves the finger down.
Future<TestGesture> _push(WidgetTester tester, Offset offset) async {
  final gesture = await tester.startGesture(regionCenter(tester, _id));
  await gesture.moveBy(offset);
  await tester.pump();
  return gesture;
}

/// Swipes three fingers by [offset].
Future<void> _swipe(WidgetTester tester, Offset offset) async {
  final center = regionCenter(tester, _id);
  final fingers = [
    for (var i = 0; i < 3; i++)
      await tester.startGesture(
        center + Offset((i - 1) * 40, 0),
        pointer: i + 1,
      ),
  ];
  for (var step = 0; step < 10; step++) {
    for (final finger in fingers) {
      await finger.moveBy(offset / 10);
    }
  }
  for (final finger in fingers) {
    await finger.up();
  }
  await tester.pump();
}

void main() {
  group('a rotary encoder', () {
    const encoder = RotaryEncoderSensor(detentsPerTurn: 12, pressKey: pressId);

    testWidgets('steps what the layer binds, also within one turn', (
      tester,
    ) async {
      final harness = await _pump(tester, encoder, _volume, {'fn': _tracks});
      final gesture = await tester.startGesture(_rim(tester, 0));
      await _turn(tester, gesture, 0, 35);
      await harness.advance(tester, 100);
      expect(harness.pressed, [_volumeUp]);

      harness.controller.toggleLayer('fn');
      await tester.pump();
      await _turn(tester, gesture, 35, 30);
      await harness.advance(tester, 100);
      expect(harness.pressed, [_volumeUp, _next]);

      harness.controller.toggleLayer('fn');
      await tester.pump();
      await _turn(tester, gesture, 65, -20);
      await harness.advance(tester, 100);
      expect(harness.pressed, [_volumeUp, _next, _volumeDown]);
      await gesture.up();
      await tester.pump();
    });

    testWidgets('turns on another layer while its own key is held', (
      tester,
    ) async {
      final harness = await _pump(
        tester,
        encoder,
        _volume,
        {'fn': _tracks},
        keys: const {
          pressId: KeyBinding(
            action: KeyboardAction.holdTap(
              tap: KeyboardAction.key(ConsumerKeys.mute),
              hold: KeyboardAction.layerMomentary('fn'),
            ),
          ),
        },
      );
      final gesture = await tester.startGesture(_rim(tester, 0));
      await harness.advance(tester, 400);
      expect(harness.controller.isLayerActive('fn'), isTrue);

      await _turn(tester, gesture, 0, 35);
      await harness.advance(tester, 100);
      expect(harness.pressed, [_next]);

      await gesture.up();
      await harness.advance(tester, 100);
      expect(harness.controller.isLayerActive('fn'), isFalse);
      expect(harness.pressed, [_next], reason: 'the held key does not tap');

      await tester.tapAt(_rim(tester, 0));
      await harness.advance(tester, 100);
      expect(harness.pressed, [
        _next,
        const KeyboardAction.key(ConsumerKeys.mute),
      ]);
    });

    testWidgets('keeps the step of the layer below one that says nothing', (
      tester,
    ) async {
      final harness = await _pump(tester, encoder, _volume, {'fn': null});
      harness.controller.toggleLayer('fn');
      await tester.pump();
      final gesture = await tester.startGesture(_rim(tester, 0));
      await _turn(tester, gesture, 0, 35);
      await gesture.up();
      await harness.advance(tester, 100);
      expect(harness.pressed, [_volumeUp]);
    });

    testWidgets('does nothing on a layer that switches it off', (tester) async {
      final harness = await _pump(tester, encoder, _volume, {
        'fn': const SensorBinding.none(),
      });
      harness.controller.toggleLayer('fn');
      await tester.pump();
      final gesture = await tester.startGesture(_rim(tester, 0));
      await _turn(tester, gesture, 0, 90);
      await gesture.up();
      await harness.advance(tester, 100);
      expect(harness.pressed, isEmpty);
    });
  });

  group('a touchpad', () {
    testWidgets('changes one gesture on a layer and keeps the others', (
      tester,
    ) async {
      final harness = await _pump(
        tester,
        const TouchpadSensor(),
        TouchpadBinding(
          threeFingerLeft: _act('back'),
          threeFingerUp: _act('overview'),
        ),
        {'fn': const TouchpadBinding(threeFingerLeft: _previous)},
      );
      await _swipe(tester, const Offset(-70, 0));
      await harness.advance(tester, 100);
      expect(harness.typed, [_act('back')]);

      harness.controller.toggleLayer('fn');
      await tester.pump();
      await _swipe(tester, const Offset(-70, 0));
      await _swipe(tester, const Offset(0, -70));
      await harness.advance(tester, 100);
      expect(harness.pressed, [_previous]);
      expect(harness.typed, [_act('back'), _act('overview')]);

      final gesture = await tester.startGesture(regionCenter(tester, _id));
      await harness.advance(tester, 50);
      await gesture.moveBy(const Offset(40, 0));
      await tester.pump();
      expect(harness.motions, isNotEmpty);
      await gesture.up();
    });

    testWidgets('a no-op hides the gesture of the layer below', (tester) async {
      final harness = await _pump(
        tester,
        const TouchpadSensor(),
        TouchpadBinding(threeFingerLeft: _act('back')),
        {'fn': const TouchpadBinding(threeFingerLeft: KeyboardAction.noop())},
      );
      harness.controller.toggleLayer('fn');
      await tester.pump();
      await _swipe(tester, const Offset(-70, 0));
      await harness.advance(tester, 100);
      expect(harness.typed, isEmpty);
    });
  });

  group('a pointing stick', () {
    testWidgets('moves the pointer or types arrows as the layer says', (
      tester,
    ) async {
      final harness = await _pump(
        tester,
        const PointingStickSensor(),
        const MotionBinding.mouse(),
        {
          'fn': const DirectionBinding.arrows(repeat: DirectionRepeat.hold),
          'scroll': const MotionBinding.scroll(),
        },
      );
      var gesture = await _push(tester, const Offset(0, 30));
      await harness.advance(tester, 100);
      expect(harness.motions, isNotEmpty);
      expect(harness.wheels, isEmpty);

      harness.controller.toggleLayer('scroll');
      await tester.pump();
      final moves = harness.motions.length;
      await harness.advance(tester, 500);
      expect(harness.motions, hasLength(moves));
      expect(harness.wheels, isNotEmpty);
      await gesture.up();
      harness.controller
        ..toggleLayer('scroll')
        ..toggleLayer('fn');
      await tester.pump();

      gesture = await _push(tester, const Offset(0, 30));
      expect(harness.devices.keyboard.state.value.heldKeys, [
        PhysicalKeyboardKey.arrowDown,
      ]);
      await gesture.up();
      await harness.advance(tester, 50);
      expect(harness.devices.keyboard.state.value.heldKeys, isEmpty);
      expect(harness.motions, hasLength(moves));
    });
  });

  group('a joystick', () {
    testWidgets('moves the pointer while it leans', (tester) async {
      final harness = await _pump(
        tester,
        const JoystickSensor(),
        const MotionBinding.mouse(),
        {'fn': const MotionBinding.scroll()},
      );
      var gesture = await _push(tester, const Offset(60, 0));
      await harness.advance(tester, 200);
      final moved = harness.motions.fold(0.0, (sum, event) => sum + event.dx);
      expect(moved, greaterThan(50));
      await gesture.up();
      await tester.pump();
      final count = harness.motions.length;
      await harness.advance(tester, 200);
      expect(harness.motions, hasLength(count));

      harness.controller.toggleLayer('fn');
      await tester.pump();
      gesture = await _push(tester, const Offset(0, -60));
      await harness.advance(tester, 500);
      expect(harness.wheels, isNotEmpty);
      expect(harness.wheels.every((event) => event.vertical > 0), isTrue);
      expect(harness.motions, hasLength(count));
      await gesture.up();
      await tester.pump();
    });

    testWidgets('leaves an axis without a spring alone on another layer', (
      tester,
    ) async {
      final harness = await _pump(
        tester,
        const JoystickSensor(isSelfCentering: false),
        const MotionBinding.leftStick(),
        {'fn': const DirectionBinding.arrows()},
      );
      await (await _push(tester, const Offset(60, 0))).up();
      await tester.pump();
      double stick() => harness.devices.gamepad!.state.value.leftStick.x;
      final left = stick();
      expect(left, greaterThan(0.3));

      harness.controller.toggleLayer('fn');
      await tester.pump();
      final gesture = await _push(tester, const Offset(-90, 0));
      expect(harness.devices.keyboard.state.value.heldKeys, [
        PhysicalKeyboardKey.arrowLeft,
      ]);
      expect(stick(), left);
      await gesture.up();
      await tester.pump();
      expect(stick(), left);
    });
  });

  group('a D-pad', () {
    testWidgets('holds both neighbours or the action of the diagonal', (
      tester,
    ) async {
      final harness = await _pump(
        tester,
        const DPadSensor(directions: 8),
        DirectionBinding(
          up: _act('u'),
          right: _act('r'),
          down: _act('d'),
          left: _act('l'),
        ),
        {'fn': DirectionBinding(upRight: _act('ne'))},
      );
      await (await _push(tester, const Offset(60, -60))).up();
      await harness.advance(tester, 50);
      expect(harness.typed.toSet(), {_act('u'), _act('r')});

      harness.controller.toggleLayer('fn');
      await tester.pump();
      final before = harness.typed.length;
      await (await _push(tester, const Offset(60, -60))).up();
      await (await _push(tester, const Offset(-60, 0))).up();
      await harness.advance(tester, 50);
      expect(harness.typed.skip(before), contains(_act('ne')));
      expect(
        harness.typed.last,
        _act('l'),
        reason: 'the layer keeps the directions below it',
      );
    });
  });

  group('a slider', () {
    const slider = SliderSensor(jumpsToTouch: true);

    testWidgets('remembers a value for everything it drives', (tester) async {
      final harness = await _pump(
        tester,
        slider,
        const MotionBinding.axis(AuxiliaryAxis.slider),
        {'fn': const MotionBinding.axis(AuxiliaryAxis.dial)},
      );
      final controller = harness.controller;
      final events = <SensorValueEvent>[];
      controller.addSensorEventListener(
        (event) => events.add(event as SensorValueEvent),
      );
      await tester.tapAt(regionCenter(tester, _id));
      await tester.pumpAndSettle();
      final volume = controller.sensorValue(_id)!;
      expect(volume, closeTo(0.5, 0.01));
      expect(events.last.layerName, 'base');

      controller.toggleLayer('fn');
      await tester.pumpAndSettle();
      expect(controller.sensorValue(_id), 0);
      expect(controller.sensorValue(_id, layerName: 'base'), volume);
      expect(harness.axis(AuxiliaryAxis.slider), volume);

      await tester.tapAt(
        tester.getRect(regionBox(_id)).topCenter + const Offset(0, 1),
      );
      await tester.pumpAndSettle();
      expect(events.last.layerName, 'fn');
      expect(controller.sensorValue(_id), 1);
      expect(harness.axis(AuxiliaryAxis.dial), 1);

      controller.setSensorValue(_id, 0.25, layerName: 'base');
      expect(controller.sensorValue(_id), 1);
      expect(harness.axis(AuxiliaryAxis.slider), 0.25);

      controller.toggleLayer('fn');
      await tester.pumpAndSettle();
      expect(controller.sensorValue(_id), 0.25);
      expect(harness.axis(AuxiliaryAxis.slider), 0.25);
      expect(controller.sensorValue(_id, layerName: 'fn'), 1);
    });

    testWidgets('shares the value with a layer that says nothing', (
      tester,
    ) async {
      final harness = await _pump(
        tester,
        slider,
        const MotionBinding.axis(AuxiliaryAxis.slider),
        {'fn': null},
      );
      harness.controller.setSensorValue(_id, 0.75);
      harness.controller.toggleLayer('fn');
      await tester.pumpAndSettle();
      expect(harness.controller.sensorValue(_id), 0.75);
    });
  });

  group('a radial menu', () {
    RadialMenuBinding menu(String name) => RadialMenuBinding([
      for (var i = 0; i < 3; i++)
        RadialMenuItem(action: _act('$name$i'), label: '$name$i'),
    ]);

    testWidgets('shows the items of the layer and keeps them while open', (
      tester,
    ) async {
      final harness = await _pump(tester, const RadialMenuSensor(), menu('a'), {
        'fn': menu('b'),
      });
      var gesture = await _push(tester, const Offset(0, -60));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('a1'), findsOneWidget);

      harness.controller.toggleLayer('fn');
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('a1'), findsOneWidget);
      await gesture.up();
      await tester.pumpAndSettle();
      expect(harness.typed, [_act('a1')]);

      gesture = await _push(tester, const Offset(0, -60));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('b1'), findsOneWidget);
      await gesture.up();
      await tester.pumpAndSettle();
      expect(harness.typed, [_act('a1'), _act('b1')]);
    });
  });

  testWidgets('a press key can be another key on each layer', (tester) async {
    final harness = await pumpRegionKeymap(
      tester,
      layeredSensorKeymap(
        _layout,
        const {_id: PointingStickSensor(pressKey: pressId)},
        [
          sensorLayer(
            'base',
            const {_id: DirectionBinding.arrows()},
            {pressId: KeyBinding(action: _act('a'))},
          ),
          sensorLayer('fn', const {}, {pressId: KeyBinding(action: _act('b'))}),
        ],
      ),
    );
    await tester.tap(regionBox(_id));
    harness.controller.toggleLayer('fn');
    await tester.pump();
    await tester.tap(regionBox(_id));
    await tester.pump();
    expect(harness.tappedActionsAfter(0), [_act('a'), _act('b')]);
  });

  testWidgets('the label on a sensor is the one of its layer', (tester) async {
    final harness = await _pump(
      tester,
      const RotaryEncoderSensor(label: 'DIAL'),
      const StepBinding(
        increase: _volumeUp,
        decrease: _volumeDown,
        label: 'VOL',
      ),
      {'fn': const SensorBinding.none()},
    );
    String? label() => harness.controller.sensorEngines.engineFor(_id)!.label;
    expect(label(), 'VOL');
    harness.controller.toggleLayer('fn');
    await tester.pumpAndSettle();
    expect(label(), 'DIAL');
  });
}
