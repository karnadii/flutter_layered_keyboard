import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';

import '../devices/fake_device_output.dart';
import 'sensor_harness.dart';

const _pad = 'pad';

const _layout = KeyboardLayout(
  'sensors',
  RowNode([LayoutChild.flex(SensorSlot(_pad), 1)]),
);

class _RecordingFeedback implements KeyboardFeedback {
  final List<KeyboardFeedbackEvent> events = [];

  List<KeyboardFeedbackType> get types => [for (final e in events) e.type];

  @override
  void perform(KeyboardFeedbackEvent event) => events.add(event);
}

class _Harness {
  _Harness(this.sensor, this.devices);

  final SensorHarness sensor;
  final FakeDeviceOutput devices;

  List<({double vertical, double horizontal})> get wheels =>
      devices.mouseScrolls;
}

Future<_Harness> _pump(
  WidgetTester tester, {
  Control sensor = const Control(WheelSensor(), MotionBinding.scroll()),
  KeyboardFeedback feedback = KeyboardFeedback.none,
  double width = 400,
}) async {
  final devices = FakeDeviceOutput(mouseButtons: 3, hasHorizontalWheel: true);
  addTearDown(devices.dispose);
  final harness = await pumpSensorKeyboard(
    tester,
    layout: _layout,
    controls: {_pad: sensor},
    deviceOutput: devices,
    feedback: feedback,
    width: width,
  );
  return _Harness(harness, devices);
}

SemanticsNode _semantics(WidgetTester tester) => tester.getSemantics(
  find.descendant(of: sensorBox(_pad), matching: find.byType(Semantics)),
);

void _perform(WidgetTester tester, SemanticsNode node, String label) {
  final ids = node.getSemanticsData().customSemanticsActionIds ?? const <int>[];
  final id = ids.firstWhere(
    (id) => CustomSemanticsAction.getAction(id)?.label == label,
  );
  tester.binding.renderViews.first.owner!.semanticsOwner!.performAction(
    node.id,
    SemanticsAction.customAction,
    id,
  );
}

void main() {
  group('wheel sensor', () {
    testWidgets('sends fractional detents by default', (tester) async {
      final harness = await _pump(tester);
      final rect = tester.getRect(sensorBox(_pad));
      final gesture = await tester.startGesture(rect.center);
      await tester.pump();

      // Up is positive, as in HID, and the travel is in logical pixels.
      await gesture.moveBy(const Offset(0, -6));
      await tester.pump();
      expect(harness.wheels.map((event) => event.vertical), [
        closeTo(0.5, 1e-9),
      ]);
      await gesture.moveBy(const Offset(0, -6));
      await tester.pump();
      expect(harness.wheels.map((event) => event.vertical), [
        closeTo(0.5, 1e-9),
        closeTo(0.5, 1e-9),
      ]);

      await gesture.up();
      await tester.pump();
    });

    testWidgets('notched sends whole detents only', (tester) async {
      final harness = await _pump(
        tester,
        sensor: const Control(
          WheelSensor(isNotched: true),
          MotionBinding.scroll(),
        ),
      );
      final rect = tester.getRect(sensorBox(_pad));
      final gesture = await tester.startGesture(rect.center);
      await tester.pump();

      await gesture.moveBy(const Offset(0, -6));
      await tester.pump();
      expect(harness.wheels, isEmpty);

      await gesture.moveBy(const Offset(0, -6));
      await tester.pump();
      expect(harness.wheels.map((event) => event.vertical), [1.0]);

      await gesture.moveBy(const Offset(0, -24));
      await tester.pump();
      expect(harness.wheels.map((event) => event.vertical), [1.0, 2.0]);

      await gesture.up();
      await tester.pump();
    });

    testWidgets('actions tap once per whole detent', (tester) async {
      final harness = await _pump(
        tester,
        sensor: const Control(
          WheelSensor(),
          StepBinding(
            increase: KeyboardAction.character('+'),
            decrease: KeyboardAction.character('-'),
          ),
        ),
      );
      final rect = tester.getRect(sensorBox(_pad));
      final gesture = await tester.startGesture(rect.center);
      await tester.pump();

      await gesture.moveBy(const Offset(0, -24));
      await tester.pump();
      expect(harness.sensor.tappedActionsAfter(0), [
        const KeyboardAction.character('+'),
        const KeyboardAction.character('+'),
      ]);

      final mark = harness.sensor.keyEvents.length;
      await gesture.moveBy(const Offset(0, 12));
      await tester.pump();
      expect(harness.sensor.tappedActionsAfter(mark), [
        const KeyboardAction.character('-'),
      ]);

      await gesture.up();
      await tester.pump();
    });

    testWidgets('device actions reach the emulated keyboard', (tester) async {
      final harness = await _pump(
        tester,
        sensor: const Control(
          WheelSensor(),
          StepBinding(
            increase: KeyboardAction.arrowUp(),
            decrease: KeyboardAction.arrowDown(),
          ),
        ),
      );
      final rect = tester.getRect(sensorBox(_pad));
      final gesture = await tester.startGesture(rect.center);
      await tester.pump();

      await gesture.moveBy(const Offset(0, -12));
      await tester.pump(const Duration(milliseconds: 100));
      expect(harness.devices.keyEvents, [
        (key: PhysicalKeyboardKey.arrowUp, isPressed: true),
        (key: PhysicalKeyboardKey.arrowUp, isPressed: false),
      ]);

      await gesture.up();
      await tester.pump();
    });

    testWidgets('a fast turn fires one detent event with the count', (
      tester,
    ) async {
      final feedback = _RecordingFeedback();
      await _pump(tester, feedback: feedback);
      final rect = tester.getRect(sensorBox(_pad));
      final gesture = await tester.startGesture(rect.center);
      await tester.pump();

      await gesture.moveBy(const Offset(0, -30));
      await tester.pump();
      final detents = feedback.events
          .where((event) => event.type == KeyboardFeedbackType.detent)
          .toList();
      expect(detents, hasLength(1));
      expect(detents.single.count, 2);
      expect(detents.single.sensorId, _pad);
      expect(detents.single.sensor, isA<WheelSensor>());

      await gesture.up();
      await tester.pump();
    });

    testWidgets('the horizontal axis pans right for rightward travel', (
      tester,
    ) async {
      final harness = await _pump(
        tester,
        sensor: const Control(
          WheelSensor(axis: Axis.horizontal),
          MotionBinding.scroll(),
        ),
      );
      final rect = tester.getRect(sensorBox(_pad));
      final gesture = await tester.startGesture(rect.center);
      await tester.pump();
      await gesture.moveBy(const Offset(12, 0));
      await tester.pump();
      expect(harness.wheels.single.horizontal, 1.0);
      expect(harness.wheels.single.vertical, 0);

      await gesture.up();
      await tester.pump();
    });

    testWidgets('a detent is the same travel at any keyboard width', (
      tester,
    ) async {
      final narrow = await _pump(tester, width: 400);
      var rect = tester.getRect(sensorBox(_pad));
      var gesture = await tester.startGesture(rect.center);
      await tester.pump();
      await gesture.moveBy(const Offset(0, -12));
      await tester.pump();
      expect(narrow.wheels.single.vertical, 1.0);
      await gesture.up();
      await tester.pump();

      final wide = await _pump(tester, width: 800);
      rect = tester.getRect(sensorBox(_pad));
      gesture = await tester.startGesture(rect.center);
      await tester.pump();
      await gesture.moveBy(const Offset(0, -12));
      await tester.pump();
      expect(wide.wheels.single.vertical, 1.0);
      await gesture.up();
      await tester.pump();
    });

    testWidgets('a screen reader can emit one detent each way', (tester) async {
      final harness = await _pump(
        tester,
        sensor: const Control(
          WheelSensor(),
          StepBinding(
            increase: KeyboardAction.character('+'),
            decrease: KeyboardAction.character('-'),
          ),
        ),
      );
      final handle = tester.ensureSemantics();
      final node = _semantics(tester);
      expect(node.getSemanticsData().label, 'Wheel');

      _perform(tester, node, 'Increase');
      await tester.pump();
      expect(harness.sensor.tappedActionsAfter(0), [
        const KeyboardAction.character('+'),
      ]);
      _perform(tester, node, 'Decrease');
      await tester.pump();
      expect(harness.sensor.tappedActionsAfter(0), [
        const KeyboardAction.character('+'),
        const KeyboardAction.character('-'),
      ]);
      handle.dispose();
    });
  });
}
