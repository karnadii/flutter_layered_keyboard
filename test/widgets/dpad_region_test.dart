import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/src/gestures/region_direction.dart';
import 'package:flutter_test/flutter_test.dart';

import '../devices/device_harness.dart';
import 'region_harness.dart';

const _pad = 'pad';

const _layout = KeyboardLayout(
  'regions',
  RowNode([LayoutChild.flex(RegionSlot(_pad), 1)]),
);

const _fastRepeat = KeyboardRepeatConfig(
  initialDelay: Duration(milliseconds: 100),
  startInterval: Duration(milliseconds: 50),
  intervalStep: Duration.zero,
  rampTicks: 0,
  minInterval: Duration(milliseconds: 50),
);

Future<RegionHarness> _pump(
  WidgetTester tester, {
  Control region = const Control(DPadSensor(), DirectionBinding.arrows()),
  KeyboardRepeatConfig repeatConfig = const KeyboardRepeatConfig(),
  bool enableFocusNavigation = false,
  EmulatedDevices? devices,
  KeyboardOutput? output,
}) => pumpRegionKeyboard(
  tester,
  layout: _layout,
  controls: {_pad: region},
  repeatConfig: repeatConfig,
  enableFocusNavigation: enableFocusNavigation,
  devices: devices,
  output: output,
);

void main() {
  group('D-pad region', () {
    testWidgets('each sector types its arrow', (tester) async {
      final harness = await _pump(tester);
      final centre = regionCenter(tester, _pad);

      final gesture = await tester.startGesture(centre + const Offset(20, 0));
      await tester.pump();
      await gesture.moveTo(centre + const Offset(0, -20));
      await tester.pump();
      await gesture.moveTo(centre + const Offset(-20, 0));
      await tester.pump();
      await gesture.moveTo(centre + const Offset(0, 20));
      await tester.pump();

      expect(harness.tappedActionsAfter(0), [
        const KeyboardAction.arrowRight(),
        const KeyboardAction.arrowUp(),
        const KeyboardAction.arrowLeft(),
        const KeyboardAction.arrowDown(),
      ]);

      await gesture.up();
      await tester.pump();
    });

    testWidgets('repeats with the keymap timing and switches at once', (
      tester,
    ) async {
      final harness = await _pump(tester, repeatConfig: _fastRepeat);
      final centre = regionCenter(tester, _pad);

      final gesture = await tester.startGesture(centre + const Offset(20, 0));
      await tester.pump();
      expect(harness.tappedActionsAfter(0), [
        const KeyboardAction.arrowRight(),
      ]);

      await tester.pump(const Duration(milliseconds: 90));
      expect(harness.repeatedActionsAfter(0), isEmpty);
      await tester.pump(const Duration(milliseconds: 20));
      expect(harness.repeatedActionsAfter(0), [
        const KeyboardAction.arrowRight(),
      ]);
      await tester.pump(const Duration(milliseconds: 50));
      expect(harness.repeatedActionsAfter(0), [
        const KeyboardAction.arrowRight(),
        const KeyboardAction.arrowRight(),
      ]);

      await gesture.moveTo(centre + const Offset(0, -20));
      await tester.pump();
      expect(harness.tappedActionsAfter(0), [
        const KeyboardAction.arrowRight(),
        const KeyboardAction.arrowUp(),
      ]);
      await tester.pump(const Duration(milliseconds: 100));
      expect(
        harness.repeatedActionsAfter(0).last,
        const KeyboardAction.arrowUp(),
      );

      await gesture.up();
      await tester.pump();
    });

    testWidgets('the centre stops repeating', (tester) async {
      final harness = await _pump(
        tester,
        region: const Control(
          DPadSensor(pressKey: pressId),
          DirectionBinding.arrows(),
          KeyboardAction.enter(),
        ),
        repeatConfig: _fastRepeat,
      );
      final centre = regionCenter(tester, _pad);

      final gesture = await tester.startGesture(centre + const Offset(20, 0));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 110));
      expect(harness.repeatedActionsAfter(0), isNotEmpty);

      await gesture.moveTo(centre);
      await tester.pump();
      final repeats = harness.repeatedActionsAfter(0).length;
      await tester.pump(const Duration(milliseconds: 500));
      expect(harness.repeatedActionsAfter(0), hasLength(repeats));

      await gesture.up();
      await tester.pump();
    });

    testWidgets('stops repeating when the region is removed', (tester) async {
      final harness = await _pump(tester, repeatConfig: _fastRepeat);
      final centre = regionCenter(tester, _pad);

      final gesture = await tester.startGesture(centre + const Offset(20, 0));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 110));
      final repeats = harness.repeatedActionsAfter(0).length;
      expect(repeats, greaterThan(0));

      harness.controller.switchLayer('plain');
      await tester.pumpAndSettle();
      final repeatsAfterRemoval = harness.repeatedActionsAfter(0).length;
      await tester.pump(const Duration(milliseconds: 500));
      expect(
        harness.repeatedActionsAfter(0),
        hasLength(repeatsAfterRemoval),
        reason: 'the repeat timer stops with the region',
      );

      await gesture.up();
      await tester.pumpAndSettle();
      expect(harness.engineFor(_pad)!.isSequenceActive, isFalse);
    });

    testWidgets('the centre action fires on release inside it', (tester) async {
      final harness = await _pump(
        tester,
        region: const Control(
          DPadSensor(pressKey: pressId),
          DirectionBinding.arrows(),
          KeyboardAction.enter(),
        ),
      );
      final centre = regionCenter(tester, _pad);

      var gesture = await tester.startGesture(centre);
      await tester.pump();
      expect(harness.tappedActionsAfter(0), isEmpty);
      await gesture.up();
      await tester.pump();
      expect(harness.tappedActionsAfter(0), [const KeyboardAction.enter()]);

      final mark = harness.keyEvents.length;
      gesture = await tester.startGesture(centre);
      await tester.pump();
      await gesture.moveTo(centre + const Offset(20, 0));
      await tester.pump();
      await gesture.up();
      await tester.pump();
      expect(harness.tappedActionsAfter(mark), [
        const KeyboardAction.arrowRight(),
      ], reason: 'releasing outside the centre does not tap it');
    });

    testWidgets('without a centre action the centre types nothing', (
      tester,
    ) async {
      final harness = await _pump(tester);
      final centre = regionCenter(tester, _pad);

      final gesture = await tester.startGesture(centre);
      await tester.pump();
      await gesture.up();
      await tester.pump();

      expect(harness.tappedActionsAfter(0), isEmpty);
    });

    testWidgets('offers screen reader actions for its parts', (tester) async {
      final harness = await _pump(
        tester,
        region: const Control(
          DPadSensor(pressKey: pressId),
          DirectionBinding.arrows(),
          KeyboardAction.enter(),
        ),
        enableFocusNavigation: true,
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
      expect(labels, containsAll(['Up', 'Down', 'Left', 'Right', 'Enter']));
      expect(data.hasAction(SemanticsAction.focus), isFalse);
      expect(
        find.descendant(of: regionBox(_pad), matching: find.byType(Focus)),
        findsNothing,
        reason: 'the keyboard D-pad already moves between keys',
      );

      final upId = actionIds.firstWhere(
        (id) => CustomSemanticsAction.getAction(id)?.label == 'Up',
      );
      tester.binding.renderViews.first.owner!.semanticsOwner!.performAction(
        node.id,
        SemanticsAction.customAction,
        upId,
      );
      await tester.pump();
      expect(harness.tappedActionsAfter(0), [const KeyboardAction.arrowUp()]);

      handle.dispose();
    });
  });

  group('D-pad diagonals and device output', () {
    testWidgets('an 8-way diagonal types two arrows', (tester) async {
      final harness = await _pump(
        tester,
        region: const Control(
          DPadSensor(directions: 8),
          DirectionBinding.arrows(),
        ),
      );
      final centre = regionCenter(tester, _pad);

      final gesture = await tester.startGesture(centre + const Offset(20, -20));
      await tester.pump();

      expect(harness.tappedActionsAfter(0), [
        const KeyboardAction.arrowUp(),
        const KeyboardAction.arrowRight(),
      ]);

      await gesture.up();
      await tester.pump();
    });

    testWidgets('an 8-way diagonal highlights two arrows', (tester) async {
      final harness = await _pump(
        tester,
        region: const Control(
          DPadSensor(directions: 8),
          DirectionBinding.arrows(),
        ),
      );
      final centre = regionCenter(tester, _pad);
      final gesture = await tester.startGesture(centre + const Offset(20, -20));
      await tester.pump();

      final engine = harness.controller.sensorEngines.engineFor(_pad)!;
      expect(engine.visuals.directions, {
        RegionDirection.up,
        RegionDirection.right,
      });

      await gesture.up();
      await tester.pump();
    });

    testWidgets('the hat output presses two cardinals on a diagonal', (
      tester,
    ) async {
      final devices = EmulatedDevices(gamepad: const EmulatedGamepadConfig());
      addTearDown(devices.dispose);
      await _pump(
        tester,
        region: const Control(
          DPadSensor(directions: 8),
          DirectionBinding.hat(),
        ),
        devices: devices,
      );
      final centre = regionCenter(tester, _pad);
      final gesture = await tester.startGesture(centre + const Offset(20, -20));
      await tester.pump();
      expect(devices.gamepad!.state.value.hat, HatSwitchPosition.upRight);

      await gesture.moveTo(centre + const Offset(20, 0));
      await tester.pump();
      expect(devices.gamepad!.state.value.hat, HatSwitchPosition.right);

      await gesture.up();
      await tester.pump();
      expect(devices.gamepad!.state.value.hat, HatSwitchPosition.neutral);
    });

    testWidgets('the arrows are held on the keyboard in device output', (
      tester,
    ) async {
      final devices = EmulatedDevices(gamepad: const EmulatedGamepadConfig());
      addTearDown(devices.dispose);
      await _pump(tester, devices: devices);
      final centre = regionCenter(tester, _pad);
      List<PhysicalKeyboardKey> held() => devices.keyboard.state.value.heldKeys;

      final gesture = await tester.startGesture(centre + const Offset(20, 0));
      await tester.pump();
      expect(held(), [PhysicalKeyboardKey.arrowRight]);

      await gesture.moveTo(centre + const Offset(0, -20));
      await tester.pump();
      expect(held(), [PhysicalKeyboardKey.arrowUp]);

      await gesture.up();
      await tester.pump();
      expect(held(), isEmpty);
    });

    testWidgets('pulsed arrows tap the emulated keyboard on every repeat', (
      tester,
    ) async {
      final devices = EmulatedDevices();
      addTearDown(devices.dispose);
      final events = recordEvents(devices);
      await _pump(
        tester,
        region: const Control(
          DPadSensor(),
          DirectionBinding.arrows(repeat: DirectionRepeat.pulsed),
        ),
        repeatConfig: _fastRepeat,
        devices: devices,
      );
      int presses() => events
          .whereType<EmulatedKeyEvent>()
          .where(
            (event) =>
                event.isPressed && event.key == PhysicalKeyboardKey.arrowRight,
          )
          .length;
      final centre = regionCenter(tester, _pad);

      final gesture = await tester.startGesture(centre + const Offset(20, 0));
      await tester.pump();
      expect(presses(), 1);

      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 50));
      expect(presses(), 3);

      await gesture.up();
      await tester.pump(const Duration(milliseconds: 100));
      expect(devices.keyboard.state.value.heldKeys, isEmpty);
    });

    testWidgets('both outputs hold the arrow and still type it', (
      tester,
    ) async {
      final devices = EmulatedDevices();
      addTearDown(devices.dispose);
      final harness = await _pump(
        tester,
        repeatConfig: _fastRepeat,
        devices: devices,
        output: KeyboardOutput.both,
      );
      final centre = regionCenter(tester, _pad);

      final gesture = await tester.startGesture(centre + const Offset(20, 0));
      await tester.pump();
      expect(devices.keyboard.state.value.heldKeys, [
        PhysicalKeyboardKey.arrowRight,
      ]);
      expect(harness.tappedActionsAfter(0), [
        const KeyboardAction.arrowRight(),
      ]);

      await tester.pump(const Duration(milliseconds: 100));
      expect(
        harness.keyEvents.where(
          (event) => event.type == LayeredKeyboardEventType.keyRepeat,
        ),
        isNotEmpty,
      );

      await gesture.up();
      await tester.pump();
      expect(devices.keyboard.state.value.heldKeys, isEmpty);
    });

    testWidgets('the centre action reaches the emulated keyboard', (
      tester,
    ) async {
      final devices = EmulatedDevices();
      addTearDown(devices.dispose);
      final events = recordEvents(devices);
      await _pump(
        tester,
        region: const Control(
          DPadSensor(pressKey: pressId),
          DirectionBinding.arrows(),
          KeyboardAction.enter(),
        ),
        devices: devices,
      );

      await tester.tapAt(regionCenter(tester, _pad));
      await tester.pump(const Duration(milliseconds: 100));
      expect(events.whereType<EmulatedKeyEvent>(), [
        const EmulatedKeyEvent(PhysicalKeyboardKey.enter, isPressed: true),
        const EmulatedKeyEvent(PhysicalKeyboardKey.enter, isPressed: false),
      ]);
    });

    testWidgets('a held finger follows a layer from the hat to the arrows', (
      tester,
    ) async {
      final devices = EmulatedDevices(gamepad: const EmulatedGamepadConfig());
      addTearDown(devices.dispose);
      final harness = await pumpRegionKeymap(
        tester,
        layeredSensorKeymap(
          _layout,
          const {_pad: DPadSensor()},
          [
            sensorLayer('default', const {_pad: DirectionBinding.hat()}),
            sensorLayer('overlay', const {_pad: DirectionBinding.arrows()}),
          ],
        ),
        devices: devices,
      );
      final centre = regionCenter(tester, _pad);
      final gesture = await tester.startGesture(centre + const Offset(20, 0));
      await tester.pump();
      expect(devices.gamepad!.state.value.hat, HatSwitchPosition.right);

      harness.controller.toggleLayer('overlay');
      await tester.pumpAndSettle();
      expect(devices.gamepad!.state.value.hat, HatSwitchPosition.right);
      expect(devices.keyboard.state.value.heldKeys, isEmpty);

      await gesture.moveTo(centre - const Offset(20, 0));
      await tester.pumpAndSettle();
      expect(devices.gamepad!.state.value.hat, HatSwitchPosition.neutral);
      expect(devices.keyboard.state.value.heldKeys, [
        PhysicalKeyboardKey.arrowLeft,
      ]);

      await gesture.up();
      await tester.pumpAndSettle();
      expect(devices.keyboard.state.value.heldKeys, isEmpty);
    });
  });
}
