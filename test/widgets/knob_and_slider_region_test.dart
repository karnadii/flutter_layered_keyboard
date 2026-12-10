import 'dart:math' as math;

import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';

import '../devices/device_harness.dart';
import 'region_harness.dart';

const _id = 'control';

const _layout = KeyboardLayout(
  'regions',
  RowNode([LayoutChild.flex(RegionSlot(_id), 1)]),
);

const _up = KeyboardAction.key(ConsumerKeys.volumeUp);
const _down = KeyboardAction.key(ConsumerKeys.volumeDown);
const _mute = KeyboardAction.key(ConsumerKeys.mute);

class _RecordingFeedback implements KeyboardFeedback {
  final List<KeyboardFeedbackEvent> events = [];

  List<KeyboardFeedbackType> get types => [for (final e in events) e.type];

  @override
  void perform(KeyboardFeedbackEvent event) => events.add(event);
}

class _Harness {
  _Harness(this.region, this.devices, this.deviceEvents) {
    region.controller.addSensorEventListener(events.add);
  }

  final RegionHarness region;
  final EmulatedDevices devices;
  final List<EmulatedDeviceEvent> deviceEvents;
  final List<SensorEvent> events = [];

  LayeredKeyboardController get controller => region.controller;

  double get value => controller.sensorValue(_id)!;

  /// The presses that reached the emulated keyboard.
  List<KeyboardAction> get taps => [
    for (final event in deviceEvents.whereType<EmulatedKeyEvent>())
      if (event.isPressed) KeyboardAction.key(event.key),
  ];

  double axis(AuxiliaryAxis axis) =>
      devices.gamepad!.state.value.auxiliaryAxes[axis]!;
}

Future<_Harness> _pump(
  WidgetTester tester,
  Control region, {
  KeyboardFeedback feedback = KeyboardFeedback.none,
}) async {
  final devices = EmulatedDevices(
    mouse: const EmulatedMouseConfig(),
    gamepad: const EmulatedGamepadConfig(
      auxiliaryAxes: {
        AuxiliaryAxis.slider: AuxiliaryAxisConfig(isBipolar: false),
        AuxiliaryAxis.dial: AuxiliaryAxisConfig(isBipolar: true),
      },
    ),
  );
  addTearDown(devices.dispose);
  final events = recordEvents(devices);
  final harness = await pumpRegionKeyboard(
    tester,
    layout: _layout,
    controls: {_id: region},
    devices: devices,
    feedback: feedback,
    width: 240,
    height: 240,
  );
  return _Harness(harness, devices, events);
}

/// Turns the knob by [degrees] around its middle and leaves the finger down.
Future<TestGesture> _turn(
  WidgetTester tester,
  double degrees, {
  TestGesture? held,
  double from = 0,
}) async {
  final center = regionCenter(tester, _id);
  Offset at(double angle) =>
      center + Offset.fromDirection(angle * math.pi / 180 - math.pi / 2, 80);
  final gesture = held ?? await tester.startGesture(at(from));
  final steps = (degrees.abs() / 3).ceil();
  for (var step = 1; step <= steps; step++) {
    await gesture.moveTo(at(from + degrees * step / steps));
  }
  // Taps of one move are sent one after the other.
  await tester.pump(const Duration(seconds: 1));
  return gesture;
}

Future<void> _finish(WidgetTester tester, TestGesture gesture) async {
  await gesture.up();
  await tester.pump(const Duration(seconds: 1));
  await tester.pumpAndSettle();
}

void _perform(WidgetTester tester, String label) {
  final node = tester.getSemantics(
    find.descendant(of: regionBox(_id), matching: find.byType(Semantics)),
  );
  final id = node.getSemanticsData().customSemanticsActionIds!.firstWhere(
    (id) => CustomSemanticsAction.getAction(id)?.label == label,
  );
  tester.binding.renderViews.first.owner!.semanticsOwner!.performAction(
    node.id,
    SemanticsAction.customAction,
    id,
  );
}

void main() {
  group('rotary encoder', () {
    const encoder = Control(
      RotaryEncoderSensor(pressKey: pressId),
      StepBinding(increase: _up, decrease: _down),
      _mute,
    );

    testWidgets('taps an action for every detent', (tester) async {
      final feedback = _RecordingFeedback();
      final harness = await _pump(tester, encoder, feedback: feedback);
      final gesture = await _turn(tester, 50);
      expect(harness.taps, [_up, _up, _up]);
      expect(feedback.types, everyElement(KeyboardFeedbackType.detent));
      final detents = feedback.events
          .where((event) => event.type == KeyboardFeedbackType.detent)
          .toList();
      expect(detents.fold<int>(0, (sum, event) => sum + event.count), 3);
      expect(detents.every((event) => event.sensorId == _id), isTrue);
      expect(
        detents.every((event) => event.sensor is RotaryEncoderSensor),
        isTrue,
      );
      expect(
        harness.events,
        List.filled(3, const SensorStepEvent(_id, steps: 1)),
      );
      await _turn(tester, -50, held: gesture, from: 50);
      await _finish(tester, gesture);
      expect(harness.taps.where((action) => action == _down), hasLength(3));
      expect(harness.taps, isNot(contains(_mute)));
    });

    testWidgets('a fast turn fires one detent event with count and sensor', (
      tester,
    ) async {
      final feedback = _RecordingFeedback();
      await _pump(tester, encoder, feedback: feedback);
      final center = regionCenter(tester, _id);
      Offset at(double angle) =>
          center +
          Offset.fromDirection(angle * math.pi / 180 - math.pi / 2, 80);
      final gesture = await tester.startGesture(at(0));
      await tester.pump();
      await gesture.moveTo(at(50));
      await tester.pump();
      final detents = feedback.events
          .where((event) => event.type == KeyboardFeedbackType.detent)
          .toList();
      expect(detents, hasLength(1));
      expect(detents.single.count, 3);
      expect(detents.single.sensorId, _id);
      expect(detents.single.sensor, isA<RotaryEncoderSensor>());
      await _finish(tester, gesture);
    });

    testWidgets('sensor feedback can be turned off in the settings', (
      tester,
    ) async {
      final silent = _RecordingFeedback();
      const off = KeyboardFeedbackSettings(enableSensorFeedback: false);
      await _pump(tester, encoder, feedback: off.toFeedback(haptics: silent));
      await _finish(tester, await _turn(tester, 50));
      expect(silent.events, isEmpty);

      final heard = _RecordingFeedback();
      await _pump(
        tester,
        encoder,
        feedback: const KeyboardFeedbackSettings().toFeedback(haptics: heard),
      );
      await _finish(tester, await _turn(tester, 50));
      expect(
        heard.events.where(
          (event) => event.type == KeyboardFeedbackType.detent,
        ),
        isNotEmpty,
      );
    });

    testWidgets('turns on past a full turn', (tester) async {
      final harness = await _pump(tester, encoder);
      await _finish(tester, await _turn(tester, 725));
      expect(harness.taps, hasLength(48));
    });

    testWidgets('scrolls down when turned clockwise', (tester) async {
      final harness = await _pump(
        tester,
        const Control(RotaryEncoderSensor(), MotionBinding.scroll()),
      );
      await _finish(tester, await _turn(tester, 35));
      final wheels = harness.deviceEvents.whereType<MouseWheelEvent>();
      expect(wheels.map((event) => event.vertical), [-1, -1]);
    });

    testWidgets('a tap presses it', (tester) async {
      final feedback = _RecordingFeedback();
      final harness = await _pump(tester, encoder, feedback: feedback);
      await tester.tap(regionBox(_id));
      await tester.pumpAndSettle();
      expect(harness.taps, [_mute]);
      expect(feedback.types, [KeyboardFeedbackType.press]);
    });

    testWidgets('a cancelled touch does not press it', (tester) async {
      final harness = await _pump(tester, encoder);
      final gesture = await tester.startGesture(regionCenter(tester, _id));
      await gesture.cancel();
      expect(harness.taps, isEmpty);
    });

    testWidgets('drags in a line when asked to', (tester) async {
      final harness = await _pump(
        tester,
        const Control(
          RotaryEncoderSensor(motion: KnobMotion.drag),
          StepBinding(increase: _up, decrease: _down),
        ),
      );
      final gesture = await tester.startGesture(regionCenter(tester, _id));
      await gesture.moveBy(const Offset(0, -25));
      await gesture.moveBy(const Offset(-25, 0));
      await _finish(tester, gesture);
      expect(harness.taps, [_up, _up, _down, _down]);
    });

    testWidgets('a screen reader turns and presses it', (tester) async {
      final handle = tester.ensureSemantics();
      final harness = await _pump(tester, encoder);
      _perform(tester, 'Increase');
      _perform(tester, 'Decrease');
      _perform(tester, _mute.defaultSemanticLabel);
      await tester.pump(const Duration(seconds: 1));
      expect(harness.taps, [_up, _down, _mute]);
      handle.dispose();
    });
  });

  group('knob', () {
    testWidgets('moves its axis over the whole range', (tester) async {
      final harness = await _pump(
        tester,
        const Control(KnobSensor(), MotionBinding.axis(AuxiliaryAxis.dial)),
      );
      var gesture = await _turn(tester, 135);
      expect(harness.value, closeTo(0.5, 1e-6));
      expect(harness.axis(AuxiliaryAxis.dial), closeTo(0, 1e-6));
      await _finish(tester, gesture);
      expect(harness.value, closeTo(0.5, 1e-6));

      gesture = await _turn(tester, 200);
      expect(harness.value, 1);
      expect(harness.axis(AuxiliaryAxis.dial), 1);
      await _finish(tester, gesture);
    });

    testWidgets('a finger that trembles at the end reports it once', (
      tester,
    ) async {
      final feedback = _RecordingFeedback();
      final harness = await _pump(
        tester,
        const Control(KnobSensor(initialValue: 0.9)),
        feedback: feedback,
      );
      final gesture = await _turn(tester, 90);
      for (var i = 0; i < 3; i++) {
        await gesture.moveBy(const Offset(-2, 0));
        await gesture.moveBy(const Offset(2, 0));
        await gesture.moveBy(const Offset(0, -2));
        await gesture.moveBy(const Offset(0, 2));
      }
      expect(harness.value, greaterThan(0.95));
      expect(feedback.types, [KeyboardFeedbackType.limit]);
      await _finish(tester, gesture);
    });

    testWidgets('comes back at once after it was pushed past the end', (
      tester,
    ) async {
      final feedback = _RecordingFeedback();
      final harness = await _pump(
        tester,
        const Control(KnobSensor(initialValue: 0.9)),
        feedback: feedback,
      );
      final gesture = await _turn(tester, 90);
      expect(harness.value, 1);
      expect(feedback.types, [KeyboardFeedbackType.limit]);
      await _turn(tester, -27, held: gesture, from: 90);
      expect(harness.value, closeTo(0.9, 1e-6));
      await _finish(tester, gesture);
    });

    testWidgets('steps run an action each and report the value', (
      tester,
    ) async {
      final harness = await _pump(
        tester,
        const Control(
          KnobSensor(steps: 10),
          StepBinding(increase: _up, decrease: _down),
        ),
      );
      await _finish(tester, await _turn(tester, 60));
      expect(harness.value, 0.2);
      expect(harness.taps, [_up, _up]);
      expect(harness.events, const [
        SensorValueEvent(
          _id,
          value: 0.1,
          isChanging: true,
          layerName: 'default',
        ),
        SensorValueEvent(
          _id,
          value: 0.2,
          isChanging: true,
          layerName: 'default',
        ),
        SensorValueEvent(
          _id,
          value: 0.2,
          isChanging: false,
          layerName: 'default',
        ),
      ]);
    });

    testWidgets('a touch that changes nothing reports nothing', (tester) async {
      final harness = await _pump(tester, const Control(KnobSensor()));
      await tester.tap(regionBox(_id));
      await tester.pumpAndSettle();
      expect(harness.events, isEmpty);
    });

    testWidgets('keeps its value while another layer is shown', (tester) async {
      final harness = await _pump(tester, const Control(KnobSensor()));
      await _finish(tester, await _turn(tester, 135));
      harness.controller.toggleLayer('plain');
      await tester.pumpAndSettle();
      expect(regionBox(_id), findsNothing);
      expect(harness.value, closeTo(0.5, 1e-6));
      harness.controller.toggleLayer('plain');
      await tester.pumpAndSettle();
      expect(harness.value, closeTo(0.5, 1e-6));
    });

    testWidgets('the app sets the value without running actions', (
      tester,
    ) async {
      final harness = await _pump(
        tester,
        const Control(KnobSensor(), MotionBinding.axis(AuxiliaryAxis.slider)),
      );
      harness.controller.setSensorValue(_id, 0.75);
      await tester.pumpAndSettle();
      expect(harness.value, 0.75);
      expect(harness.axis(AuxiliaryAxis.slider), 0.75);
      expect(harness.events, isEmpty);
      harness.controller.setSensorValue(_id, 3);
      expect(harness.value, 1);
      expect(
        () => harness.controller.setSensorValue(_id, double.nan),
        throwsArgumentError,
      );
    });

    testWidgets('a screen reader hears and steps the value', (tester) async {
      final handle = tester.ensureSemantics();
      final harness = await _pump(
        tester,
        const Control(KnobSensor(initialValue: 0.5)),
      );
      final node = tester.getSemantics(
        find.descendant(of: regionBox(_id), matching: find.byType(Semantics)),
      );
      expect(node.value, '50%');
      _perform(tester, 'Increase');
      await tester.pumpAndSettle();
      expect(harness.value, closeTo(0.6, 1e-9));
      expect(
        harness.events.single,
        isA<SensorValueEvent>().having(
          (event) => event.isChanging,
          'isChanging',
          isFalse,
        ),
      );
      handle.dispose();
    });
  });

  group('slider', () {
    testWidgets('moves with the finger and does not jump to it', (
      tester,
    ) async {
      final harness = await _pump(
        tester,
        const Control(
          SliderSensor(initialValue: 0.5),
          MotionBinding.axis(AuxiliaryAxis.slider),
        ),
      );
      final box = tester.getRect(regionBox(_id));
      final gesture = await tester.startGesture(
        box.topCenter + const Offset(0, 60),
      );
      await tester.pump();
      expect(harness.value, 0.5);
      await gesture.moveBy(const Offset(0, -30));
      expect(harness.value, inExclusiveRange(0.6, 0.8));
      expect(harness.axis(AuxiliaryAxis.slider), harness.value);
      await gesture.moveBy(const Offset(0, 400));
      expect(harness.value, 0);
      await _finish(tester, gesture);
    });

    testWidgets('jumps to the finger when asked to', (tester) async {
      final harness = await _pump(
        tester,
        const Control(SliderSensor(axis: Axis.horizontal, jumpsToTouch: true)),
      );
      final box = tester.getRect(regionBox(_id));
      await tester.tapAt(box.center);
      expect(harness.value, closeTo(0.5, 0.01));
      await tester.tapAt(box.centerRight - const Offset(2, 0));
      expect(harness.value, 1);
      await tester.pumpAndSettle();
    });

    testWidgets('snaps to its steps', (tester) async {
      final harness = await _pump(
        tester,
        const Control(SliderSensor(steps: 4, jumpsToTouch: true)),
      );
      final box = tester.getRect(regionBox(_id));
      await tester.tapAt(box.center + const Offset(0, -12));
      expect(harness.value, 0.5);
      await tester.pumpAndSettle();
    });
  });

  group('validation', () {
    test('rejects options out of range', () {
      for (final sensor in const <KeyboardSensor>[
        RotaryEncoderSensor(detentsPerTurn: 0),
        KnobSensor(sweepAngle: 400),
        KnobSensor(initialValue: 1.5),
        SliderSensor(originValue: -1),
        SliderSensor(steps: 0),
      ]) {
        expect(sensor.validate, throwsArgumentError, reason: '$sensor');
      }
    });

    test('a step binding needs a slider with steps', () {
      KeyboardKeymap keymap(SliderSensor sensor) => layeredSensorKeymap(
        _layout,
        {_id: sensor},
        [
          sensorLayer('default', const {
            _id: StepBinding(increase: _up, decrease: _down),
          }),
        ],
      );
      expect(keymap(const SliderSensor()).validate, throwsArgumentError);
      expect(keymap(const SliderSensor(steps: 4)).validate, returnsNormally);
    });

    test('an output needs its device', () {
      for (final region in const <Control>[
        Control(RotaryEncoderSensor(), MotionBinding.scroll()),
        Control(KnobSensor(), MotionBinding.axis(AuxiliaryAxis.dial)),
      ]) {
        final keymap = layeredSensorKeymap(
          _layout,
          {_id: region.sensor},
          [
            sensorLayer('default', {_id: region.binding!}),
          ],
        );
        expect(
          () => LayeredKeyboardController(keymap: keymap),
          throwsStateError,
        );
      }
    });

    test('sensors compare by value', () {
      final steps = int.parse('8');
      expect(KnobSensor(steps: steps), const KnobSensor(steps: 8));
      expect(
        KnobSensor(steps: steps).hashCode,
        const KnobSensor(steps: 8).hashCode,
      );
      expect(SliderSensor(steps: steps), const SliderSensor(steps: 8));
      expect(SliderSensor(steps: steps), isNot(const SliderSensor()));
      expect(
        RotaryEncoderSensor(detentsPerTurn: steps),
        const RotaryEncoderSensor(detentsPerTurn: 8),
      );
    });
  });
}
