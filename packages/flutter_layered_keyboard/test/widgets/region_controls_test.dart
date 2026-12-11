import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/src/widgets/region_painters.dart';
import 'package:flutter_test/flutter_test.dart';

import 'region_harness.dart';

const _id = 'control';

const _layout = KeyboardLayout(
  'regions',
  RowNode([LayoutChild.flex(RegionSlot(_id), 1)]),
);

class _RecordingFeedback implements KeyboardFeedback {
  final List<KeyboardFeedbackEvent> events = [];

  List<KeyboardFeedbackType> get types => [for (final e in events) e.type];

  @override
  void perform(KeyboardFeedbackEvent event) => events.add(event);
}

void main() {
  late _RecordingFeedback feedback;

  setUp(() => feedback = _RecordingFeedback());

  Future<RegionHarness> pump(
    WidgetTester tester,
    Control region, {
    bool disableAnimations = false,
  }) {
    final scheduler = FakeEmulationScheduler();
    final devices = EmulatedDevices(
      mouse: const EmulatedMouseConfig(),
      gamepad: const EmulatedGamepadConfig(),
      clock: scheduler,
      scheduler: scheduler,
    );
    addTearDown(devices.dispose);
    return pumpRegionKeyboard(
      tester,
      layout: _layout,
      controls: {_id: region},
      feedback: feedback,
      devices: devices,
      width: 200,
      height: 200,
      disableAnimations: disableAnimations,
    );
  }

  /// The painter of type [T] in the region.
  T painterOf<T extends CustomPainter>(WidgetTester tester) => tester
      .widgetList<CustomPaint>(
        find.descendant(of: regionBox(_id), matching: find.byType(CustomPaint)),
      )
      .map((paint) => paint.painter)
      .whereType<T>()
      .single;

  group('Joystick', () {
    testWidgets('the rim answers once per push', (tester) async {
      await pump(
        tester,
        const Control(JoystickSensor(), MotionBinding.leftStick()),
      );
      final centre = regionCenter(tester, _id);
      final gesture = await tester.startGesture(centre);
      await gesture.moveTo(centre + const Offset(130, 0));
      await gesture.moveTo(centre + const Offset(0, 130));
      expect(feedback.types, [KeyboardFeedbackType.limit]);

      await gesture.moveTo(centre);
      await gesture.moveTo(centre + const Offset(130, 0));
      expect(feedback.types, hasLength(2));
      await gesture.up();
      await tester.pumpAndSettle();
    });

    testWidgets('the cap springs back after the lift', (tester) async {
      await pump(
        tester,
        const Control(JoystickSensor(), MotionBinding.leftStick()),
      );
      final centre = regionCenter(tester, _id);
      final gesture = await tester.startGesture(centre);
      await gesture.moveTo(centre + const Offset(130, 0));
      await tester.pump();
      expect(painterOf<JoystickPainter>(tester).vector.dx, closeTo(1, 1e-6));

      await gesture.up();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 40));
      final moving = painterOf<JoystickPainter>(tester).vector.dx;
      expect(moving, inExclusiveRange(0, 1));
      await tester.pumpAndSettle();
      expect(painterOf<JoystickPainter>(tester).vector, Offset.zero);
    });

    testWidgets('reduced motion returns the cap at once', (tester) async {
      await pump(
        tester,
        const Control(JoystickSensor(), MotionBinding.leftStick()),
        disableAnimations: true,
      );
      final centre = regionCenter(tester, _id);
      final gesture = await tester.startGesture(centre);
      await gesture.moveTo(centre + const Offset(130, 0));
      await tester.pump();
      await gesture.up();
      await tester.pump();
      expect(painterOf<JoystickPainter>(tester).vector, Offset.zero);
      expect(painterOf<JoystickPainter>(tester).press, 0);
    });

    testWidgets('a floating stick is drawn where the finger landed', (
      tester,
    ) async {
      await pump(
        tester,
        const Control(
          JoystickSensor(origin: StickOrigin.floating),
          MotionBinding.leftStick(),
        ),
      );
      final rect = tester.getRect(regionBox(_id));
      final gesture = await tester.startGesture(
        rect.topLeft + const Offset(50, 60),
      );
      await tester.pump();
      expect(painterOf<JoystickPainter>(tester).origin, const Offset(50, 60));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(painterOf<JoystickPainter>(tester).origin, isNull);
    });
  });

  group('D-pad', () {
    testWidgets('a hat answers every new direction', (tester) async {
      await pump(tester, const Control(DPadSensor(), DirectionBinding.hat()));
      final centre = regionCenter(tester, _id);
      final gesture = await tester.startGesture(centre + const Offset(60, 0));
      expect(feedback.types, [KeyboardFeedbackType.press]);
      await gesture.moveTo(centre + const Offset(70, 0));
      expect(feedback.types, hasLength(1));
      await gesture.moveTo(centre + const Offset(0, 60));
      expect(feedback.types, hasLength(2));
      await gesture.up();
      await tester.pumpAndSettle();
    });

    testWidgets('the centre button answers when the finger lands', (
      tester,
    ) async {
      await pump(
        tester,
        const Control(
          DPadSensor(pressKey: pressId),
          DirectionBinding.arrows(),
          KeyboardAction.enter(),
        ),
      );
      final gesture = await tester.startGesture(regionCenter(tester, _id));
      expect(feedback.types, [KeyboardFeedbackType.press]);
      await gesture.up();
      expect(feedback.types.last, KeyboardFeedbackType.release);
      await tester.pumpAndSettle();
    });

    testWidgets('a diagonal pushes both sides', (tester) async {
      await pump(
        tester,
        const Control(DPadSensor(directions: 8), DirectionBinding.hat()),
      );
      final gesture = await tester.startGesture(
        regionCenter(tester, _id) + const Offset(50, -50),
      );
      await tester.pumpAndSettle();
      final push = painterOf<DPadPainter>(tester).push;
      expect(push.dx, greaterThan(0.5));
      expect(push.dy, lessThan(-0.5));
      expect(push.distance, closeTo(1, 1e-6));
      await gesture.up();
      await tester.pumpAndSettle();
    });
  });

  group('Trigger', () {
    testWidgets('crossing the threshold presses and releases', (tester) async {
      await pump(
        tester,
        const Control(
          TriggerSensor(pressThreshold: 0.5, pressKey: pressId),
          MotionBinding.leftTrigger(),
          KeyboardAction.gamepadButton(GamepadButton.leftShoulder),
        ),
      );
      final rect = tester.getRect(regionBox(_id));
      final gesture = await tester.startGesture(
        rect.bottomCenter - const Offset(0, 10),
      );
      expect(feedback.types, isEmpty);
      await gesture.moveTo(rect.center - const Offset(0, 40));
      expect(feedback.types, [KeyboardFeedbackType.press]);
      await tester.pumpAndSettle();
      expect(painterOf<TriggerPainter>(tester).thresholdPress, 1);
      await gesture.moveTo(rect.bottomCenter - const Offset(0, 10));
      expect(feedback.types.last, KeyboardFeedbackType.release);
      await gesture.up();
      await tester.pumpAndSettle();
    });

    testWidgets('a thumb that trembles at the end reports it once', (
      tester,
    ) async {
      await pump(
        tester,
        const Control(TriggerSensor(), MotionBinding.leftTrigger()),
      );
      final rect = tester.getRect(regionBox(_id));
      final gesture = await tester.startGesture(rect.center);
      for (var i = 0; i < 4; i++) {
        await gesture.moveTo(rect.topCenter - const Offset(0, 1));
        await gesture.moveTo(rect.topCenter + const Offset(0, 2));
      }
      expect(feedback.types, [KeyboardFeedbackType.limit]);

      await gesture.moveTo(rect.center);
      await gesture.moveTo(rect.topCenter - const Offset(0, 1));
      expect(feedback.types, hasLength(2));
      await gesture.up();
      await tester.pumpAndSettle();
    });

    testWidgets('a full pull without a button reports the limit', (
      tester,
    ) async {
      await pump(
        tester,
        const Control(TriggerSensor(), MotionBinding.leftTrigger()),
      );
      final rect = tester.getRect(regionBox(_id));
      final gesture = await tester.startGesture(rect.center);
      await gesture.moveTo(rect.topCenter - const Offset(0, 5));
      expect(feedback.types, [KeyboardFeedbackType.limit]);
      await gesture.up();
      await tester.pumpAndSettle();
    });
  });

  group('Wheel', () {
    testWidgets('turns on without a jump and rests in a detent', (
      tester,
    ) async {
      await pump(
        tester,
        const Control(WheelSensor(detentPixels: 20), MotionBinding.scroll()),
      );
      final centre = regionCenter(tester, _id);
      final gesture = await tester.startGesture(centre);
      var last = 0.0;
      for (var moved = 5; moved <= 50; moved += 5) {
        await gesture.moveTo(centre - Offset(0, moved.toDouble()));
        await tester.pump();
        final travel = painterOf<WheelPainter>(tester).travel;
        expect(travel - last, closeTo(0.25, 1e-6));
        last = travel;
      }
      await gesture.up();
      await tester.pumpAndSettle();
      expect(painterOf<WheelPainter>(tester).travel, 3);
    });
  });

  group('Touchpad', () {
    testWidgets('lights every finger and fades out where it was', (
      tester,
    ) async {
      await pump(tester, const Control(TouchpadSensor(), TouchpadBinding()));
      final rect = tester.getRect(regionBox(_id));
      final first = await tester.startGesture(
        rect.topLeft + const Offset(40, 40),
      );
      final second = await tester.startGesture(
        rect.topLeft + const Offset(90, 60),
      );
      await tester.pumpAndSettle();
      expect(painterOf<TouchpadPainter>(tester).fingers, const [
        Offset(40, 40),
        Offset(90, 60),
      ]);

      await second.up();
      await first.up();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      final fading = painterOf<TouchpadPainter>(tester);
      expect(fading.press, inExclusiveRange(0, 1));
      expect(fading.fingers, isNotEmpty);
      await tester.pumpAndSettle();
      expect(painterOf<TouchpadPainter>(tester).press, 0);
    });
  });

  test('labels are part of a sensor value', () {
    expect(
      const JoystickSensor(label: 'L'),
      isNot(const JoystickSensor(label: 'R')),
    );
    expect(
      const TriggerSensor(label: 'LT'),
      isNot(const TriggerSensor(label: 'RT')),
    );
    expect(const TriggerSensor(label: 'LT').toString(), contains('LT'));
  });
}
