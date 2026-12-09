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
  final List<KeyboardFeedbackType> types = [];

  @override
  void perform(KeyboardFeedbackType type, {KeyBinding? key}) => types.add(type);
}

class _Harness {
  _Harness(this.region, this.devices, this.deviceEvents) {
    region.controller.addRegionEventListener(events.add);
  }

  final RegionHarness region;
  final EmulatedDevices devices;
  final List<EmulatedDeviceEvent> deviceEvents;
  final List<RegionEvent> events = [];

  LayeredKeyboardController get controller => region.controller;

  double get value => controller.regionValue(_id)!;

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
  KeyboardRegion region, {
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
    regions: {_id: region},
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
    const encoder = RotaryEncoderRegion(
      output: WheelOutput.actions(increase: _up, decrease: _down),
      pressAction: _mute,
    );

    testWidgets('taps an action for every detent', (tester) async {
      final feedback = _RecordingFeedback();
      final harness = await _pump(tester, encoder, feedback: feedback);
      final gesture = await _turn(tester, 50);
      expect(harness.taps, [_up, _up, _up]);
      expect(feedback.types, List.filled(3, KeyboardFeedbackType.wheelDetent));
      expect(
        harness.events,
        List.filled(3, const RegionStepEvent(_id, steps: 1)),
      );
      await _turn(tester, -50, held: gesture, from: 50);
      await _finish(tester, gesture);
      expect(harness.taps.where((action) => action == _down), hasLength(3));
      expect(harness.taps, isNot(contains(_mute)));
    });

    testWidgets('turns on past a full turn', (tester) async {
      final harness = await _pump(tester, encoder);
      await _finish(tester, await _turn(tester, 725));
      expect(harness.taps, hasLength(48));
    });

    testWidgets('scrolls down when turned clockwise', (tester) async {
      final harness = await _pump(
        tester,
        const RotaryEncoderRegion(output: WheelOutput.scroll()),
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
        const RotaryEncoderRegion(
          output: WheelOutput.actions(increase: _up, decrease: _down),
          motion: KnobMotion.drag,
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
        const KnobRegion(output: ValueOutput.axis(AuxiliaryAxis.dial)),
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

    testWidgets('comes back at once after it was pushed past the end', (
      tester,
    ) async {
      final feedback = _RecordingFeedback();
      final harness = await _pump(
        tester,
        const KnobRegion(initialValue: 0.9),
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
        const KnobRegion(
          steps: 10,
          output: ValueOutput.actions(increase: _up, decrease: _down),
        ),
      );
      await _finish(tester, await _turn(tester, 60));
      expect(harness.value, 0.2);
      expect(harness.taps, [_up, _up]);
      expect(harness.events, const [
        RegionValueEvent(_id, value: 0.1, isChanging: true),
        RegionValueEvent(_id, value: 0.2, isChanging: true),
        RegionValueEvent(_id, value: 0.2, isChanging: false),
      ]);
    });

    testWidgets('a touch that changes nothing reports nothing', (tester) async {
      final harness = await _pump(tester, const KnobRegion());
      await tester.tap(regionBox(_id));
      await tester.pumpAndSettle();
      expect(harness.events, isEmpty);
    });

    testWidgets('keeps its value while another layer is shown', (tester) async {
      final harness = await _pump(tester, const KnobRegion());
      await _finish(tester, await _turn(tester, 135));
      harness.controller.toggleLayer('plain');
      await tester.pumpAndSettle();
      expect(harness.controller.regionValue(_id), isNull);
      harness.controller.toggleLayer('plain');
      await tester.pumpAndSettle();
      expect(harness.value, closeTo(0.5, 1e-6));
    });

    testWidgets('the app sets the value without running actions', (
      tester,
    ) async {
      final harness = await _pump(
        tester,
        const KnobRegion(output: ValueOutput.axis(AuxiliaryAxis.slider)),
      );
      harness.controller.setRegionValue(_id, 0.75);
      await tester.pumpAndSettle();
      expect(harness.value, 0.75);
      expect(harness.axis(AuxiliaryAxis.slider), 0.75);
      expect(harness.events, isEmpty);
      harness.controller.setRegionValue(_id, 3);
      expect(harness.value, 1);
      expect(
        () => harness.controller.setRegionValue(_id, double.nan),
        throwsArgumentError,
      );
    });

    testWidgets('a screen reader hears and steps the value', (tester) async {
      final handle = tester.ensureSemantics();
      final harness = await _pump(tester, const KnobRegion(initialValue: 0.5));
      final node = tester.getSemantics(
        find.descendant(of: regionBox(_id), matching: find.byType(Semantics)),
      );
      expect(node.value, '50%');
      _perform(tester, 'Increase');
      await tester.pumpAndSettle();
      expect(harness.value, closeTo(0.6, 1e-9));
      expect(
        harness.events.single,
        isA<RegionValueEvent>().having(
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
        const SliderRegion(
          initialValue: 0.5,
          output: ValueOutput.axis(AuxiliaryAxis.slider),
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
        const SliderRegion(axis: Axis.horizontal, jumpsToTouch: true),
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
        const SliderRegion(steps: 4, jumpsToTouch: true),
      );
      final box = tester.getRect(regionBox(_id));
      await tester.tapAt(box.center + const Offset(0, -12));
      expect(harness.value, 0.5);
      await tester.pumpAndSettle();
    });
  });

  group('validation', () {
    test('rejects options out of range', () {
      for (final region in const <KeyboardRegion>[
        RotaryEncoderRegion(detentsPerTurn: 0),
        KnobRegion(sweepAngle: 400),
        KnobRegion(initialValue: 1.5),
        SliderRegion(originValue: -1),
        SliderRegion(steps: 0),
        SliderRegion(
          output: ValueOutput.actions(increase: _up, decrease: _down),
        ),
      ]) {
        expect(region.validate, throwsArgumentError, reason: '$region');
      }
    });

    test('an output needs its device', () {
      for (final region in const <KeyboardRegion>[
        RotaryEncoderRegion(output: WheelOutput.scroll()),
        KnobRegion(output: ValueOutput.axis(AuxiliaryAxis.dial)),
      ]) {
        final keymap = KeyboardKeymap(
          name: 'regions',
          defaultLayerName: 'default',
          layouts: const {'regions': _layout},
          layers: {
            'default': KeyboardLayer(
              name: 'default',
              layoutId: 'regions',
              bindings: const {},
              regions: {_id: region},
            ),
          },
        );
        expect(
          () => LayeredKeyboardController(keymap: keymap),
          throwsStateError,
        );
      }
    });

    test('regions compare by value', () {
      final steps = int.parse('8');
      expect(KnobRegion(steps: steps), const KnobRegion(steps: 8));
      expect(
        KnobRegion(steps: steps).hashCode,
        const KnobRegion(steps: 8).hashCode,
      );
      expect(SliderRegion(steps: steps), const SliderRegion(steps: 8));
      expect(SliderRegion(steps: steps), isNot(const SliderRegion()));
      expect(
        RotaryEncoderRegion(detentsPerTurn: steps),
        const RotaryEncoderRegion(detentsPerTurn: 8),
      );
    });
  });
}
