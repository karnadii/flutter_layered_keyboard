import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/src/widgets/region_painters.dart';
import 'package:flutter_test/flutter_test.dart';

import '../devices/device_harness.dart';
import 'region_harness.dart';

const _pad = 'pad';

const _layout = KeyboardLayout(
  'regions',
  RowNode([LayoutChild.flex(RegionSlot(_pad), 1)]),
);

KeyboardAction _act(String name) => KeyboardAction.character(name);

class _Harness {
  _Harness(this.region, this.devices, this.scheduler, this.deviceEvents) {
    region.controller.addSensorEventListener(
      (event) => gestures.add(event as TouchpadGestureEvent),
    );
  }

  final RegionHarness region;
  final EmulatedDevices devices;
  final FakeEmulationScheduler scheduler;
  final List<EmulatedDeviceEvent> deviceEvents;
  final List<TouchpadGestureEvent> gestures = [];

  List<KeyboardAction> get taps => region.tappedActionsAfter(0);

  double get wheel => deviceEvents.whereType<MouseWheelEvent>().fold(
    0,
    (sum, event) => sum + event.vertical,
  );

  List<EmulatedMouseButtonEvent> get buttons =>
      deviceEvents.whereType<EmulatedMouseButtonEvent>().toList();

  List<bool> get controlEdges => [
    for (final event in deviceEvents.whereType<EmulatedKeyEvent>())
      if (event.key == PhysicalKeyboardKey.controlLeft) event.isPressed,
  ];

  List<TouchpadGesturePhase> get phases => [
    for (final event in gestures) event.phase,
  ];

  Future<void> advance(WidgetTester tester, int milliseconds) async {
    scheduler.advance(Duration(milliseconds: milliseconds));
    await tester.pump();
  }
}

Future<_Harness> _pump(
  WidgetTester tester, {
  TouchpadBinding binding = const TouchpadBinding(),
  double? rotationStep,
  bool enableThreeFingerDrag = false,
  bool enableTapAndDrag = false,
  KeyboardFeedback feedback = KeyboardFeedback.none,
}) async {
  final scheduler = FakeEmulationScheduler();
  final devices = EmulatedDevices(
    keyboard: const EmulatedKeyboardConfig(),
    mouse: const EmulatedMouseConfig(hasHorizontalWheel: true),
    clock: scheduler,
    scheduler: scheduler,
  );
  addTearDown(devices.dispose);
  final events = recordEvents(devices);
  final region = await pumpRegionKeyboard(
    tester,
    layout: _layout,
    controls: {
      _pad: Control(
        TouchpadSensor(
          enableTapAndDrag: enableTapAndDrag,
          enableThreeFingerDrag: enableThreeFingerDrag,
          rotationStep: rotationStep ?? const TouchpadSensor().rotationStep,
        ),
        binding,
      ),
    },
    devices: devices,
    feedback: feedback,
  );
  return _Harness(region, devices, scheduler, events);
}

/// Puts a finger down at each of [offsets] from the middle of the pad.
Future<List<TestGesture>> _land(
  WidgetTester tester,
  List<Offset> offsets,
) async {
  final center = regionCenter(tester, _pad);
  final fingers = [
    for (final (index, offset) in offsets.indexed)
      await tester.startGesture(center + offset, pointer: index + 1),
  ];
  await tester.pump();
  return fingers;
}

/// Moves every finger to the same place of [targets] in small steps, one
/// finger after the other as a touch screen reports them.
Future<void> _moveTo(
  WidgetTester tester,
  List<TestGesture> fingers,
  List<Offset> from,
  List<Offset> targets, {
  int steps = 20,
}) async {
  final center = regionCenter(tester, _pad);
  for (var step = 1; step <= steps; step++) {
    for (final (index, finger) in fingers.indexed) {
      final position = Offset.lerp(from[index], targets[index], step / steps)!;
      await finger.moveTo(center + position);
    }
  }
  await tester.pump();
}

Future<void> _lift(WidgetTester tester, List<TestGesture> fingers) async {
  for (final finger in fingers) {
    await finger.up();
  }
  await tester.pump();
}

Future<List<TestGesture>> _drag(
  WidgetTester tester,
  List<Offset> from,
  List<Offset> to,
) async {
  final fingers = await _land(tester, from);
  await _moveTo(tester, fingers, from, to);
  return fingers;
}

List<Offset> _row(int count, double gap, [Offset shift = Offset.zero]) => [
  for (var i = 0; i < count; i++)
    Offset((i - (count - 1) / 2) * gap, 0) + shift,
];

class _RecordingFeedback implements KeyboardFeedback {
  final List<KeyboardFeedbackEvent> events = [];

  List<KeyboardFeedbackType> get types => [for (final e in events) e.type];

  @override
  void perform(KeyboardFeedbackEvent event) => events.add(event);
}

void main() {
  group('feedback', () {
    const press = KeyboardFeedbackType.press;
    const detent = KeyboardFeedbackType.detent;
    const gesture = KeyboardFeedbackType.gesture;

    testWidgets('a swipe that runs an action answers once', (tester) async {
      final feedback = _RecordingFeedback();
      await _pump(
        tester,
        feedback: feedback,
        binding: TouchpadBinding(twoFingerLeft: _act('back')),
      );
      await _lift(
        tester,
        await _drag(tester, _row(2, 40), _row(2, 40, const Offset(-110, 0))),
      );
      expect(feedback.types, [gesture]);
    });

    testWidgets('zooming in steps ticks for each', (tester) async {
      final feedback = _RecordingFeedback();
      final harness = await _pump(
        tester,
        feedback: feedback,
        binding: TouchpadBinding(
          zoom: TouchpadZoom.actions(
            zoomIn: _act('+'),
            zoomOut: _act('-'),
            scaleStep: 1.5,
          ),
        ),
      );
      await _lift(tester, await _drag(tester, _row(2, 60), _row(2, 240)));
      expect(harness.taps, isNotEmpty);
      expect(feedback.types.toSet(), {detent});
      expect(
        feedback.events.fold<int>(0, (sum, event) => sum + event.count),
        harness.taps.length,
      );
    });

    testWidgets('scrolling sideways ticks like scrolling up', (tester) async {
      final feedback = _RecordingFeedback();
      await _pump(tester, feedback: feedback);
      final from = _row(2, 60);
      await _lift(
        tester,
        await _drag(tester, from, _row(2, 60, const Offset(80, 0))),
      );
      expect(feedback.types, isNotEmpty);
      expect(feedback.types.toSet(), {detent});
    });

    testWidgets('a four-finger tap answers like a click', (tester) async {
      final feedback = _RecordingFeedback();
      await _pump(
        tester,
        feedback: feedback,
        binding: TouchpadBinding(fourFingerTap: _act('tap')),
      );
      await _lift(tester, await _land(tester, _row(4, 40)));
      expect(feedback.types, [press]);
    });

    testWidgets('a pinch that only the app hears of is silent', (tester) async {
      final feedback = _RecordingFeedback();
      await _pump(
        tester,
        feedback: feedback,
        binding: const TouchpadBinding(zoom: TouchpadZoom.none()),
      );
      await _lift(tester, await _drag(tester, _row(2, 60), _row(2, 240)));
      expect(feedback.types, isEmpty);
    });
  });

  group('pinch', () {
    testWidgets('holds Control and turns the wheel by the scale', (
      tester,
    ) async {
      final harness = await _pump(tester);
      final fingers = await _drag(tester, _row(2, 60), _row(2, 240));
      expect(harness.controlEdges, [true]);
      final scale = harness.gestures.last.scale;
      expect(scale, greaterThan(2));
      expect(harness.wheel, closeTo(7 * math.log(scale) / math.ln2, 1e-6));

      await _lift(tester, fingers);
      expect(harness.controlEdges, [true, false]);
      expect(harness.buttons, isEmpty);
      expect(harness.phases.first, TouchpadGesturePhase.start);
      expect(harness.phases.last, TouchpadGesturePhase.end);
      expect(harness.gestures.first.scale, 1);
      expect(harness.gestures.first.kind, TouchpadGestureKind.pinch);
      expect(harness.gestures.first.fingers, 2);
    });

    testWidgets('moving together zooms out', (tester) async {
      final harness = await _pump(tester);
      await _lift(tester, await _drag(tester, _row(2, 240), _row(2, 60)));
      expect(harness.wheel, lessThan(-5));
    });

    testWidgets('runs an action for every step', (tester) async {
      final harness = await _pump(
        tester,
        binding: TouchpadBinding(
          zoom: TouchpadZoom.actions(
            zoomIn: _act('+'),
            zoomOut: _act('-'),
            scaleStep: 1.5,
          ),
        ),
      );
      final from = _row(2, 60);
      final wide = _row(2, 240);
      final fingers = await _drag(tester, from, wide);
      expect(harness.taps.toSet(), {_act('+')});
      final zoomedIn = harness.taps.length;
      await _moveTo(tester, fingers, wide, from);
      expect(harness.taps.last, _act('-'));
      expect(harness.taps.length, greaterThan(zoomedIn));
      await _lift(tester, fingers);
      expect(harness.wheel, 0);
      expect(harness.controlEdges, isEmpty);
    });

    testWidgets('without a zoom only the app hears of it', (tester) async {
      final harness = await _pump(
        tester,
        binding: const TouchpadBinding(zoom: TouchpadZoom.none()),
      );
      await _lift(tester, await _drag(tester, _row(2, 60), _row(2, 240)));
      expect(harness.wheel, 0);
      expect(harness.gestures, isNotEmpty);
    });

    testWidgets('the finger that is left does nothing', (tester) async {
      final harness = await _pump(tester);
      final fingers = await _drag(tester, _row(2, 60), _row(2, 200));
      await fingers.first.up();
      harness.deviceEvents.clear();
      await fingers.last.moveBy(const Offset(0, 40));
      await tester.pump();
      expect(harness.deviceEvents, isEmpty);
      await fingers.last.up();
    });

    testWidgets('releases Control when the touch is cancelled', (tester) async {
      final harness = await _pump(tester);
      final fingers = await _drag(tester, _row(2, 60), _row(2, 200));
      await fingers.first.cancel();
      expect(harness.controlEdges, [true, false]);
      expect(harness.phases.last, TouchpadGesturePhase.cancel);
      await fingers.last.cancel();
    });

    testWidgets('releases Control when the keyboard goes away', (tester) async {
      final harness = await _pump(tester);
      final fingers = await _drag(tester, _row(2, 60), _row(2, 200));
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      expect(harness.controlEdges, [true, false]);
      expect(harness.phases.last, TouchpadGesturePhase.cancel);
      await _lift(tester, fingers);
      expect(harness.controlEdges, hasLength(2));
    });
  });

  testWidgets('two fingers that travel together scroll without a gesture', (
    tester,
  ) async {
    final harness = await _pump(tester);
    final from = _row(2, 60);
    await _lift(
      tester,
      await _drag(tester, from, _row(2, 60, const Offset(0, -60))),
    );
    expect(harness.wheel, isNot(0));
    expect(harness.controlEdges, isEmpty);
    expect(harness.gestures, isEmpty);
  });

  testWidgets('rotating runs an action for every step', (tester) async {
    final harness = await _pump(
      tester,
      binding: TouchpadBinding(
        rotateClockwise: _act('cw'),
        rotateCounterclockwise: _act('ccw'),
      ),
      rotationStep: 20,
    );
    final center = regionCenter(tester, _pad);
    final fingers = await _land(tester, _row(2, 120));
    for (var degrees = 5; degrees <= 85; degrees += 5) {
      final turned = Offset.fromDirection(degrees * math.pi / 180, 60);
      await fingers.first.moveTo(center - turned);
      await fingers.last.moveTo(center + turned);
    }
    await _lift(tester, fingers);
    expect(harness.taps, [_act('cw'), _act('cw'), _act('cw')]);
    expect(harness.gestures.last.kind, TouchpadGestureKind.rotate);
    expect(harness.gestures.last.rotation, greaterThan(1));
    expect(harness.wheel, 0);
  });

  group('four fingers', () {
    final binding = TouchpadBinding(
      fourFingerPinch: _act('together'),
      fourFingerSpread: _act('apart'),
      fourFingerTap: _act('tap'),
      fourFingerLeft: _act('left'),
      fourFingerRight: _act('right'),
      fourFingerUp: _act('up'),
      fourFingerDown: _act('down'),
    );
    for (final count in [4, 5]) {
      testWidgets('$count fingers pinch and spread once', (tester) async {
        final harness = await _pump(tester, binding: binding);
        await _lift(
          tester,
          await _drag(tester, _row(count, 70), _row(count, 20)),
        );
        expect(harness.taps, [_act('together')]);
        await _lift(
          tester,
          await _drag(tester, _row(count, 20), _row(count, 70)),
        );
        expect(harness.taps, [_act('together'), _act('apart')]);
      });

      testWidgets('$count fingers still swipe', (tester) async {
        final harness = await _pump(tester, binding: binding);
        await _lift(
          tester,
          await _drag(
            tester,
            _row(count, 30),
            _row(count, 30, const Offset(90, 0)),
          ),
        );
        expect(harness.taps, [_act('right')]);
        expect(harness.gestures.last.kind, TouchpadGestureKind.swipe);
        expect(harness.gestures.last.fingers, count);
      });
    }

    testWidgets('tap', (tester) async {
      final harness = await _pump(tester, binding: binding);
      await _lift(tester, await _land(tester, _row(4, 30)));
      expect(harness.taps, [_act('tap')]);
      expect(harness.buttons, isEmpty);
    });
  });

  group('two-finger double tap', () {
    testWidgets('runs its action instead of the clicks', (tester) async {
      final harness = await _pump(
        tester,
        binding: TouchpadBinding(twoFingerDoubleTap: _act('smart zoom')),
      );
      for (var i = 0; i < 2; i++) {
        await _lift(tester, await _land(tester, _row(2, 40)));
        await harness.advance(tester, 100);
      }
      await harness.advance(tester, 1000);
      expect(harness.taps, [_act('smart zoom')]);
      expect(harness.buttons, isEmpty);
      expect(harness.gestures.single.kind, TouchpadGestureKind.doubleTap);
    });

    testWidgets('a single tap clicks after the wait', (tester) async {
      final harness = await _pump(
        tester,
        binding: TouchpadBinding(twoFingerDoubleTap: _act('smart zoom')),
      );
      await _lift(tester, await _land(tester, _row(2, 40)));
      expect(harness.buttons, isEmpty);
      await harness.advance(tester, 300);
      await harness.advance(tester, 300);
      expect(harness.buttons, hasLength(2));
      expect(harness.buttons.first.button, MouseButton.right);
    });

    testWidgets('without an action each tap clicks at once', (tester) async {
      final harness = await _pump(tester);
      for (var i = 0; i < 2; i++) {
        await _lift(tester, await _land(tester, _row(2, 40)));
        expect(harness.buttons.where((event) => event.isPressed).length, i + 1);
        await harness.advance(tester, 100);
      }
      expect(harness.gestures, hasLength(1));
    });
  });

  testWidgets('the pad painter lights while a finger is held', (tester) async {
    await _pump(tester);
    final fingers = await _land(tester, _row(1, 40));
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }

    TouchpadPainter painter() => tester
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .map((widget) => widget.painter)
        .whereType<TouchpadPainter>()
        .first;
    expect(painter().press, greaterThan(0.5));
    expect(painter().fingers, isNotEmpty);

    await _lift(tester, fingers);
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(painter().press, lessThan(0.1), reason: 'the glow fades out');
  });

  group('one-finger double tap', () {
    testWidgets('runs its action instead of the clicks', (tester) async {
      final harness = await _pump(
        tester,
        binding: TouchpadBinding(oneFingerDoubleTap: _act('zoom')),
      );
      for (var i = 0; i < 2; i++) {
        await _lift(tester, await _land(tester, _row(1, 40)));
        await harness.advance(tester, 100);
      }
      await harness.advance(tester, 1000);
      expect(harness.taps, [_act('zoom')]);
      expect(harness.buttons, isEmpty);
      expect(harness.gestures.single.kind, TouchpadGestureKind.doubleTap);
      expect(harness.gestures.single.fingers, 1);
    });

    testWidgets('a single tap clicks after the wait', (tester) async {
      final harness = await _pump(
        tester,
        binding: TouchpadBinding(oneFingerDoubleTap: _act('zoom')),
      );
      await _lift(tester, await _land(tester, _row(1, 40)));
      expect(harness.buttons, isEmpty);
      await harness.advance(tester, 300);
      await harness.advance(tester, 300);
      expect(harness.buttons, hasLength(2));
      expect(harness.buttons.first.button, MouseButton.left);
    });

    testWidgets('without an action each tap clicks at once', (tester) async {
      final harness = await _pump(tester);
      for (var i = 0; i < 2; i++) {
        await _lift(tester, await _land(tester, _row(1, 40)));
        expect(harness.buttons.where((event) => event.isPressed).length, i + 1);
        await harness.advance(tester, 100);
      }
      expect(harness.gestures, hasLength(1));
      expect(harness.gestures.single.kind, TouchpadGestureKind.doubleTap);
      expect(harness.gestures.single.fingers, 1);
    });

    testWidgets('tap-and-drag still drags with an action set', (tester) async {
      final harness = await _pump(
        tester,
        binding: TouchpadBinding(oneFingerDoubleTap: _act('zoom')),
        enableTapAndDrag: true,
      );
      await _lift(tester, await _land(tester, _row(1, 40)));
      await harness.advance(tester, 100);

      final fingers = await _land(tester, _row(1, 40));
      // Past the landing grace, still inside the tap window.
      await harness.advance(tester, 50);
      await _moveTo(tester, fingers, _row(1, 40), [const Offset(160, 0)]);
      expect(
        harness.buttons.any(
          (event) => event.button == MouseButton.left && event.isPressed,
        ),
        isTrue,
      );
      expect(harness.taps, isEmpty);

      await _lift(tester, fingers);
      await harness.advance(tester, 1000);
      expect(harness.taps, isEmpty);
    });
  });

  group('two-finger swipe', () {
    final binding = TouchpadBinding(
      twoFingerLeft: _act('back'),
      twoFingerRight: _act('forward'),
    );
    testWidgets('runs once and does not scroll', (tester) async {
      final harness = await _pump(tester, binding: binding);
      await _lift(
        tester,
        await _drag(tester, _row(2, 40), _row(2, 40, const Offset(-110, 0))),
      );
      expect(harness.taps, [_act('back')]);
      expect(harness.deviceEvents.whereType<MouseWheelEvent>(), isEmpty);
    });

    testWidgets('leaves vertical scrolling alone', (tester) async {
      final harness = await _pump(tester, binding: binding);
      await _lift(
        tester,
        await _drag(tester, _row(2, 40), _row(2, 40, const Offset(0, 60))),
      );
      expect(harness.taps, isEmpty);
      expect(harness.wheel, isNot(0));
    });

    testWidgets('from the right edge runs the edge action', (tester) async {
      final harness = await _pump(
        tester,
        binding: TouchpadBinding(rightEdgeSwipe: _act('notifications')),
      );
      const right = Offset(170, 0);
      await _lift(
        tester,
        await _drag(
          tester,
          _row(2, 40, right),
          _row(2, 40, right - const Offset(110, 0)),
        ),
      );
      expect(harness.taps, [_act('notifications')]);

      await _lift(
        tester,
        await _drag(tester, _row(2, 40), _row(2, 40, const Offset(-110, 0))),
      );
      expect(harness.taps, hasLength(1));
      expect(harness.deviceEvents.whereType<MouseWheelEvent>(), isNotEmpty);
    });
  });

  testWidgets('three fingers drag with the left button held', (tester) async {
    final harness = await _pump(
      tester,
      binding: TouchpadBinding(threeFingerRight: _act('never')),
      enableThreeFingerDrag: true,
    );
    final from = _row(3, 40);
    final fingers = await _drag(
      tester,
      from,
      _row(3, 40, const Offset(100, 0)),
    );
    expect(harness.buttons.single.isPressed, isTrue);
    expect(harness.buttons.single.button, MouseButton.left);
    final moved = harness.deviceEvents.whereType<MouseMotionEvent>().fold(
      0.0,
      (sum, event) => sum + event.dx,
    );
    expect(moved, inInclusiveRange(70, 100));
    await fingers.first.up();
    expect(harness.buttons, hasLength(2));
    expect(harness.buttons.last.isPressed, isFalse);
    await _lift(tester, fingers.sublist(1));
    expect(harness.buttons, hasLength(2));
    expect(harness.taps, isEmpty);
  });
}
