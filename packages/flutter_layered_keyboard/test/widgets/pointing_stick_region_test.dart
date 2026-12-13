import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/src/controller/keyboard_runtime.dart';
import 'package:flutter_layered_keyboard/src/gestures/sensor_engines/pointing_stick_engine.dart';
import 'package:flutter_test/flutter_test.dart';

import '../devices/fake_device_output.dart';
import 'keyboard_harness.dart';
import 'region_harness.dart';

const _pad = 'pad';
const _middleKey = 'middle';
const _a = KeyBinding(action: KeyboardAction.character('a'), label: 'a');
const _middleBinding = KeyBinding(
  action: KeyboardAction.mouseButton(MouseButton.middle),
  label: 'M',
);

const _layout = KeyboardLayout(
  'regions',
  RowNode([LayoutChild.flex(RegionSlot(_pad), 1)]),
);

const _layoutWithMiddle = KeyboardLayout(
  'regions',
  RowNode([
    LayoutChild.flex(RegionSlot(_pad), 1),
    LayoutChild.flex(KeySlot(KeyId(_middleKey)), 1),
  ]),
);

const _mouseRegion = Control(PointingStickSensor(), MotionBinding.mouse());

const _overlayKey = ValueKey('pointing-stick-overlay');

/// A pumped pointing stick with its devices and recorded events.
class _StickHarness {
  _StickHarness({required this.keyboard, required this.devices});

  final RegionHarness keyboard;
  final FakeDeviceOutput? devices;

  LayeredKeyboardController get controller => keyboard.controller;

  PointingStickEngine get engine =>
      KeyboardRuntime.of(controller).sensorEngines.engineFor(_pad)!
          as PointingStickEngine;

  List<({double dx, double dy})> get motions => devices!.mouseMoves;

  List<({double vertical, double horizontal})> get wheels =>
      devices!.mouseScrolls;

  List<({MouseButton button, bool isPressed})> get buttons =>
      devices!.mouseButtonEvents;

  List<({PhysicalKeyboardKey key, bool isPressed})> get keys =>
      devices!.keyEvents;

  /// Advances the test clock by [duration], running the ticker.
  Future<void> advance(WidgetTester tester, Duration duration) async {
    await tester.pump(duration);
  }
}

Future<_StickHarness> _pump(
  WidgetTester tester, {
  Control region = const Control(
    PointingStickSensor(),
    DirectionBinding.arrows(),
  ),
  bool withDevices = false,
  bool hasHorizontalWheel = true,
  KeyboardFeedback feedback = KeyboardFeedback.none,
  KeyboardKeymap? keymap,
  KeyboardLayout layout = _layout,
  Map<KeyId, KeyBinding> bindings = const {},
  KeyboardOutput? output,
  double width = 400,
}) async {
  final devices = withDevices
      ? FakeDeviceOutput(
          mouseButtons: 3,
          hasHorizontalWheel: hasHorizontalWheel,
        )
      : null;
  if (devices != null) addTearDown(devices.dispose);
  final keyboard = keymap != null
      ? await pumpRegionKeymap(
          tester,
          keymap,
          deviceOutput: devices,
          output: output,
          feedback: feedback,
          width: width,
        )
      : await pumpRegionKeyboard(
          tester,
          layout: layout,
          controls: {_pad: region},
          bindings: bindings,
          deviceOutput: devices,
          output: output,
          feedback: feedback,
          width: width,
        );
  return _StickHarness(keyboard: keyboard, devices: devices);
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

void main() {
  group('pointing stick arrows', () {
    testWidgets('picks the 4-way sector of the offset', (tester) async {
      final harness = await _pump(tester);
      final centre = regionCenter(tester, _pad);

      final gesture = await _down(tester, centre);
      await gesture.moveTo(centre + const Offset(40, 0));
      await tester.pump();
      await gesture.moveTo(centre + const Offset(0, -40));
      await tester.pump();
      await gesture.moveTo(centre + const Offset(-40, 0));
      await tester.pump();
      await gesture.moveTo(centre + const Offset(0, 40));
      await tester.pump();

      expect(harness.keyboard.tappedActionsAfter(0), [
        const KeyboardAction.arrowRight(),
        const KeyboardAction.arrowUp(),
        const KeyboardAction.arrowLeft(),
        const KeyboardAction.arrowDown(),
      ]);

      await gesture.up();
      await tester.pump();
    });

    testWidgets('8-way sends both arrows of a diagonal', (tester) async {
      final harness = await _pump(
        tester,
        region: const Control(
          PointingStickSensor(directions: 8),
          DirectionBinding.arrows(),
        ),
      );
      final centre = regionCenter(tester, _pad);

      final gesture = await _down(tester, centre);
      await gesture.moveTo(centre + const Offset(40, -40));
      await tester.pump();

      expect(
        harness.keyboard.tappedActionsAfter(0),
        unorderedEquals([
          const KeyboardAction.arrowUp(),
          const KeyboardAction.arrowRight(),
        ]),
      );

      await gesture.up();
      await tester.pump();
    });

    testWidgets('repeats faster the further the finger is', (tester) async {
      final harness = await _pump(
        tester,
        region: const Control(
          PointingStickSensor(
            slowRepeatInterval: Duration(milliseconds: 1000),
            fastRepeatInterval: Duration(milliseconds: 100),
            slowRepeatDistance: 0,
            fastRepeatDistance: 100,
          ),
          DirectionBinding.arrows(),
        ),
      );
      final centre = regionCenter(tester, _pad);

      final gesture = await _down(tester, centre);
      // 50 px is half way, so the interval is 550 ms.
      await gesture.moveBy(const Offset(50, 0));
      await tester.pump();
      expect(harness.keyboard.tappedActionsAfter(0), [
        const KeyboardAction.arrowRight(),
      ]);

      await tester.pump(const Duration(milliseconds: 500));
      expect(harness.keyboard.repeatedActionsAfter(0), isEmpty);
      await tester.pump(const Duration(milliseconds: 60));
      expect(harness.keyboard.repeatedActionsAfter(0), [
        const KeyboardAction.arrowRight(),
      ]);

      // Switching sector at 100 px restarts the repeat at 100 ms.
      final mark = harness.keyboard.keyEvents.length;
      await gesture.moveBy(const Offset(0, -100));
      await tester.pump();
      expect(harness.keyboard.tappedActionsAfter(mark), [
        const KeyboardAction.arrowUp(),
      ]);
      await tester.pump(const Duration(milliseconds: 110));
      expect(harness.keyboard.repeatedActionsAfter(mark), [
        const KeyboardAction.arrowUp(),
      ]);

      await gesture.up();
      await tester.pump();
    });

    testWidgets('a quick push does not sit out the slowest wait', (
      tester,
    ) async {
      final harness = await _pump(tester);
      final gesture = await _down(tester, regionCenter(tester, _pad));

      // The finger has barely left the middle when the direction starts, which
      // is when the wait for the next arrow is the longest.
      Duration time(int ms) => Duration(milliseconds: ms);
      await gesture.moveBy(const Offset(5, 0), timeStamp: time(8));
      expect(harness.keyboard.tappedActionsAfter(0), [
        const KeyboardAction.arrowRight(),
      ]);
      for (var step = 1; step <= 6; step++) {
        await tester.pump(time(8));
        await gesture.moveBy(
          const Offset(10, 0),
          timeStamp: time(8 + step * 8),
        );
      }
      await tester.pump(time(40));
      expect(harness.keyboard.repeatedActionsAfter(0), [
        const KeyboardAction.arrowRight(),
        const KeyboardAction.arrowRight(),
      ]);

      await gesture.up();
      await tester.pump(const Duration(seconds: 1));
      expect(harness.keyboard.repeatedActionsAfter(0), hasLength(2));
    });

    testWidgets('a flick without a reported move still presses its arrow', (
      tester,
    ) async {
      final harness = await _pump(tester);
      final centre = regionCenter(tester, _pad);
      final pointer = TestPointer(7);
      await tester.sendEventToBinding(pointer.down(centre));
      await tester.sendEventToBinding(
        PointerUpEvent(pointer: 7, position: centre + const Offset(-30, 0)),
      );
      await tester.pump(const Duration(seconds: 1));
      expect(harness.keyboard.tappedActionsAfter(0), [
        const KeyboardAction.arrowLeft(),
      ]);
      expect(harness.keyboard.repeatedActionsAfter(0), isEmpty);
    });

    testWidgets('distances are unscaled across keyboard widths', (
      tester,
    ) async {
      Future<int> repeatsAt(double width) async {
        final harness = await _pump(
          tester,
          width: width,
          region: const Control(
            PointingStickSensor(
              slowRepeatDistance: 0,
              fastRepeatDistance: 100,
              slowRepeatInterval: Duration(seconds: 1),
              fastRepeatInterval: Duration(milliseconds: 100),
            ),
            DirectionBinding.arrows(),
          ),
        );
        final centre = regionCenter(tester, _pad);
        final gesture = await _down(tester, centre);
        await gesture.moveBy(const Offset(50, 0));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 600));
        final repeats = harness.keyboard.repeatedActionsAfter(0).length;
        await gesture.up();
        await tester.pump();
        return repeats;
      }

      // 50 px is 550 ms at any width. With the distance scaled by the
      // keyboard's 1.4 factor at 800 px it would be 678 ms and not repeat.
      expect(await repeatsAt(400), 1);
      expect(await repeatsAt(800), 1);
    });

    testWidgets('stays quiet inside the dead zone', (tester) async {
      final harness = await _pump(tester);
      final centre = regionCenter(tester, _pad);

      final gesture = await _down(tester, centre);
      await gesture.moveBy(const Offset(2, 0));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      expect(harness.keyboard.tappedActionsAfter(0), isEmpty);
      expect(harness.keyboard.repeatedActionsAfter(0), isEmpty);

      await gesture.up();
      await tester.pump();
    });

    testWidgets('dims while held and releases the dim on removal', (
      tester,
    ) async {
      final harness = await _pump(tester);
      final centre = regionCenter(tester, _pad);

      final gesture = await _down(tester, centre);
      expect(KeyboardRuntime.of(harness.controller).shouldDim, isTrue);

      await gesture.moveBy(const Offset(40, 0));
      await tester.pump();
      expect(harness.keyboard.tappedActionsAfter(0), [
        const KeyboardAction.arrowRight(),
      ]);

      harness.controller.switchLayer('plain');
      await tester.pumpAndSettle();
      expect(regionBox(_pad), findsNothing);
      expect(KeyboardRuntime.of(harness.controller).shouldDim, isFalse);

      final repeats = harness.keyboard.repeatedActionsAfter(0).length;
      await tester.pump(const Duration(seconds: 2));
      expect(
        harness.keyboard.repeatedActionsAfter(0),
        hasLength(repeats),
        reason: 'the repeat timer stops with the region',
      );

      expect(harness.engine.hasContacts, isTrue);
      await gesture.up();
      await tester.pumpAndSettle();
      expect(
        KeyboardRuntime.of(
          harness.controller,
        ).sensorEngines.engineFor(_pad)!.isSequenceActive,
        isFalse,
      );
      expect(KeyboardRuntime.of(harness.controller).shouldDim, isFalse);
    });

    testWidgets('releases the dim when the keyboard is disposed', (
      tester,
    ) async {
      final controller = LayeredKeyboardController(
        keymap: layeredSensorKeymap(
          _layout,
          const {_pad: PointingStickSensor()},
          [
            sensorLayer('default', const {_pad: DirectionBinding.arrows()}),
          ],
        ),
      );
      addTearDown(controller.dispose);
      await pumpHosted(
        tester,
        LayeredKeyboard(
          controller: controller,
          theme: KeyboardThemes.materialLight,
          feedback: KeyboardFeedback.none,
        ),
      );

      final gesture = await _down(tester, regionCenter(tester, _pad));
      expect(KeyboardRuntime.of(controller).shouldDim, isTrue);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      expect(KeyboardRuntime.of(controller).shouldDim, isFalse);
      expect(
        KeyboardRuntime.of(
              controller,
            ).sensorEngines.engineFor(_pad)?.hasContacts ??
            false,
        isFalse,
      );

      await gesture.up();
      await tester.pumpAndSettle();
      expect(
        KeyboardRuntime.of(
              controller,
            ).sensorEngines.engineFor(_pad)?.hasContacts ??
            false,
        isFalse,
      );
    });

    testWidgets('shows its arrow pad while held and removes it after', (
      tester,
    ) async {
      await _pump(tester);
      final centre = regionCenter(tester, _pad);

      final gesture = await _down(tester, centre);
      expect(find.byKey(_overlayKey), findsOneWidget);

      await gesture.moveBy(const Offset(40, 20));
      await tester.pump();
      expect(find.byKey(_overlayKey), findsOneWidget);

      await gesture.up();
      await tester.pump();
      expect(find.byKey(_overlayKey), findsNothing);
    });

    testWidgets('reports through KeyboardFeedback with the arrow binding', (
      tester,
    ) async {
      final feedback = RecordingFeedback();
      await _pump(tester, feedback: feedback);
      final centre = regionCenter(tester, _pad);

      final gesture = await _down(tester, centre);
      await gesture.moveBy(const Offset(40, 0));
      await tester.pump();

      expect(feedback.types, contains(KeyboardFeedbackType.press));
      expect(feedback.keys.last!.action, const KeyboardAction.arrowRight());

      await gesture.up();
      await tester.pump();
    });

    testWidgets('offers screen reader actions for its directions', (
      tester,
    ) async {
      final harness = await _pump(
        tester,
        region: const Control(
          PointingStickSensor(semanticLabel: 'Stick'),
          DirectionBinding.arrows(),
        ),
      );
      final handle = tester.ensureSemantics();
      final semantics = find.descendant(
        of: regionBox(_pad),
        matching: find.byType(Semantics),
      );
      final node = tester.getSemantics(semantics);
      final data = node.getSemanticsData();
      final actionIds = data.customSemanticsActionIds ?? const <int>[];
      final labels = actionIds
          .map(CustomSemanticsAction.getAction)
          .map((action) => action?.label)
          .toSet();

      expect(data.label, 'Stick');
      expect(labels, containsAll(['Up', 'Down', 'Left', 'Right']));
      expect(data.hasAction(SemanticsAction.focus), isFalse);

      final upId = actionIds.firstWhere(
        (id) => CustomSemanticsAction.getAction(id)?.label == 'Up',
      );
      tester.binding.renderViews.first.owner!.semanticsOwner!.performAction(
        node.id,
        SemanticsAction.customAction,
        upId,
      );
      await tester.pump();
      expect(harness.keyboard.tappedActionsAfter(0), [
        const KeyboardAction.arrowUp(),
      ]);

      handle.dispose();
    });

    testWidgets('a finger that starts on the stick types no key below it', (
      tester,
    ) async {
      final harness = await _pump(
        tester,
        layout: const KeyboardLayout(
          'overlap',
          CanvasNode(
            width: 2,
            height: 1,
            children: [
              PlacedChild(KeySlot(KeyId('a')), x: 0, y: 0, width: 1, height: 1),
              PlacedChild(RegionSlot(_pad), x: 0, y: 0, width: 1, height: 1),
            ],
          ),
        ),
        bindings: const {KeyId('a'): _a},
      );
      final centre = regionCenter(tester, _pad);

      final gesture = await _down(tester, centre);
      await gesture.moveBy(const Offset(40, 0));
      await tester.pump();
      await gesture.up();
      await tester.pump();

      expect(harness.keyboard.tappedActionsAfter(0), [
        const KeyboardAction.arrowRight(),
      ]);
    });

    testWidgets('hold holds the arrow keys in device output', (tester) async {
      final harness = await _pump(
        tester,
        withDevices: true,
        region: const Control(
          PointingStickSensor(),
          DirectionBinding.arrows(repeat: DirectionRepeat.hold),
        ),
      );
      final centre = regionCenter(tester, _pad);

      final gesture = await _down(tester, centre);
      await gesture.moveTo(centre + const Offset(40, 0));
      await tester.pump();
      expect(harness.devices!.heldKeys, [PhysicalKeyboardKey.arrowRight]);

      await gesture.moveTo(centre + const Offset(0, -40));
      await tester.pump();
      expect(harness.devices!.heldKeys, [PhysicalKeyboardKey.arrowUp]);

      await gesture.moveTo(centre + const Offset(1, 0));
      await tester.pump();
      expect(harness.devices!.heldKeys, isEmpty);

      await gesture.up();
      await tester.pump();
    });

    testWidgets('hold repeats as text in text output', (tester) async {
      final harness = await _pump(
        tester,
        withDevices: true,
        output: KeyboardOutput.textInput,
        region: const Control(
          PointingStickSensor(),
          DirectionBinding.arrows(repeat: DirectionRepeat.hold),
        ),
      );
      final centre = regionCenter(tester, _pad);

      final gesture = await _down(tester, centre);
      await gesture.moveTo(centre + const Offset(40, 0));
      await tester.pump();
      expect(harness.keyboard.tappedActionsAfter(0), [
        const KeyboardAction.arrowRight(),
      ]);

      await tester.pump(const Duration(seconds: 1));
      expect(harness.keyboard.repeatedActionsAfter(0), isNotEmpty);

      await gesture.up();
      await tester.pump();
    });

    testWidgets('pulsed taps the emulated keyboard again on every repeat', (
      tester,
    ) async {
      final harness = await _pump(
        tester,
        withDevices: true,
        region: const Control(
          PointingStickSensor(
            slowRepeatDistance: 0,
            fastRepeatDistance: 100,
            slowRepeatInterval: Duration(milliseconds: 100),
            fastRepeatInterval: Duration(milliseconds: 10),
          ),
          DirectionBinding.arrows(repeat: DirectionRepeat.pulsed),
        ),
      );
      final centre = regionCenter(tester, _pad);

      final gesture = await _down(tester, centre);
      await gesture.moveBy(const Offset(50, 0));
      await tester.pump();
      expect(harness.keys.map((event) => event.isPressed), [true]);

      await harness.advance(tester, const Duration(milliseconds: 10));
      expect(harness.keys.map((event) => event.isPressed), [true, false]);

      // The repeat at 55 ms taps the device again.
      await harness.advance(tester, const Duration(milliseconds: 45));
      expect(harness.keys.map((event) => event.isPressed), [true, false, true]);

      await gesture.up();
      await tester.pump();
      // Lets the short device press-release timers finish.
      await tester.pump(const Duration(milliseconds: 50));
    });
  });

  group('pointing stick mouse output', () {
    testWidgets('motion follows the curve over fake time and is 2D', (
      tester,
    ) async {
      final harness = await _pump(
        tester,
        withDevices: true,
        region: _mouseRegion,
      );
      final centre = regionCenter(tester, _pad);

      final gesture = await _down(tester, centre);
      await gesture.moveTo(centre + const Offset(3, 4));
      await tester.pump();
      await harness.advance(tester, const Duration(milliseconds: 8));

      // 5 px is on the plateau, 60 px/s, towards (0.6, 0.8).
      expect(harness.motions, hasLength(1));
      expect(harness.motions.last.dx, closeTo(60 * 0.6 * 0.008, 1e-9));
      expect(harness.motions.last.dy, closeTo(60 * 0.8 * 0.008, 1e-9));

      // 50 px is past the ramp, at the 1500 px/s cap.
      await gesture.moveTo(centre + const Offset(30, 40));
      await tester.pump();
      await harness.advance(tester, const Duration(milliseconds: 8));
      expect(harness.motions, hasLength(2));
      expect(harness.motions.last.dx, closeTo(1500 * 0.6 * 0.008, 1e-9));
      expect(harness.motions.last.dy, closeTo(1500 * 0.8 * 0.008, 1e-9));

      await gesture.up();
      await tester.pump();
    });

    testWidgets('no motion inside the dead zone', (tester) async {
      final harness = await _pump(
        tester,
        withDevices: true,
        region: _mouseRegion,
      );
      final centre = regionCenter(tester, _pad);

      final gesture = await _down(tester, centre);
      await gesture.moveTo(centre + const Offset(1, 0));
      await tester.pump();
      await harness.advance(tester, const Duration(milliseconds: 100));

      expect(harness.motions, isEmpty);

      await gesture.up();
      await tester.pump();
    });

    testWidgets('motion stops on lift', (tester) async {
      final harness = await _pump(
        tester,
        withDevices: true,
        region: _mouseRegion,
      );
      final centre = regionCenter(tester, _pad);

      final gesture = await _down(tester, centre);
      await gesture.moveTo(centre + const Offset(20, 0));
      await tester.pump();
      await harness.advance(tester, const Duration(milliseconds: 8));
      expect(harness.motions, hasLength(1));

      await gesture.up();
      await tester.pump();
      await harness.advance(tester, const Duration(milliseconds: 100));
      expect(harness.motions, hasLength(1));
    });

    testWidgets('negative inertia boosts a rising force', (tester) async {
      Future<List<({double dx, double dy})>> run({
        required double inertia,
      }) async {
        final harness = await _pump(
          tester,
          withDevices: true,
          region: Control(
            PointingStickSensor(negativeInertia: inertia),
            const MotionBinding.mouse(),
          ),
        );
        final centre = regionCenter(tester, _pad);
        final gesture = await _down(tester, centre);
        await gesture.moveTo(centre + const Offset(20, 0));
        await tester.pump();
        await harness.advance(tester, const Duration(milliseconds: 8));
        await gesture.moveTo(centre + const Offset(30, 0));
        await tester.pump();
        await harness.advance(tester, const Duration(milliseconds: 8));
        final motions = harness.motions;
        await gesture.up();
        await tester.pump();
        return motions;
      }

      final plain = await run(inertia: 0);
      final crisp = await run(inertia: 0.02);
      expect(crisp, hasLength(2));
      expect(crisp.last.dx, greaterThan(plain.last.dx));
    });

    testWidgets('press-to-select clicks on a short tap', (tester) async {
      final harness = await _pump(
        tester,
        withDevices: true,
        region: const Control(
          PointingStickSensor(pressKey: pressId),
          MotionBinding.mouse(),
          KeyboardAction.mouseButton(MouseButton.left),
        ),
      );
      final centre = regionCenter(tester, _pad);

      final gesture = await _down(tester, centre);
      await gesture.up();
      await tester.pump();
      expect(harness.buttons, [(button: MouseButton.left, isPressed: true)]);

      await harness.advance(tester, harness.controller.minimumTapDuration);
      expect(harness.buttons, [
        (button: MouseButton.left, isPressed: true),
        (button: MouseButton.left, isPressed: false),
      ]);
    });

    testWidgets('no press-to-select click past the dead zone or after 200 ms', (
      tester,
    ) async {
      final harness = await _pump(
        tester,
        withDevices: true,
        region: const Control(
          PointingStickSensor(pressKey: pressId),
          MotionBinding.mouse(),
          KeyboardAction.mouseButton(MouseButton.left),
        ),
      );
      final centre = regionCenter(tester, _pad);

      final moved = await _down(tester, centre);
      await moved.moveTo(centre + const Offset(5, 0));
      await tester.pump();
      await moved.up();
      await tester.pump();
      expect(harness.buttons, isEmpty);

      // Test gestures carry no timestamp, so the held press sends its
      // events with the times a real finger would.
      await tester.sendEventToBinding(
        PointerDownEvent(
          pointer: 7,
          position: centre,
          viewId: tester.view.viewId,
        ),
      );
      await tester.pump();
      await harness.advance(tester, const Duration(milliseconds: 250));
      await tester.sendEventToBinding(
        PointerUpEvent(
          pointer: 7,
          position: centre,
          viewId: tester.view.viewId,
          timeStamp: const Duration(milliseconds: 250),
        ),
      );
      await tester.pump();
      expect(harness.buttons, isEmpty);
    });

    testWidgets('mouse output neither dims nor draws the arrow pad', (
      tester,
    ) async {
      final harness = await _pump(
        tester,
        withDevices: true,
        region: _mouseRegion,
      );
      final centre = regionCenter(tester, _pad);

      final gesture = await _down(tester, centre);
      expect(KeyboardRuntime.of(harness.controller).shouldDim, isFalse);
      expect(find.byKey(_overlayKey), findsNothing);

      await gesture.up();
      await tester.pump();
      expect(KeyboardRuntime.of(harness.controller).shouldDim, isFalse);
    });

    testWidgets('middle click on release without motion', (tester) async {
      final harness = await _pump(
        tester,
        withDevices: true,
        region: _mouseRegion,
        layout: _layoutWithMiddle,
        bindings: const {KeyId(_middleKey): _middleBinding},
      );
      final middle = await _down(tester, tester.getCenter(find.text('M')));
      expect(harness.buttons, isEmpty);

      await middle.up();
      await tester.pump();
      expect(harness.buttons, [(button: MouseButton.middle, isPressed: true)]);

      await harness.advance(tester, harness.controller.minimumTapDuration);
      expect(harness.buttons, [
        (button: MouseButton.middle, isPressed: true),
        (button: MouseButton.middle, isPressed: false),
      ]);
    });

    testWidgets('middle held and stick motion scrolls without a middle press', (
      tester,
    ) async {
      final harness = await _pump(
        tester,
        withDevices: true,
        region: _mouseRegion,
        layout: _layoutWithMiddle,
        bindings: const {KeyId(_middleKey): _middleBinding},
      );
      final middle = await _down(tester, tester.getCenter(find.text('M')));
      final stick = await _down(tester, regionCenter(tester, _pad), pointer: 2);
      await stick.moveBy(const Offset(20, 0));
      await tester.pump();
      await harness.advance(tester, const Duration(milliseconds: 8));

      expect(harness.buttons, isEmpty);
      expect(harness.motions, isEmpty);
      expect(harness.wheels, isNotEmpty);
      expect(harness.wheels.last.horizontal, greaterThan(0));
      expect(harness.wheels.last.vertical, 0);

      await stick.up();
      await tester.pump();
      await middle.up();
      await tester.pump();
      expect(harness.buttons, isEmpty, reason: 'no click after scrolling');
    });

    testWidgets('an arrows stick does not hide one that scrolls', (
      tester,
    ) async {
      final harness = await _pump(
        tester,
        withDevices: true,
        keymap: const KeyboardKeymap(
          name: 'two sticks',
          defaultLayerName: 'default',
          layouts: {
            'regions': KeyboardLayout(
              'regions',
              RowNode([
                LayoutChild.flex(RegionSlot('arrows'), 1),
                LayoutChild.flex(RegionSlot(_pad), 1),
                LayoutChild.flex(KeySlot(KeyId(_middleKey)), 1),
              ]),
            ),
          },
          layers: {
            'default': KeyboardLayer(
              name: 'default',
              layoutId: 'regions',
              bindings: {KeyId(_middleKey): _middleBinding},
              sensorBindings: {
                'arrows': DirectionBinding.arrows(),
                _pad: MotionBinding.mouse(),
              },
            ),
          },
          sensors: {
            'arrows': PointingStickSensor(),
            _pad: PointingStickSensor(),
          },
        ),
      );
      final middle = await _down(tester, tester.getCenter(find.text('M')));
      final stick = await _down(tester, regionCenter(tester, _pad), pointer: 2);
      await stick.moveBy(const Offset(0, -20));
      await tester.pump();
      await harness.advance(tester, const Duration(milliseconds: 8));

      expect(harness.buttons, isEmpty);
      expect(harness.wheels, isNotEmpty);

      await stick.up();
      await middle.up();
      await tester.pump();
    });

    testWidgets('horizontal scrolling needs a horizontal wheel', (
      tester,
    ) async {
      final harness = await _pump(
        tester,
        withDevices: true,
        region: _mouseRegion,
        hasHorizontalWheel: false,
        layout: _layoutWithMiddle,
        bindings: const {KeyId(_middleKey): _middleBinding},
      );
      final middle = await _down(tester, tester.getCenter(find.text('M')));
      final stick = await _down(tester, regionCenter(tester, _pad), pointer: 2);
      await stick.moveBy(const Offset(20, 0));
      await tester.pump();
      await harness.advance(tester, const Duration(milliseconds: 8));

      expect(harness.wheels, isEmpty);

      await stick.up();
      await tester.pump();
      await middle.up();
      await tester.pump();
    });

    testWidgets('byHost sends the middle button straight through', (
      tester,
    ) async {
      final harness = await _pump(
        tester,
        withDevices: true,
        region: const Control(
          PointingStickSensor(middleButton: MiddleButtonScrolling.byHost),
          MotionBinding.mouse(),
        ),
        layout: _layoutWithMiddle,
        bindings: const {KeyId(_middleKey): _middleBinding},
      );
      final middle = await _down(tester, tester.getCenter(find.text('M')));
      expect(harness.buttons, [(button: MouseButton.middle, isPressed: true)]);

      await middle.up();
      await tester.pump();
      expect(harness.buttons, [
        (button: MouseButton.middle, isPressed: true),
        (button: MouseButton.middle, isPressed: false),
      ]);
    });

    testWidgets(
      'a middle press still clicks when the layer changes before its release',
      (tester) async {
        final harness = await _pump(
          tester,
          withDevices: true,
          region: _mouseRegion,
          layout: _layoutWithMiddle,
          bindings: const {KeyId(_middleKey): _middleBinding},
        );
        final middle = await _down(tester, tester.getCenter(find.text('M')));
        harness.controller.switchLayer('plain');
        await tester.pumpAndSettle();
        expect(harness.buttons, isEmpty);
        await middle.up();
        await tester.pump();
        await harness.advance(tester, const Duration(milliseconds: 50));

        expect(harness.buttons, const [
          (button: MouseButton.middle, isPressed: true),
          (button: MouseButton.middle, isPressed: false),
        ]);
        expect(harness.devices!.heldMouseButtons, isEmpty);
      },
    );

    testWidgets('releaseAll stops motion', (tester) async {
      final harness = await _pump(
        tester,
        withDevices: true,
        region: _mouseRegion,
      );
      final centre = regionCenter(tester, _pad);

      final gesture = await _down(tester, centre);
      await gesture.moveTo(centre + const Offset(20, 0));
      await tester.pump();
      await harness.advance(tester, const Duration(milliseconds: 8));
      expect(harness.motions, hasLength(1));

      KeyboardRuntime.of(harness.controller).releaseAllDevices();
      await harness.advance(tester, const Duration(milliseconds: 100));
      expect(harness.motions, hasLength(1));

      await gesture.up();
      await tester.pump();
    });

    testWidgets('releaseAll releases a pending middle click', (tester) async {
      final harness = await _pump(
        tester,
        withDevices: true,
        region: _mouseRegion,
        layout: _layoutWithMiddle,
        bindings: const {KeyId(_middleKey): _middleBinding},
      );
      final middle = await _down(tester, tester.getCenter(find.text('M')));
      await middle.up();
      await tester.pump();
      expect(harness.buttons, [(button: MouseButton.middle, isPressed: true)]);

      KeyboardRuntime.of(harness.controller).releaseAllDevices();
      expect(harness.buttons, [
        (button: MouseButton.middle, isPressed: true),
        (button: MouseButton.middle, isPressed: false),
      ]);
    });

    testWidgets('dispose stops motion and releases what was held', (
      tester,
    ) async {
      final harness = await _pump(
        tester,
        withDevices: true,
        region: _mouseRegion,
      );
      final centre = regionCenter(tester, _pad);

      final gesture = await _down(tester, centre);
      await gesture.moveTo(centre + const Offset(20, 0));
      await tester.pump();
      await harness.advance(tester, const Duration(milliseconds: 8));
      expect(harness.motions, hasLength(1));

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      expect(harness.devices!.heldMouseButtons, isEmpty);

      await harness.advance(tester, const Duration(milliseconds: 100));
      expect(harness.motions, hasLength(1));
      await gesture.up();
    });
  });

  group('pointing stick layer changes', () {
    testWidgets('a held arrow stays until the lift', (tester) async {
      final harness = await _pump(
        tester,
        withDevices: true,
        region: const Control(
          PointingStickSensor(),
          DirectionBinding.arrows(repeat: DirectionRepeat.hold),
        ),
      );
      final centre = regionCenter(tester, _pad);
      final gesture = await _down(tester, centre);
      await gesture.moveTo(centre + const Offset(40, 0));
      await tester.pump();
      final engine = harness.engine;
      expect(harness.devices!.heldKeys, [PhysicalKeyboardKey.arrowRight]);

      harness.controller.switchLayer('plain');
      await tester.pumpAndSettle();
      expect(
        KeyboardRuntime.of(harness.controller).sensorEngines.engineFor(_pad),
        same(engine),
      );
      expect(harness.devices!.heldKeys, [PhysicalKeyboardKey.arrowRight]);

      await gesture.up();
      await tester.pumpAndSettle();
      expect(harness.devices!.heldKeys, isEmpty);
      expect(
        KeyboardRuntime.of(
          harness.controller,
        ).sensorEngines.engineFor(_pad)!.isSequenceActive,
        isFalse,
      );
    });

    testWidgets('the next touch moves the mouse on a layer that binds it', (
      tester,
    ) async {
      final keymap = layeredSensorKeymap(
        _layout,
        const {_pad: PointingStickSensor()},
        [
          sensorLayer('base', const {
            _pad: DirectionBinding.arrows(repeat: DirectionRepeat.hold),
          }),
          sensorLayer('other', const {_pad: MotionBinding.mouse()}),
        ],
      );
      final harness = await _pump(tester, keymap: keymap, withDevices: true);
      final centre = regionCenter(tester, _pad);
      var gesture = await _down(tester, centre);
      await gesture.moveTo(centre + const Offset(40, 0));
      await tester.pump();

      harness.controller.switchLayer('other');
      await tester.pumpAndSettle();
      expect(harness.devices!.heldKeys, [PhysicalKeyboardKey.arrowRight]);
      await gesture.up();
      await tester.pumpAndSettle();
      expect(harness.devices!.heldKeys, isEmpty);

      gesture = await _down(tester, centre);
      await gesture.moveTo(centre + const Offset(20, 0));
      await tester.pump();
      await harness.advance(tester, const Duration(milliseconds: 8));
      expect(harness.motions, isNotEmpty);
      await gesture.up();
      await tester.pumpAndSettle();
    });
  });
}
