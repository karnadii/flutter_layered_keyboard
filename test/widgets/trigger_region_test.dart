import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';

import 'region_harness.dart';

const _pad = 'pad';

const _layout = KeyboardLayout(
  'regions',
  RowNode([LayoutChild.flex(RegionSlot(_pad), 1)]),
);

class _Harness {
  _Harness(this.region, this.devices);

  final RegionHarness region;
  final EmulatedDevices devices;

  EmulatedGamepadState get gamepad => devices.gamepad!.state.value;
}

Future<_Harness> _pump(
  WidgetTester tester, {
  TriggerRegion region = const TriggerRegion(),
  EmulatedGamepadConfig gamepad = const EmulatedGamepadConfig(),
  KeyboardFeedback feedback = KeyboardFeedback.none,
}) async {
  final devices = EmulatedDevices(gamepad: gamepad);
  addTearDown(devices.dispose);
  final harness = await pumpRegionKeyboard(
    tester,
    layout: _layout,
    regions: {_pad: region},
    devices: devices,
    feedback: feedback,
  );
  return _Harness(harness, devices);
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
  group('trigger region', () {
    testWidgets('vertical travel sets the left trigger from bottom to top', (
      tester,
    ) async {
      final harness = await _pump(tester);
      final rect = tester.getRect(regionBox(_pad));

      final gesture = await tester.startGesture(
        rect.bottomCenter - const Offset(0, 4),
      );
      await tester.pump();
      expect(harness.gamepad.leftTrigger, lessThan(0.2));

      await gesture.moveTo(
        Offset(rect.center.dx, rect.top + rect.height * 0.25),
      );
      await tester.pump();
      expect(harness.gamepad.leftTrigger, closeTo(0.75, 1e-9));

      await gesture.up();
      await tester.pump();
      expect(
        harness.gamepad.leftTrigger,
        0,
        reason: 'a self-centering trigger springs back',
      );
    });

    testWidgets('horizontal travel sets the right trigger left to right', (
      tester,
    ) async {
      final harness = await _pump(
        tester,
        region: const TriggerRegion(
          target: TriggerTarget.right(),
          axis: Axis.horizontal,
        ),
      );
      final rect = tester.getRect(regionBox(_pad));

      final gesture = await tester.startGesture(
        rect.centerLeft + const Offset(1, 0),
      );
      await tester.pump();
      await gesture.moveTo(
        Offset(rect.left + rect.width * 0.6, rect.center.dy),
      );
      await tester.pump();
      expect(harness.gamepad.rightTrigger, closeTo(0.6, 1e-9));
      expect(harness.gamepad.leftTrigger, 0);

      await gesture.up();
      await tester.pump();
    });

    testWidgets('a trigger that does not self-centre keeps its value', (
      tester,
    ) async {
      final harness = await _pump(
        tester,
        region: const TriggerRegion(isSelfCentering: false),
      );
      final rect = tester.getRect(regionBox(_pad));
      final gesture = await tester.startGesture(rect.center);
      await tester.pump();
      await gesture.moveTo(
        Offset(rect.center.dx, rect.top + rect.height * 0.4),
      );
      await tester.pump();
      await gesture.up();
      await tester.pump();
      expect(harness.gamepad.leftTrigger, closeTo(0.6, 1e-9));
    });

    testWidgets('pressure is used only when the range is real', (tester) async {
      final harness = await _pump(
        tester,
        region: const TriggerRegion(usesPressure: true),
      );
      final rect = tester.getRect(regionBox(_pad));
      const pointer = 9;

      await tester.sendEventToBinding(
        PointerDownEvent(
          pointer: pointer,
          position: rect.center,
          viewId: tester.view.viewId,
          pressure: 0.5,
          pressureMin: 0.1,
          pressureMax: 0.9,
        ),
      );
      await tester.pump();
      expect(harness.gamepad.leftTrigger, closeTo(0.5, 1e-9));

      await tester.sendEventToBinding(
        PointerMoveEvent(
          pointer: pointer,
          position: rect.center,
          delta: Offset.zero,
          viewId: tester.view.viewId,
          pressure: 0.9,
          pressureMin: 0.1,
          pressureMax: 0.9,
        ),
      );
      await tester.pump();
      expect(harness.gamepad.leftTrigger, closeTo(1, 1e-9));

      await tester.sendEventToBinding(
        PointerUpEvent(
          pointer: pointer,
          position: rect.center,
          viewId: tester.view.viewId,
        ),
      );
      await tester.pump();
    });

    testWidgets('without a real pressure range it follows the position', (
      tester,
    ) async {
      final harness = await _pump(
        tester,
        region: const TriggerRegion(usesPressure: true),
      );
      final rect = tester.getRect(regionBox(_pad));

      await tester.sendEventToBinding(
        PointerDownEvent(
          pointer: 9,
          position: Offset(rect.center.dx, rect.top + rect.height * 0.25),
          viewId: tester.view.viewId,
          pressure: 0.5,
          pressureMin: 0,
          pressureMax: 0,
        ),
      );
      await tester.pump();
      expect(harness.gamepad.leftTrigger, closeTo(0.75, 1e-9));
    });

    testWidgets('the digital button presses at the threshold and releases '
        'with hysteresis', (tester) async {
      final harness = await _pump(
        tester,
        region: const TriggerRegion(
          digitalThreshold: 0.5,
          digitalButton: GamepadButton.south,
        ),
      );
      final rect = tester.getRect(regionBox(_pad));
      bool isSouthHeld() => harness.gamepad.isHeld(GamepadButton.south);

      final gesture = await tester.startGesture(
        rect.bottomCenter - const Offset(0, 1),
      );
      await tester.pump();
      expect(isSouthHeld(), isFalse);

      await gesture.moveTo(
        Offset(rect.center.dx, rect.top + rect.height * 0.4),
      );
      await tester.pump();
      expect(isSouthHeld(), isTrue);

      await gesture.moveTo(
        Offset(rect.center.dx, rect.top + rect.height * 0.54),
      );
      await tester.pump();
      expect(
        isSouthHeld(),
        isTrue,
        reason: 'the hysteresis band keeps the button pressed',
      );

      await gesture.moveTo(
        Offset(rect.center.dx, rect.top + rect.height * 0.56),
      );
      await tester.pump();
      expect(isSouthHeld(), isFalse);

      await gesture.up();
      await tester.pump();
    });

    testWidgets('an auxiliary axis target maps the value onto its range', (
      tester,
    ) async {
      final harness = await _pump(
        tester,
        region: const TriggerRegion(
          target: TriggerTarget.axis(AuxiliaryAxis.throttle),
          isSelfCentering: false,
        ),
        gamepad: const EmulatedGamepadConfig(
          auxiliaryAxes: {
            AuxiliaryAxis.throttle: AuxiliaryAxisConfig(isBipolar: false),
          },
        ),
      );
      final rect = tester.getRect(regionBox(_pad));
      final gesture = await tester.startGesture(rect.center);
      await tester.pump();
      await gesture.moveTo(
        Offset(rect.center.dx, rect.top + rect.height * 0.5),
      );
      await tester.pump();
      expect(
        harness.gamepad.auxiliaryAxes[AuxiliaryAxis.throttle],
        closeTo(0.5, 1e-9),
      );

      await gesture.up();
      await tester.pump();
    });

    testWidgets('a screen reader gets the value and steps it', (tester) async {
      final harness = await _pump(
        tester,
        region: const TriggerRegion(isSelfCentering: false),
      );
      final handle = tester.ensureSemantics();
      var node = _semantics(tester);
      expect(node.getSemanticsData().label, 'Trigger');
      expect(node.getSemanticsData().value, '0%');

      _perform(tester, node, 'Increase');
      await tester.pump();
      expect(harness.gamepad.leftTrigger, closeTo(0.1, 1e-9));
      node = _semantics(tester);
      expect(node.getSemanticsData().value, '10%');

      _perform(tester, node, 'Decrease');
      await tester.pump();
      expect(harness.gamepad.leftTrigger, 0);
      handle.dispose();
    });

    testWidgets('handOver zeros the old trigger and takes the finger', (
      tester,
    ) async {
      final devices = EmulatedDevices(gamepad: const EmulatedGamepadConfig());
      addTearDown(devices.dispose);
      const keymap = KeyboardKeymap(
        name: 'layers',
        defaultLayerName: 'default',
        layouts: {'regions': _layout},
        layers: {
          'default': KeyboardLayer(
            name: 'default',
            layoutId: 'regions',
            bindings: {},
            regions: {
              _pad: TriggerRegion(layerChange: RegionLayerChange.handOver),
            },
          ),
          'overlay': KeyboardLayer(
            name: 'overlay',
            layoutId: 'regions',
            bindings: {},
            regions: {_pad: TriggerRegion(target: TriggerTarget.right())},
          ),
        },
      );
      final harness = await pumpRegionKeymap(tester, keymap, devices: devices);
      final rect = tester.getRect(regionBox(_pad));
      final gesture = await tester.startGesture(rect.center);
      await tester.pump();
      await gesture.moveTo(
        Offset(rect.center.dx, rect.top + rect.height * 0.4),
      );
      await tester.pump();
      expect(devices.gamepad!.state.value.leftTrigger, closeTo(0.6, 1e-9));

      harness.controller.toggleLayer('overlay');
      await tester.pumpAndSettle();
      expect(devices.gamepad!.state.value.leftTrigger, 0);
      expect(devices.gamepad!.state.value.rightTrigger, closeTo(0.6, 1e-9));

      await gesture.up();
      await tester.pumpAndSettle();
    });
  });
}
