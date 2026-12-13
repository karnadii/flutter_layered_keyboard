import 'dart:math' as math;

import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/src/controller/keyboard_runtime.dart';
import 'package:flutter_layered_keyboard/src/gestures/sensor_engines/touchpad_engine.dart';
import 'package:flutter_test/flutter_test.dart';

import '../devices/fake_device_output.dart';
import 'region_harness.dart';

const _pad = 'pad';

const _layout = KeyboardLayout(
  'regions',
  RowNode([LayoutChild.flex(RegionSlot(_pad), 1)]),
);

const _click = KeyBinding(action: KeyboardAction.touchpadClick());

/// A pumped touchpad with its devices and events.
class _TouchpadHarness {
  _TouchpadHarness({required this.region, required this.devices});

  final RegionHarness region;
  final FakeDeviceOutput devices;

  LayeredKeyboardController get controller => region.controller;

  TouchpadEngine get engine =>
      KeyboardRuntime.of(controller).sensorEngines.engineFor(_pad)
          as TouchpadEngine;

  List<({double dx, double dy})> get motions => devices.mouseMoves;

  List<({double vertical, double horizontal})> get wheels =>
      devices.mouseScrolls;

  List<({MouseButton button, bool isPressed})> get buttons =>
      devices.mouseButtonEvents;

  /// Advances the test clock by [duration], running the pad's timers.
  Future<void> advance(WidgetTester tester, Duration duration) async {
    await tester.pump(duration);
  }
}

Future<_TouchpadHarness> _pump(
  WidgetTester tester, {
  Control region = const Control(TouchpadSensor(), TouchpadBinding()),
  int mouseButtons = 3,
  bool hasHorizontalWheel = true,
  double countsPerPixel = 1,
  bool hasTouchpad = false,
  KeyboardFeedback feedback = KeyboardFeedback.none,
  KeyboardKeymap? keymap,
  double width = 400,
  double? height,
}) async {
  final devices = FakeDeviceOutput(
    mouseButtons: mouseButtons,
    hasHorizontalWheel: hasHorizontalWheel,
    countsPerPixel: countsPerPixel,
    hasTouchpad: hasTouchpad,
  );
  addTearDown(devices.dispose);
  final regionHarness = keymap != null
      ? await pumpRegionKeymap(
          tester,
          keymap,
          deviceOutput: devices,
          feedback: feedback,
          width: width,
          height: height,
        )
      : await pumpRegionKeyboard(
          tester,
          layout: _layout,
          controls: {_pad: region},
          deviceOutput: devices,
          feedback: feedback,
          width: width,
          height: height,
        );
  return _TouchpadHarness(region: regionHarness, devices: devices);
}

Future<TestGesture> _down(
  WidgetTester tester,
  Offset position, {
  int pointer = 1,
}) async {
  final gesture = await tester.startGesture(position, pointer: pointer);
  await tester.pump();
  return gesture;
}

Future<void> _move(
  WidgetTester tester,
  TestGesture gesture,
  Offset delta, {
  Duration elapsed = Duration.zero,
}) async {
  if (elapsed > Duration.zero) await tester.pump(elapsed);
  await gesture.moveBy(delta);
  await tester.pump();
}

/// Starts [fingers] fingers around [centre] and returns them.
Future<List<TestGesture>> _fingers(
  WidgetTester tester,
  Offset centre, {
  int fingers = 2,
}) async {
  final gestures = <TestGesture>[];
  for (var i = 0; i < fingers; i++) {
    gestures.add(
      await tester.startGesture(
        centre + Offset((i - (fingers - 1) / 2) * 24, 0),
        pointer: i + 1,
      ),
    );
  }
  await tester.pump();
  return gestures;
}

Future<void> _lift(WidgetTester tester, List<TestGesture> gestures) async {
  for (final gesture in gestures) {
    await gesture.up();
  }
  await tester.pump();
}

Future<void> _tap(
  WidgetTester tester,
  Offset position, {
  int fingers = 1,
}) async {
  final gestures = await _fingers(tester, position, fingers: fingers);
  await _lift(tester, gestures);
}

SemanticsNode _semantics(WidgetTester tester) => tester.getSemantics(
  find.descendant(of: regionBox(_pad), matching: find.byType(Semantics)),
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
  group('pointer motion', () {
    testWidgets('one finger moves the mouse by its travel', (tester) async {
      final harness = await _pump(tester);
      final gesture = await _down(tester, regionCenter(tester, _pad));
      await harness.advance(tester, const Duration(milliseconds: 40));

      await _move(tester, gesture, const Offset(20, -10));
      expect(harness.motions, hasLength(1));
      // No acceleration by default: the device gets the raw travel.
      expect(harness.motions.single.dx, 20);
      expect(harness.motions.single.dy, -10);

      await gesture.up();
      await tester.pump();
    });

    testWidgets('sensitivity multiplies the travel', (tester) async {
      final harness = await _pump(
        tester,
        region: const Control(
          TouchpadSensor(sensitivity: 2),
          TouchpadBinding(),
        ),
      );
      final gesture = await _down(tester, regionCenter(tester, _pad));
      await harness.advance(tester, const Duration(milliseconds: 40));

      await _move(tester, gesture, const Offset(20, 0));
      expect(harness.motions.single.dx, 40);

      await gesture.up();
      await tester.pump();
    });

    testWidgets('the mouse resolution applies on the device', (tester) async {
      final harness = await _pump(tester, countsPerPixel: 2);
      final gesture = await _down(tester, regionCenter(tester, _pad));
      await harness.advance(tester, const Duration(milliseconds: 40));

      await _move(tester, gesture, const Offset(20, 0));
      expect(harness.motions.single.dx, 40);

      await gesture.up();
      await tester.pump();
    });

    testWidgets('a finger in the clickpad zone moves nothing', (tester) async {
      final harness = await _pump(
        tester,
        region: const Control(
          TouchpadSensor(clickpadZone: ClickpadZone(width: 0.5, height: 0.5)),
          TouchpadBinding(),
        ),
      );
      final rect = tester.getRect(regionBox(_pad));
      final gesture = await _down(
        tester,
        Offset(rect.right - 10, rect.bottom - 10),
      );

      await _move(tester, gesture, const Offset(30, 30));
      expect(harness.motions, isEmpty);

      await gesture.up();
      await tester.pump();
    });
  });

  group('resting thumb', () {
    testWidgets('a thumb resting in the clickpad zone does not turn motion '
        'into scrolling', (tester) async {
      final harness = await _pump(
        tester,
        region: const Control(
          TouchpadSensor(clickpadZone: ClickpadZone()),
          TouchpadBinding(),
        ),
      );
      final rect = tester.getRect(regionBox(_pad));
      final thumb = await _down(
        tester,
        Offset(rect.right - 10, rect.bottom - 5),
      );
      final finger = await _down(
        tester,
        rect.topLeft + const Offset(40, 20),
        pointer: 2,
      );
      await harness.advance(tester, const Duration(milliseconds: 200));

      await _move(tester, finger, const Offset(30, 0));
      expect(harness.wheels, isEmpty);
      expect(harness.motions, isNotEmpty);

      await finger.up();
      await thumb.up();
      await tester.pump();
    });
  });

  group('taps', () {
    testWidgets('one, two and three fingers tap left, right and middle', (
      tester,
    ) async {
      for (final (fingers, button) in [
        (1, MouseButton.left),
        (2, MouseButton.right),
        (3, MouseButton.middle),
      ]) {
        final harness = await _pump(tester);
        await _tap(tester, regionCenter(tester, _pad), fingers: fingers);
        expect(harness.buttons, [(button: button, isPressed: true)]);
        await harness.advance(tester, const Duration(milliseconds: 20));
        expect(harness.buttons.last, (button: button, isPressed: false));
      }
    });

    testWidgets('fingers landing within the grace window are one tap', (
      tester,
    ) async {
      final harness = await _pump(tester);
      final centre = regionCenter(tester, _pad);
      final first = await _down(tester, centre - const Offset(20, 0));
      await harness.advance(tester, const Duration(milliseconds: 20));
      final second = await _down(
        tester,
        centre + const Offset(20, 0),
        pointer: 2,
      );

      // The first finger does not move the pointer while the others land.
      await first.moveBy(const Offset(10, 0));
      await tester.pump();
      expect(harness.motions, isEmpty);

      await first.up();
      await second.up();
      await tester.pump();
      expect(harness.buttons, [(button: MouseButton.right, isPressed: true)]);
      // Lets the short device press-release timers finish.
      await tester.pump(const Duration(milliseconds: 50));
    });

    testWidgets('a finger landing after the grace window is not the tap', (
      tester,
    ) async {
      final harness = await _pump(tester);
      final centre = regionCenter(tester, _pad);
      final first = await _down(tester, centre - const Offset(20, 0));
      await harness.advance(tester, const Duration(milliseconds: 60));
      final second = await _down(
        tester,
        centre + const Offset(20, 0),
        pointer: 2,
      );

      await first.up();
      await second.up();
      await tester.pump();
      expect(harness.buttons, isEmpty);
    });

    testWidgets('movement within the slop is still a tap', (tester) async {
      final harness = await _pump(tester);
      final gesture = await _down(tester, regionCenter(tester, _pad));

      await _move(tester, gesture, const Offset(10, 0));
      await gesture.up();
      await tester.pump();

      expect(harness.motions, isEmpty);
      expect(harness.buttons, [(button: MouseButton.left, isPressed: true)]);
      // Lets the short device press-release timers finish.
      await tester.pump(const Duration(milliseconds: 50));
    });

    testWidgets('movement past the slop is no tap', (tester) async {
      final harness = await _pump(tester);
      final gesture = await _down(tester, regionCenter(tester, _pad));
      await harness.advance(tester, const Duration(milliseconds: 40));

      await _move(tester, gesture, const Offset(25, 0));
      await gesture.up();
      await tester.pump();

      expect(harness.motions, hasLength(1));
      expect(harness.buttons, isEmpty);
    });

    testWidgets('a hold past the timeout is no tap', (tester) async {
      final harness = await _pump(tester);
      final gesture = await _down(tester, regionCenter(tester, _pad));

      await harness.advance(tester, const Duration(milliseconds: 200));
      await gesture.up();
      await tester.pump();

      expect(harness.buttons, isEmpty);
    });

    testWidgets('after a two-finger gesture one finger does not move the '
        'pointer until every finger lifts', (tester) async {
      final harness = await _pump(tester);
      final centre = regionCenter(tester, _pad);
      final fingers = await _fingers(tester, centre);
      final mark = harness.motions.length;

      await fingers.first.moveBy(const Offset(0, -24));
      await fingers.last.moveBy(const Offset(0, -24));
      await tester.pump();
      expect(harness.wheels, isNotEmpty, reason: 'two fingers scroll');

      await fingers.first.up();
      await tester.pump();
      await fingers.last.moveBy(const Offset(30, 0));
      await tester.pump();
      expect(
        harness.motions,
        hasLength(mark),
        reason: 'single-finger motion is locked until every finger lifts',
      );

      await fingers.last.up();
      await tester.pump();
    });
  });

  group('tap and drag', () {
    testWidgets('a tap is delayed by the timeout', (tester) async {
      final harness = await _pump(
        tester,
        region: const Control(
          TouchpadSensor(enableTapAndDrag: true),
          TouchpadBinding(),
        ),
      );
      await _tap(tester, regionCenter(tester, _pad));
      expect(harness.buttons, isEmpty);

      await harness.advance(tester, const Duration(milliseconds: 180));
      expect(harness.buttons, [(button: MouseButton.left, isPressed: true)]);
      await harness.advance(tester, const Duration(milliseconds: 20));
      expect(harness.buttons.last, (
        button: MouseButton.left,
        isPressed: false,
      ));
    });

    testWidgets('a second touch that moves drags', (tester) async {
      final harness = await _pump(
        tester,
        region: const Control(
          TouchpadSensor(enableTapAndDrag: true),
          TouchpadBinding(),
        ),
      );
      await _tap(tester, regionCenter(tester, _pad));
      final gesture = await _down(tester, regionCenter(tester, _pad));
      expect(harness.buttons.single, (
        button: MouseButton.left,
        isPressed: true,
      ));
      await harness.advance(tester, const Duration(milliseconds: 40));

      await _move(tester, gesture, const Offset(30, 0));
      await gesture.up();
      await tester.pump();
      expect(harness.buttons.last, (
        button: MouseButton.left,
        isPressed: false,
      ));
    });

    testWidgets('a double tap clicks twice', (tester) async {
      final harness = await _pump(
        tester,
        region: const Control(
          TouchpadSensor(enableTapAndDrag: true),
          TouchpadBinding(),
        ),
      );
      await _tap(tester, regionCenter(tester, _pad));
      await harness.advance(tester, const Duration(milliseconds: 40));
      await _tap(tester, regionCenter(tester, _pad));
      await harness.advance(tester, const Duration(milliseconds: 200));

      expect(harness.buttons, [
        (button: MouseButton.left, isPressed: true),
        (button: MouseButton.left, isPressed: false),
        (button: MouseButton.left, isPressed: true),
        (button: MouseButton.left, isPressed: false),
      ]);
    });

    testWidgets('drag lock keeps the button until the next tap', (
      tester,
    ) async {
      final harness = await _pump(
        tester,
        region: const Control(
          TouchpadSensor(enableTapAndDrag: true, enableDragLock: true),
          TouchpadBinding(),
        ),
      );
      await _tap(tester, regionCenter(tester, _pad));
      final gesture = await _down(tester, regionCenter(tester, _pad));
      await harness.advance(tester, const Duration(milliseconds: 40));
      await _move(tester, gesture, const Offset(30, 0));
      await gesture.up();
      await tester.pump();
      expect(
        harness.devices.heldMouseButtons,
        contains(MouseButton.left),
        reason: 'the drag button stays held',
      );

      await _tap(tester, regionCenter(tester, _pad));
      expect(harness.devices.heldMouseButtons, isEmpty);
    });
  });

  group('scrolling', () {
    testWidgets('two fingers send fractional detents', (tester) async {
      final harness = await _pump(tester);
      final fingers = await _fingers(tester, regionCenter(tester, _pad));

      for (final finger in fingers) {
        await finger.moveBy(const Offset(0, -24));
      }
      await tester.pump();
      expect(harness.wheels.map((event) => event.vertical), [2.0]);
      expect(harness.wheels.single.horizontal, 0);

      await _lift(tester, fingers);
    });

    testWidgets('natural scrolling follows the fingers', (tester) async {
      final harness = await _pump(
        tester,
        region: const Control(
          TouchpadSensor(
            scrolling: TouchpadScrolling(isNaturalScrolling: true),
          ),
          TouchpadBinding(),
        ),
      );
      final fingers = await _fingers(tester, regionCenter(tester, _pad));

      for (final finger in fingers) {
        await finger.moveBy(const Offset(0, -24));
      }
      await tester.pump();
      expect(harness.wheels.single.vertical, -2.0);

      await _lift(tester, fingers);
    });

    testWidgets('the dominant axis locks with hysteresis', (tester) async {
      final harness = await _pump(tester);
      final fingers = await _fingers(tester, regionCenter(tester, _pad));

      for (final finger in fingers) {
        await finger.moveBy(const Offset(0, -24));
      }
      await tester.pump();
      expect(harness.wheels.map((event) => event.vertical), [2.0]);

      // A small sideways wobble is dropped while the vertical axis is locked.
      for (final finger in fingers) {
        await finger.moveBy(const Offset(10, 0));
      }
      await tester.pump();
      expect(harness.wheels.map((event) => event.horizontal), everyElement(0));

      // A clear change of direction takes over.
      for (final finger in fingers) {
        await finger.moveBy(const Offset(100, 0));
      }
      await tester.pump();
      expect(harness.wheels.last.horizontal, greaterThan(0));

      await _lift(tester, fingers);
    });

    testWidgets('coasting is off by default', (tester) async {
      final harness = await _pump(tester);
      final fingers = await _fingers(tester, regionCenter(tester, _pad));
      await tester.pump(const Duration(milliseconds: 16));
      for (final finger in fingers) {
        await finger.moveBy(const Offset(0, -24));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await _lift(tester, fingers);
      final count = harness.wheels.length;

      await harness.advance(tester, const Duration(milliseconds: 100));
      expect(harness.wheels, hasLength(count));
    });

    testWidgets('coasting keeps scrolling after the lift until a new touch', (
      tester,
    ) async {
      final harness = await _pump(
        tester,
        region: const Control(
          TouchpadSensor(scrolling: TouchpadScrolling(enableCoasting: true)),
          TouchpadBinding(),
        ),
      );
      // Test gestures carry no timestamp, so the flick sends its events
      // with the times a real finger would: the pad reads its scrolling
      // velocity from them.
      final centre = regionCenter(tester, _pad);
      final first = centre + const Offset(-12, 0);
      final second = centre + const Offset(12, 0);
      Future<void> send(PointerEvent event) async {
        await tester.sendEventToBinding(event);
        await tester.pump();
      }

      await send(
        PointerDownEvent(
          pointer: 1,
          position: first,
          viewId: tester.view.viewId,
        ),
      );
      await send(
        PointerDownEvent(
          pointer: 2,
          position: second,
          viewId: tester.view.viewId,
        ),
      );
      await harness.advance(tester, const Duration(milliseconds: 40));
      await send(
        PointerMoveEvent(
          pointer: 1,
          position: first + const Offset(0, -24),
          delta: const Offset(0, -24),
          viewId: tester.view.viewId,
          timeStamp: const Duration(milliseconds: 40),
        ),
      );
      await harness.advance(tester, const Duration(milliseconds: 16));
      await send(
        PointerMoveEvent(
          pointer: 2,
          position: second + const Offset(0, -24),
          delta: const Offset(0, -24),
          viewId: tester.view.viewId,
          timeStamp: const Duration(milliseconds: 56),
        ),
      );
      await harness.advance(tester, const Duration(milliseconds: 16));
      await send(
        PointerUpEvent(
          pointer: 1,
          position: first + const Offset(0, -24),
          viewId: tester.view.viewId,
          timeStamp: const Duration(milliseconds: 72),
        ),
      );
      await send(
        PointerUpEvent(
          pointer: 2,
          position: second + const Offset(0, -24),
          viewId: tester.view.viewId,
          timeStamp: const Duration(milliseconds: 72),
        ),
      );
      final count = harness.wheels.length;

      await harness.advance(tester, const Duration(milliseconds: 16));
      expect(harness.wheels.length, greaterThan(count));

      // A new touch stops the coasting.
      final stopped = harness.wheels.length;
      await _down(tester, regionCenter(tester, _pad));
      await harness.advance(tester, const Duration(milliseconds: 100));
      expect(harness.wheels, hasLength(stopped));
    });

    testWidgets('the right edge scrolls vertically with one finger', (
      tester,
    ) async {
      final harness = await _pump(
        tester,
        region: const Control(
          TouchpadSensor(edgeScrolling: EdgeScrolling()),
          TouchpadBinding(),
        ),
      );
      final rect = tester.getRect(regionBox(_pad));
      final gesture = await _down(
        tester,
        Offset(rect.right - 4, rect.center.dy),
      );
      await harness.advance(tester, const Duration(milliseconds: 40));

      await _move(tester, gesture, const Offset(0, -12));
      expect(harness.wheels.single.vertical, 1.0);
      expect(harness.motions, isEmpty);

      await gesture.up();
      await tester.pump();
      // Lets the short device press-release timers finish.
      await tester.pump(const Duration(milliseconds: 50));
    });

    testWidgets('the bottom edge pans with a horizontal wheel', (tester) async {
      final harness = await _pump(
        tester,
        region: const Control(
          TouchpadSensor(edgeScrolling: EdgeScrolling()),
          TouchpadBinding(),
        ),
      );
      final rect = tester.getRect(regionBox(_pad));
      final gesture = await _down(
        tester,
        Offset(rect.center.dx, rect.bottom - 4),
      );
      await harness.advance(tester, const Duration(milliseconds: 40));

      await _move(tester, gesture, const Offset(12, 0));
      expect(harness.wheels.single.horizontal, 1.0);
      expect(harness.motions, isEmpty);

      await gesture.up();
      await tester.pump();
      // Lets the short device press-release timers finish.
      await tester.pump(const Duration(milliseconds: 50));
    });

    testWidgets('without a horizontal wheel the bottom edge is pointer '
        'motion', (tester) async {
      final harness = await _pump(
        tester,
        hasHorizontalWheel: false,
        region: const Control(
          TouchpadSensor(edgeScrolling: EdgeScrolling()),
          TouchpadBinding(),
        ),
      );
      final rect = tester.getRect(regionBox(_pad));
      final gesture = await _down(
        tester,
        Offset(rect.center.dx, rect.bottom - 4),
      );
      await harness.advance(tester, const Duration(milliseconds: 40));

      await _move(tester, gesture, const Offset(20, 0));
      expect(harness.motions, hasLength(1));
      expect(harness.wheels, isEmpty);

      await gesture.up();
      await tester.pump();
    });

    testWidgets('scroll mode scrolls with one finger and never moves the '
        'pointer', (tester) async {
      final harness = await _pump(
        tester,
        region: const Control(
          TouchpadSensor(),
          TouchpadBinding(motion: TouchpadMotion.scroll),
        ),
      );
      final gesture = await _down(tester, regionCenter(tester, _pad));
      await harness.advance(tester, const Duration(milliseconds: 40));

      await _move(tester, gesture, const Offset(0, -24));
      expect(harness.wheels.single.vertical, 2.0);
      expect(harness.motions, isEmpty);

      await gesture.up();
      await tester.pump();
    });
  });

  group('swipes', () {
    testWidgets('every direction of three and four fingers fires once', (
      tester,
    ) async {
      const swipes = TouchpadBinding(
        threeFingerUp: KeyboardAction.character('3u'),
        threeFingerDown: KeyboardAction.character('3d'),
        threeFingerLeft: KeyboardAction.character('3l'),
        threeFingerRight: KeyboardAction.character('3r'),
        fourFingerUp: KeyboardAction.character('4u'),
        fourFingerDown: KeyboardAction.character('4d'),
        fourFingerLeft: KeyboardAction.character('4l'),
        fourFingerRight: KeyboardAction.character('4r'),
      );
      final expected = {
        3: {
          const Offset(0, -60): const KeyboardAction.character('3u'),
          const Offset(0, 60): const KeyboardAction.character('3d'),
          const Offset(-60, 0): const KeyboardAction.character('3l'),
          const Offset(60, 0): const KeyboardAction.character('3r'),
        },
        4: {
          const Offset(0, -60): const KeyboardAction.character('4u'),
          const Offset(0, 60): const KeyboardAction.character('4d'),
          const Offset(-60, 0): const KeyboardAction.character('4l'),
          const Offset(60, 0): const KeyboardAction.character('4r'),
        },
      };
      final harness = await _pump(
        tester,
        region: const Control(TouchpadSensor(), swipes),
      );

      for (final fingers in [3, 4]) {
        for (final entry in expected[fingers]!.entries) {
          final mark = harness.region.keyEvents.length;
          final markMotions = harness.motions.length;
          final markWheels = harness.wheels.length;
          final gestures = await _fingers(
            tester,
            regionCenter(tester, _pad),
            fingers: fingers,
          );
          for (final gesture in gestures) {
            await gesture.moveBy(entry.key);
          }
          await tester.pump();
          expect(harness.region.tappedActionsAfter(mark), [
            entry.value,
          ], reason: '$fingers fingers, ${entry.key.direction}');
          expect(harness.motions, hasLength(markMotions));
          expect(harness.wheels, hasLength(markWheels));

          // It fires once per gesture.
          for (final gesture in gestures) {
            await gesture.moveBy(entry.key);
          }
          await tester.pump();
          expect(harness.region.tappedActionsAfter(mark), hasLength(1));

          await _lift(tester, gestures);
        }
      }
    });
  });

  group('clickpad', () {
    testWidgets('touchpadClick in the soft zone is a right click', (
      tester,
    ) async {
      final harness = await _pump(
        tester,
        region: const Control(
          TouchpadSensor(clickpadZone: ClickpadZone()),
          TouchpadBinding(),
        ),
      );
      final rect = tester.getRect(regionBox(_pad));
      final gesture = await _down(
        tester,
        Offset(rect.right - 10, rect.bottom - 10),
      );

      KeyboardRuntime.of(harness.controller).pressBinding(_click);
      await tester.pump();
      expect(harness.buttons, [(button: MouseButton.right, isPressed: true)]);

      KeyboardRuntime.of(harness.controller).releaseBinding(_click);
      await tester.pump();
      expect(harness.buttons.last, (
        button: MouseButton.right,
        isPressed: false,
      ));
      await gesture.up();
      await tester.pump();
      // Lets the short device press-release timers finish.
      await tester.pump(const Duration(milliseconds: 50));
    });

    testWidgets('touchpadClick outside the zone is a left click', (
      tester,
    ) async {
      final harness = await _pump(
        tester,
        region: const Control(
          TouchpadSensor(clickpadZone: ClickpadZone()),
          TouchpadBinding(),
        ),
      );
      final gesture = await _down(tester, regionCenter(tester, _pad));

      KeyboardRuntime.of(harness.controller).pressBinding(_click);
      await tester.pump();
      KeyboardRuntime.of(harness.controller).releaseBinding(_click);
      await tester.pump();
      expect(harness.buttons.map((event) => event.button), [
        MouseButton.left,
        MouseButton.left,
      ]);

      await gesture.up();
      await tester.pump();
      // Lets the short device press-release timers finish.
      await tester.pump(const Duration(milliseconds: 50));
    });

    testWidgets('the release is what the press was, after leaving the zone', (
      tester,
    ) async {
      final harness = await _pump(
        tester,
        region: const Control(
          TouchpadSensor(clickpadZone: ClickpadZone()),
          TouchpadBinding(),
        ),
      );
      final rect = tester.getRect(regionBox(_pad));
      final gesture = await _down(
        tester,
        Offset(rect.right - 10, rect.bottom - 10),
      );

      KeyboardRuntime.of(harness.controller).pressBinding(_click);
      await tester.pump();
      await _move(tester, gesture, const Offset(-100, -100));
      KeyboardRuntime.of(harness.controller).releaseBinding(_click);
      await tester.pump();

      expect(harness.buttons, [
        (button: MouseButton.right, isPressed: true),
        (button: MouseButton.right, isPressed: false),
      ]);
      await gesture.up();
      await tester.pump();
    });

    testWidgets('touchpadClick in multi-touch mode presses the touchpad '
        'button', (tester) async {
      final harness = await _pump(
        tester,
        mouseButtons: 0,
        hasTouchpad: true,
        region: const Control(
          TouchpadSensor(),
          TouchpadBinding(motion: TouchpadMotion.multiTouch),
        ),
      );
      final gesture = await _down(tester, regionCenter(tester, _pad));

      KeyboardRuntime.of(harness.controller).pressBinding(_click);
      await tester.pump();
      expect(harness.devices.isTouchpadButtonPressed, isTrue);

      KeyboardRuntime.of(harness.controller).releaseBinding(_click);
      await tester.pump();
      expect(harness.devices.isTouchpadButtonPressed, isFalse);

      await gesture.up();
      await tester.pump();
    });
  });

  group('multi-touch contacts', () {
    testWidgets('contacts are normalised to the region', (tester) async {
      final harness = await _pump(
        tester,
        mouseButtons: 0,
        hasTouchpad: true,
        region: const Control(
          TouchpadSensor(),
          TouchpadBinding(motion: TouchpadMotion.multiTouch),
        ),
      );
      final rect = tester.getRect(regionBox(_pad));
      final gesture = await _down(
        tester,
        Offset(rect.left + rect.width * 0.25, rect.top + rect.height * 0.5),
      );

      expect(
        harness.devices.touchContacts.values.single.x,
        closeTo(0.25, 1e-9),
      );
      expect(harness.devices.touchContacts.values.single.y, closeTo(0.5, 1e-9));

      await _move(
        tester,
        gesture,
        Offset(rect.width * 0.5, -rect.height * 0.25),
      );
      expect(
        harness.devices.touchContacts.values.single.x,
        closeTo(0.75, 1e-9),
      );
      expect(
        harness.devices.touchContacts.values.single.y,
        closeTo(0.25, 1e-9),
      );

      await gesture.up();
      await tester.pump();
    });

    testWidgets('each finger lifts and cancels on its own', (tester) async {
      final harness = await _pump(
        tester,
        mouseButtons: 0,
        hasTouchpad: true,
        region: const Control(
          TouchpadSensor(),
          TouchpadBinding(motion: TouchpadMotion.multiTouch),
        ),
      );
      final centre = regionCenter(tester, _pad);
      final first = await _down(tester, centre - const Offset(20, 0));
      final second = await _down(
        tester,
        centre + const Offset(20, 0),
        pointer: 2,
      );
      expect(harness.devices.touchContacts.values, hasLength(2));

      await first.up();
      await tester.pump();
      expect(harness.devices.touchContacts.values, hasLength(1));
      expect(
        harness.devices.touchHistory.where((contact) => !contact.isTouching),
        hasLength(1),
      );

      await second.cancel();
      await tester.pump();
      final cancelled = harness.devices.touchHistory.last;
      expect(cancelled.isTouching, isFalse);
      expect(cancelled.isConfident, isFalse);
      expect(harness.devices.touchContacts.values, isEmpty);
    });

    testWidgets('pressure and radius come only from real data', (tester) async {
      final harness = await _pump(
        tester,
        mouseButtons: 0,
        hasTouchpad: true,
        region: const Control(
          TouchpadSensor(),
          TouchpadBinding(motion: TouchpadMotion.multiTouch),
        ),
      );
      final rect = tester.getRect(regionBox(_pad));
      final centre = rect.center;

      await tester.sendEventToBinding(
        PointerDownEvent(
          pointer: 1,
          position: centre,
          viewId: tester.view.viewId,
          pressure: 0.7,
          pressureMin: 0.7,
          pressureMax: 0.7,
          radiusMajor: 0,
        ),
      );
      await tester.pump();
      expect(harness.devices.touchContacts.values.single.pressure, isNull);
      expect(harness.devices.touchContacts.values.single.radius, isNull);

      await tester.sendEventToBinding(
        PointerUpEvent(
          pointer: 1,
          position: centre,
          viewId: tester.view.viewId,
        ),
      );
      await tester.pump();

      await tester.sendEventToBinding(
        PointerDownEvent(
          pointer: 2,
          position: centre,
          viewId: tester.view.viewId,
          pressure: 0.5,
          pressureMin: 0.1,
          pressureMax: 0.9,
          radiusMajor: 10,
        ),
      );
      await tester.pump();
      final contact = harness.devices.touchContacts.values.single;
      expect(contact.pressure, closeTo(0.5, 1e-9));
      expect(
        contact.radius,
        closeTo(10 / math.min(rect.width, rect.height), 1e-9),
      );

      await tester.sendEventToBinding(
        PointerUpEvent(
          pointer: 2,
          position: centre,
          viewId: tester.view.viewId,
        ),
      );
      await tester.pump();
    });
  });

  group('layers', () {
    testWidgets(
      'a held finger moves the pointer or scrolls as the layer says',
      (tester) async {
        final harness = await _pump(
          tester,
          keymap: layeredSensorKeymap(
            _layout,
            const {_pad: TouchpadSensor()},
            [
              sensorLayer('default', const {_pad: TouchpadBinding()}),
              sensorLayer('overlay', const {
                _pad: TouchpadBinding(motion: TouchpadMotion.scroll),
              }),
            ],
          ),
        );
        final gesture = await _down(tester, regionCenter(tester, _pad));
        await harness.advance(tester, const Duration(milliseconds: 40));
        await _move(tester, gesture, const Offset(30, 0));
        final engine = harness.engine;
        expect(harness.motions, hasLength(1));

        harness.controller.toggleLayer('overlay');
        await tester.pump();
        expect(harness.engine, same(engine));

        await _move(tester, gesture, const Offset(30, 0));
        expect(harness.motions, hasLength(1));
        await _move(tester, gesture, const Offset(0, -24));
        expect(harness.wheels, isNotEmpty);

        await gesture.up();
        await tester.pump();
      },
    );

    testWidgets('a layer change keeps a held click until its release', (
      tester,
    ) async {
      final harness = await _pump(
        tester,
        keymap: layeredSensorKeymap(
          _layout,
          const {_pad: TouchpadSensor(clickpadZone: ClickpadZone())},
          [
            sensorLayer('default', const {_pad: TouchpadBinding()}),
            sensorLayer('overlay', const {
              _pad: TouchpadBinding(motion: TouchpadMotion.scroll),
            }),
          ],
        ),
      );
      final rect = tester.getRect(regionBox(_pad));
      final gesture = await _down(
        tester,
        Offset(rect.right - 10, rect.bottom - 10),
      );
      KeyboardRuntime.of(harness.controller).pressBinding(_click);
      await tester.pump();
      expect(harness.devices.heldMouseButtons, [MouseButton.right]);

      harness.controller.toggleLayer('overlay');
      await tester.pump();
      expect(harness.devices.heldMouseButtons, [MouseButton.right]);
      KeyboardRuntime.of(harness.controller).releaseBinding(_click);
      await tester.pump();
      expect(harness.devices.heldMouseButtons, isEmpty);

      await gesture.up();
      await tester.pump();
      // Lets the short device press-release timers finish.
      await tester.pump(const Duration(milliseconds: 50));
    });

    testWidgets('multi-touch contacts stay until the lift', (tester) async {
      final harness = await _pump(
        tester,
        hasHorizontalWheel: false,
        hasTouchpad: true,
        keymap: layeredSensorKeymap(
          _layout,
          const {_pad: TouchpadSensor()},
          [
            sensorLayer('default', const {
              _pad: TouchpadBinding(motion: TouchpadMotion.multiTouch),
            }),
            sensorLayer('overlay', const {
              _pad: TouchpadBinding(motion: TouchpadMotion.scroll),
            }),
          ],
        ),
      );
      final gesture = await _down(tester, regionCenter(tester, _pad));
      expect(harness.devices.touchContacts.values, hasLength(1));

      harness.controller.toggleLayer('overlay');
      await tester.pump();
      expect(harness.devices.touchContacts.values, hasLength(1));

      await gesture.up();
      await tester.pump();
      expect(harness.devices.touchContacts.values, isEmpty);
      expect(harness.devices.touchHistory.last.isConfident, isTrue);
    });

    testWidgets('a layer change stops coasting', (tester) async {
      final harness = await _pump(
        tester,
        keymap: layeredSensorKeymap(
          _layout,
          const {
            _pad: TouchpadSensor(
              scrolling: TouchpadScrolling(enableCoasting: true),
            ),
          },
          [
            sensorLayer('default', const {_pad: TouchpadBinding()}),
            sensorLayer('overlay', const {
              _pad: TouchpadBinding(motion: TouchpadMotion.scroll),
            }),
          ],
        ),
      );
      final fingers = await _fingers(tester, regionCenter(tester, _pad));
      await tester.pump(const Duration(milliseconds: 16));
      for (final finger in fingers) {
        await finger.moveBy(const Offset(0, -24));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await _lift(tester, fingers);

      harness.controller.toggleLayer('overlay');
      await tester.pump();
      final count = harness.wheels.length;
      await harness.advance(tester, const Duration(milliseconds: 100));
      expect(harness.wheels, hasLength(count));
    });

    testWidgets('a pause releases a locked drag', (tester) async {
      final harness = await _pump(
        tester,
        region: const Control(
          TouchpadSensor(enableTapAndDrag: true, enableDragLock: true),
          TouchpadBinding(),
        ),
      );
      await _tap(tester, regionCenter(tester, _pad));
      final gesture = await _down(tester, regionCenter(tester, _pad));
      await harness.advance(tester, const Duration(milliseconds: 40));
      await _move(tester, gesture, const Offset(30, 0));
      await gesture.up();
      await tester.pump();
      expect(harness.devices.heldMouseButtons, contains(MouseButton.left));

      KeyboardRuntime.of(harness.controller).releaseAllDevices();
      await tester.pump();
      expect(harness.devices.heldMouseButtons, isEmpty);
    });
  });

  group('region ownership', () {
    testWidgets('an unbound region draws nothing and takes no touches', (
      tester,
    ) async {
      final harness = await _pump(
        tester,
        keymap: const KeyboardKeymap(
          name: 'regions',
          defaultLayerName: 'default',
          layouts: {'regions': _layout},
          layers: {
            'default': KeyboardLayer(
              name: 'default',
              layoutId: 'regions',
              bindings: {},
            ),
          },
        ),
        height: 200,
      );
      expect(regionBox(_pad), findsNothing);
      final body = tester.getRect(find.byType(LayeredKeyboard));

      await tester.tapAt(Offset(body.right - 20, body.center.dy));
      await tester.pumpAndSettle();

      expect(harness.region.keyEvents, isEmpty);
      expect(harness.buttons, isEmpty);
    });

    testWidgets('a region over a key wins the touch there', (tester) async {
      final harness = await _pump(
        tester,
        keymap: _overlapKeymap(regionLast: true),
        height: 200,
      );
      final body = tester.getRect(find.byType(LayeredKeyboard));
      final overlap = Offset(body.center.dx - 25, body.center.dy);

      await tester.tapAt(overlap);
      await tester.pumpAndSettle();

      expect(harness.region.keyEvents, isEmpty);
      expect(harness.buttons, isNotEmpty);
    });

    testWidgets('a key over a region wins the touch there', (tester) async {
      final harness = await _pump(
        tester,
        keymap: _overlapKeymap(regionLast: false),
        height: 200,
      );
      final body = tester.getRect(find.byType(LayeredKeyboard));
      final overlap = Offset(body.center.dx - 25, body.center.dy);

      await tester.tapAt(overlap);
      await tester.pumpAndSettle();

      expect(
        harness.region.keyEvents.where(
          (event) => event.type == LayeredKeyboardEventType.keyTap,
        ),
        hasLength(1),
      );
      expect(harness.buttons, isEmpty);
    });

    testWidgets('a drag from a region over keys types nothing', (tester) async {
      final harness = await _pump(
        tester,
        keymap: _overlapKeymap(regionLast: true),
        height: 200,
      );
      final body = tester.getRect(find.byType(LayeredKeyboard));
      final gesture = await _down(
        tester,
        Offset(body.center.dx - 25, body.center.dy),
      );
      await harness.advance(tester, const Duration(milliseconds: 40));

      await _move(tester, gesture, const Offset(40, 0));
      await gesture.up();
      await tester.pumpAndSettle();

      expect(harness.region.keyEvents, isEmpty);
      expect(harness.region.controller.pressedKeys.value, isEmpty);
      expect(harness.motions, hasLength(1));
    });

    testWidgets('a region drag does not scroll the pinned grid', (
      tester,
    ) async {
      final harness = await _pump(tester, keymap: _tallKeymap(), height: 200);
      final scroll = tester
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position;
      expect(scroll.maxScrollExtent, greaterThan(0));

      final gesture = await _down(tester, regionCenter(tester, _pad));
      await harness.advance(tester, const Duration(milliseconds: 40));
      await _move(tester, gesture, const Offset(0, -40));
      await _move(tester, gesture, const Offset(0, -40));

      expect(scroll.pixels, 0, reason: 'the region owns its drag');
      expect(harness.motions, hasLength(2));

      await gesture.up();
      await tester.pumpAndSettle();
    });

    testWidgets('a removed region still ends its touch exactly once', (
      tester,
    ) async {
      final harness = await _pump(tester);
      final gesture = await _down(tester, regionCenter(tester, _pad));
      final engine = harness.engine;

      harness.controller.switchLayer('plain');
      await tester.pumpAndSettle();
      expect(regionBox(_pad), findsNothing);
      expect(
        engine.isSequenceActive,
        isTrue,
        reason: 'the touch is not over while the finger is down',
      );

      await _move(tester, gesture, const Offset(5, 5));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(engine.isSequenceActive, isFalse);
      expect(harness.region.keyEvents, isEmpty);
    });

    testWidgets('disposing the keyboard ends a held touch', (tester) async {
      final harness = await _pump(tester);
      final gesture = await _down(tester, regionCenter(tester, _pad));

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      expect(harness.engine.isSequenceActive, isFalse);

      await gesture.up();
      await tester.pumpAndSettle();
      expect(harness.devices.heldMouseButtons, isEmpty);
    });
  });

  group('region accessibility', () {
    testWidgets('the region has a label, no focus and click actions', (
      tester,
    ) async {
      await _pump(tester);
      final handle = tester.ensureSemantics();
      final node = _semantics(tester);
      final data = node.getSemanticsData();

      expect(data.label, 'Touchpad');
      expect(data.hasAction(SemanticsAction.focus), isFalse);
      expect(data.hasAction(SemanticsAction.tap), isFalse);
      final labels = (data.customSemanticsActionIds ?? const <int>[])
          .map((id) => CustomSemanticsAction.getAction(id)?.label)
          .toList();
      expect(labels, containsAll(['Click', 'Right click']));
      expect(
        find.descendant(of: regionBox(_pad), matching: find.byType(Focus)),
        findsNothing,
      );
      handle.dispose();
    });

    testWidgets('the click actions press and release the mouse', (
      tester,
    ) async {
      final harness = await _pump(tester);
      final handle = tester.ensureSemantics();
      final node = _semantics(tester);

      _perform(tester, node, 'Click');
      await tester.pump();
      expect(harness.buttons, [(button: MouseButton.left, isPressed: true)]);
      await harness.advance(tester, const Duration(milliseconds: 20));
      expect(harness.buttons.last, (
        button: MouseButton.left,
        isPressed: false,
      ));

      _perform(tester, node, 'Right click');
      await tester.pump();
      expect(harness.buttons.last, (
        button: MouseButton.right,
        isPressed: true,
      ));
      await harness.advance(tester, const Duration(milliseconds: 20));
      handle.dispose();
    });
  });
}

const _a = KeyBinding(action: KeyboardAction.character('a'), label: 'a');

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
        sensorBindings: {_pad: TouchpadBinding()},
      ),
    },
    sensors: const {_pad: TouchpadSensor()},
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
        sensorBindings: {_pad: TouchpadBinding()},
      ),
    },
    sensors: {_pad: TouchpadSensor()},
  );
}
