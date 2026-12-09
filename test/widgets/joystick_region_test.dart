import 'dart:math' as math;

import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';

import 'region_harness.dart';

const _pad = 'pad';

const _layout = KeyboardLayout(
  'regions',
  RowNode([LayoutChild.flex(RegionSlot(_pad), 1)]),
);

Future<RegionHarness> _pump(
  WidgetTester tester, {
  JoystickRegion region = const JoystickRegion(),
  KeyboardOutput? output,
}) async {
  final devices = EmulatedDevices(gamepad: const EmulatedGamepadConfig());
  addTearDown(devices.dispose);
  final harness = await pumpRegionKeyboard(
    tester,
    layout: _layout,
    regions: {_pad: region},
    devices: devices,
    output: output,
  );
  // Attach the vector recorder before any gesture.
  _moves(harness);
  return harness;
}

/// The joystick's shaped vectors, recorded from its notifications.
///
/// The engine notifies only when its visuals change, so the list is exactly
/// the reported changes.
final Map<RegionHarness, List<Offset>> _recordedVectors = {};

List<Offset> _moves(RegionHarness harness) =>
    _recordedVectors.putIfAbsent(harness, () {
      final engine = harness.engineFor(_pad)!;
      final vectors = <Offset>[];
      var last = engine.visuals.vector;
      engine.addListener(() {
        final next = engine.visuals.vector;
        if (next == last) return;
        last = next;
        vectors.add(next);
      });
      return vectors;
    });

void main() {
  group('joystick region', () {
    testWidgets('reports the vector from the centre, normalised to the '
        'inscribed circle', (tester) async {
      final harness = await _pump(tester);
      final rect = tester.getRect(regionBox(_pad));
      final radius = math.min(rect.width, rect.height) / 2;

      final gesture = await tester.startGesture(rect.center);
      await tester.pump();
      expect(_moves(harness), isEmpty, reason: 'the centre is the zero vector');

      await gesture.moveBy(Offset(radius * 0.5, 0));
      await tester.pump();
      expect(_moves(harness), hasLength(1));
      expect(_moves(harness).single.dx, closeTo(0.5, 1e-9));
      expect(_moves(harness).single.dy, closeTo(0, 1e-9));

      await gesture.up();
      await tester.pump();
    });

    testWidgets('clamps a vector past the edge to length one', (tester) async {
      final harness = await _pump(tester);
      final rect = tester.getRect(regionBox(_pad));
      final radius = math.min(rect.width, rect.height) / 2;

      final gesture = await tester.startGesture(rect.center);
      await tester.pump();
      await gesture.moveBy(Offset(radius * 3, radius * 2));
      await tester.pump();

      final vector = _moves(harness).single;
      expect(vector.distance, closeTo(1, 1e-9));
      expect(vector.dx, closeTo(3 / math.sqrt(13), 1e-9));
      expect(vector.dy, closeTo(2 / math.sqrt(13), 1e-9));

      await gesture.up();
      await tester.pump();
    });

    testWidgets('a finger inside the dead zone reports zero', (tester) async {
      final harness = await _pump(
        tester,
        region: const JoystickRegion(response: StickResponse(deadZone: 0.5)),
      );
      final rect = tester.getRect(regionBox(_pad));
      final radius = math.min(rect.width, rect.height) / 2;

      final gesture = await tester.startGesture(rect.center);
      await tester.pump();
      await gesture.moveBy(Offset(radius * 0.25, 0));
      await tester.pump();
      expect(_moves(harness), isEmpty);

      await gesture.moveBy(Offset(radius * 0.5, 0));
      await tester.pump();
      expect(
        _moves(harness).last.dx,
        closeTo(0.5, 1e-9),
        reason: 'the dead zone is removed before rescaling',
      );

      await gesture.moveBy(Offset(-radius * 0.5, 0));
      await tester.pump();
      expect(_moves(harness).last, Offset.zero);

      final count = _moves(harness).length;
      await gesture.moveBy(Offset(-radius * 0.1, 0));
      await tester.pump();
      expect(
        _moves(harness),
        hasLength(count),
        reason: 'a vector that stays zero is not reported again',
      );

      await gesture.up();
      await tester.pump();
    });

    testWidgets('a non-square region uses the shorter side as its radius', (
      tester,
    ) async {
      final harness = await _pump(tester);
      final rect = tester.getRect(regionBox(_pad));
      final radius = math.min(rect.width, rect.height) / 2;
      expect(rect.width, isNot(rect.height));

      final gesture = await tester.startGesture(rect.center);
      await tester.pump();
      await gesture.moveBy(Offset(radius, 0));
      await tester.pump();
      expect(_moves(harness).last.dx, closeTo(1, 1e-9));
      expect(_moves(harness).last.dy, closeTo(0, 1e-9));

      await gesture.moveBy(Offset(-radius, radius));
      await tester.pump();
      expect(_moves(harness).last.dx, closeTo(0, 1e-9));
      expect(_moves(harness).last.dy, closeTo(1, 1e-9));

      await gesture.up();
      await tester.pump();
    });

    testWidgets('reports a change only once and springs back on release', (
      tester,
    ) async {
      final harness = await _pump(tester);
      final rect = tester.getRect(regionBox(_pad));
      final radius = math.min(rect.width, rect.height) / 2;
      final offset = Offset(radius * 0.5, radius * 0.25);

      final gesture = await tester.startGesture(rect.center);
      await tester.pump();
      await gesture.moveBy(offset);
      await tester.pump();
      expect(_moves(harness), hasLength(1));

      await gesture.moveTo(rect.center + offset);
      await tester.pump();
      expect(_moves(harness), hasLength(1), reason: 'the vector is unchanged');

      await gesture.moveBy(-offset);
      await tester.pump();
      expect(_moves(harness).last, Offset.zero);

      await gesture.moveBy(offset);
      await tester.pump();
      expect(_moves(harness).last.distance, greaterThan(0));

      await gesture.up();
      await tester.pump();
      expect(_moves(harness).last, Offset.zero);
      expect(harness.engineFor(_pad)!.isSequenceActive, isFalse);
    });

    testWidgets('a press away from the centre reports its vector at once', (
      tester,
    ) async {
      final harness = await _pump(tester);
      final rect = tester.getRect(regionBox(_pad));
      final radius = math.min(rect.width, rect.height) / 2;

      final gesture = await tester.startGesture(
        rect.center + Offset(radius * 0.5, 0),
      );
      await tester.pump();
      expect(_moves(harness), hasLength(1));
      expect(_moves(harness).single.dx, closeTo(0.5, 1e-9));

      await gesture.up();
      await tester.pump();
    });

    testWidgets('a removed region still ends its touch exactly once', (
      tester,
    ) async {
      final harness = await _pump(tester);
      final rect = tester.getRect(regionBox(_pad));
      final radius = math.min(rect.width, rect.height) / 2;

      final gesture = await tester.startGesture(rect.center);
      await tester.pump();
      await gesture.moveBy(Offset(radius * 0.5, 0));
      await tester.pump();

      harness.controller.switchLayer('plain');
      await tester.pumpAndSettle();
      final engine = harness.engineFor(_pad)!;
      expect(
        engine.isSequenceActive,
        isTrue,
        reason: 'the touch is not over while the finger is down',
      );
      expect(engine.hasContacts, isTrue);

      await gesture.up();
      await tester.pumpAndSettle();
      expect(engine.isSequenceActive, isFalse);
      expect(engine.hasContacts, isFalse);
      expect(_moves(harness).last, Offset.zero);
    });

    testWidgets('has a label but no actions and no focus', (tester) async {
      await _pump(tester);
      final handle = tester.ensureSemantics();
      final semantics = find.descendant(
        of: regionBox(_pad),
        matching: find.byType(Semantics),
      );
      final data = tester.getSemantics(semantics).getSemanticsData();

      expect(data.label, 'Joystick');
      expect(data.customSemanticsActionIds ?? const <int>[], isEmpty);
      expect(data.hasAction(SemanticsAction.focus), isFalse);
      expect(
        find.descendant(of: regionBox(_pad), matching: find.byType(Focus)),
        findsNothing,
      );
      handle.dispose();
    });
  });

  group('joystick device output', () {
    testWidgets('drives the left stick of the gamepad', (tester) async {
      final harness = await _pumpDevices(
        tester,
        region: const JoystickRegion(),
      );
      final rect = tester.getRect(regionBox(_pad));
      final radius = math.min(rect.width, rect.height) / 2;

      final gesture = await tester.startGesture(rect.center);
      await tester.pump();
      await gesture.moveBy(Offset(radius * 0.5, radius * 0.25));
      await tester.pump();
      expect(harness.gamepad.leftStick.x, closeTo(0.5, 1e-9));
      expect(harness.gamepad.leftStick.y, closeTo(0.25, 1e-9));

      await gesture.up();
      await tester.pump();
      expect(harness.gamepad.leftStick, (x: 0.0, y: 0.0));
    });

    testWidgets('drives the right stick of the gamepad', (tester) async {
      final harness = await _pumpDevices(
        tester,
        region: const JoystickRegion(output: StickOutput.rightStick()),
      );
      final rect = tester.getRect(regionBox(_pad));
      final radius = math.min(rect.width, rect.height) / 2;

      final gesture = await tester.startGesture(rect.center);
      await tester.pump();
      await gesture.moveBy(Offset(-radius * 0.5, 0));
      await tester.pump();
      expect(harness.gamepad.rightStick.x, closeTo(-0.5, 1e-9));
      expect(harness.gamepad.leftStick, (x: 0.0, y: 0.0));

      await gesture.up();
      await tester.pump();
    });

    testWidgets('drives auxiliary axes around their resting values', (
      tester,
    ) async {
      final harness = await _pumpDevices(
        tester,
        region: const JoystickRegion(
          output: StickOutput.axes(
            x: AuxiliaryAxis.twist,
            y: AuxiliaryAxis.throttle,
          ),
        ),
        gamepad: const EmulatedGamepadConfig(
          auxiliaryAxes: {
            AuxiliaryAxis.twist: AuxiliaryAxisConfig(isBipolar: true),
            AuxiliaryAxis.throttle: AuxiliaryAxisConfig(isBipolar: false),
          },
        ),
      );
      final rect = tester.getRect(regionBox(_pad));
      final radius = math.min(rect.width, rect.height) / 2;

      final gesture = await tester.startGesture(rect.center);
      await tester.pump();
      await gesture.moveBy(Offset(radius * 0.5, radius * 0.5));
      await tester.pump();
      expect(
        harness.gamepad.auxiliaryAxes[AuxiliaryAxis.twist],
        closeTo(0.5, 1e-9),
      );
      expect(
        harness.gamepad.auxiliaryAxes[AuxiliaryAxis.throttle],
        closeTo(0.5, 1e-9),
      );

      await gesture.up();
      await tester.pump();
    });

    testWidgets('feeds the hat and releases it', (tester) async {
      final harness = await _pumpDevices(
        tester,
        region: const JoystickRegion(output: StickOutput.hat()),
      );
      final rect = tester.getRect(regionBox(_pad));
      final radius = math.min(rect.width, rect.height) / 2;

      final gesture = await tester.startGesture(rect.center);
      await tester.pump();
      await gesture.moveBy(Offset(radius * 0.7, -radius * 0.7));
      await tester.pump();
      expect(harness.gamepad.hat, HatSwitchPosition.upRight);

      await gesture.up();
      await tester.pump();
      expect(harness.gamepad.hat, HatSwitchPosition.neutral);
    });

    testWidgets('a diagonal of the arrows holds two arrows in text output', (
      tester,
    ) async {
      final harness = await _pumpDevices(
        tester,
        region: const JoystickRegion(output: StickOutput.arrows()),
        output: KeyboardOutput.textInput,
      );
      final rect = tester.getRect(regionBox(_pad));
      final radius = math.min(rect.width, rect.height) / 2;

      final gesture = await tester.startGesture(rect.center);
      await tester.pump();
      await gesture.moveBy(Offset(radius * 0.7, -radius * 0.7));
      await tester.pump();
      expect(harness.region.tappedActionsAfter(0), [
        const KeyboardAction.arrowUp(),
        const KeyboardAction.arrowRight(),
      ]);

      await gesture.up();
      await tester.pump();
    });

    testWidgets('holds the arrow keys on the keyboard in device output', (
      tester,
    ) async {
      final harness = await _pumpDevices(
        tester,
        region: const JoystickRegion(output: StickOutput.arrows()),
      );
      final rect = tester.getRect(regionBox(_pad));
      final radius = math.min(rect.width, rect.height) / 2;
      List<PhysicalKeyboardKey> held() =>
          harness.devices.keyboard.state.value.heldKeys;

      final gesture = await tester.startGesture(rect.center);
      await tester.pump();
      await gesture.moveBy(Offset(0, -radius * 0.5));
      await tester.pump();
      expect(held(), [PhysicalKeyboardKey.arrowUp]);

      await gesture.moveBy(Offset(radius * 0.5, radius * 0.5));
      await tester.pump();
      expect(held(), [PhysicalKeyboardKey.arrowRight]);

      await gesture.up();
      await tester.pump();
      expect(held(), isEmpty);
    });

    testWidgets('pulsed arrows repeat through the controller in text output', (
      tester,
    ) async {
      final harness = await _pumpDevices(
        tester,
        region: const JoystickRegion(
          output: StickOutput.arrows(repeat: ArrowRepeat.pulsed),
        ),
        output: KeyboardOutput.textInput,
        repeatConfig: _fastRepeat,
      );
      final rect = tester.getRect(regionBox(_pad));
      final radius = math.min(rect.width, rect.height) / 2;

      final gesture = await tester.startGesture(rect.center);
      await tester.pump();
      await gesture.moveBy(Offset(radius * 0.5, 0));
      await tester.pump();
      expect(harness.region.tappedActionsAfter(0), [
        const KeyboardAction.arrowRight(),
      ]);
      await tester.pump(const Duration(milliseconds: 120));
      expect(harness.region.repeatedActionsAfter(0), isNotEmpty);

      await gesture.up();
      await tester.pump();
    });

    testWidgets('a floating origin starts at the down point', (tester) async {
      final harness = await _pumpDevices(
        tester,
        region: const JoystickRegion(origin: StickOrigin.floating),
      );
      final rect = tester.getRect(regionBox(_pad));
      final radius = math.min(rect.width, rect.height) / 2;

      final gesture = await tester.startGesture(
        rect.center + Offset(rect.width * 0.2, rect.height * 0.2),
      );
      await tester.pump();
      await gesture.moveBy(Offset(radius * 0.5, 0));
      await tester.pump();
      expect(harness.gamepad.leftStick.x, closeTo(0.5, 1e-9));
      expect(harness.gamepad.leftStick.y, closeTo(0, 1e-9));

      await gesture.up();
      await tester.pump();
    });

    testWidgets('a stick that does not self-centre keeps its value', (
      tester,
    ) async {
      final harness = await _pumpDevices(
        tester,
        region: const JoystickRegion(isSelfCentering: false),
      );
      final rect = tester.getRect(regionBox(_pad));
      final radius = math.min(rect.width, rect.height) / 2;

      final gesture = await tester.startGesture(rect.center);
      await tester.pump();
      await gesture.moveBy(Offset(radius * 0.5, 0));
      await tester.pump();
      await gesture.up();
      await tester.pump();

      expect(harness.gamepad.leftStick.x, closeTo(0.5, 1e-9));
      final engine = harness.region.controller.regionEngines.engineFor(_pad)!;
      expect(engine.visuals.vector.dx, closeTo(0.5, 1e-9));
    });

    testWidgets('keepUntilLift keeps the held stick across a layer', (
      tester,
    ) async {
      final devices = EmulatedDevices(gamepad: const EmulatedGamepadConfig());
      addTearDown(devices.dispose);
      final harness = await pumpRegionKeymap(
        tester,
        _layerKeymap(
          base: const JoystickRegion(output: StickOutput.leftStick()),
          overlay: const JoystickRegion(output: StickOutput.rightStick()),
        ),
        devices: devices,
      );
      final rect = tester.getRect(regionBox(_pad));
      final radius = math.min(rect.width, rect.height) / 2;
      final gesture = await tester.startGesture(rect.center);
      await tester.pump();
      await gesture.moveBy(Offset(radius * 0.5, 0));
      await tester.pump();
      final engine = harness.controller.regionEngines.engineFor(_pad);

      harness.controller.toggleLayer('overlay');
      await tester.pump();
      expect(harness.controller.regionEngines.engineFor(_pad), same(engine));

      await gesture.moveBy(Offset(radius * 0.25, 0));
      await tester.pump();
      expect(devices.gamepad!.state.value.leftStick.x, closeTo(0.75, 1e-9));
      expect(devices.gamepad!.state.value.rightStick, (x: 0.0, y: 0.0));

      await gesture.up();
      await tester.pumpAndSettle();
    });

    testWidgets('handOver zeros the old output and gives the fingers over', (
      tester,
    ) async {
      final devices = EmulatedDevices(gamepad: const EmulatedGamepadConfig());
      addTearDown(devices.dispose);
      final harness = await pumpRegionKeymap(
        tester,
        _layerKeymap(
          base: const JoystickRegion(
            output: StickOutput.leftStick(),
            layerChange: RegionLayerChange.handOver,
          ),
          overlay: const JoystickRegion(output: StickOutput.rightStick()),
        ),
        devices: devices,
      );
      final rect = tester.getRect(regionBox(_pad));
      final radius = math.min(rect.width, rect.height) / 2;
      final gesture = await tester.startGesture(rect.center);
      await tester.pump();
      await gesture.moveBy(Offset(radius * 0.5, 0));
      await tester.pump();
      expect(devices.gamepad!.state.value.leftStick.x, closeTo(0.5, 1e-9));

      harness.controller.toggleLayer('overlay');
      await tester.pumpAndSettle();
      expect(devices.gamepad!.state.value.leftStick, (x: 0.0, y: 0.0));
      expect(
        devices.gamepad!.state.value.rightStick.x,
        closeTo(0.5, 1e-9),
        reason: 'the held finger is replayed on the new binding',
      );

      await gesture.up();
      await tester.pumpAndSettle();
    });
  });
}

const _fastRepeat = KeyboardRepeatConfig(
  initialDelay: Duration(milliseconds: 100),
  startInterval: Duration(milliseconds: 50),
  intervalStep: Duration.zero,
  rampTicks: 0,
  minInterval: Duration(milliseconds: 50),
);

KeyboardKeymap _layerKeymap({
  required KeyboardRegion base,
  required KeyboardRegion overlay,
}) => KeyboardKeymap(
  name: 'layers',
  defaultLayerName: 'default',
  layouts: const {'regions': _layout},
  layers: {
    'default': KeyboardLayer(
      name: 'default',
      layoutId: 'regions',
      bindings: const {},
      regions: {_pad: base},
    ),
    'overlay': KeyboardLayer(
      name: 'overlay',
      layoutId: 'regions',
      bindings: const {},
      regions: {_pad: overlay},
    ),
  },
);

class _DeviceHarness {
  _DeviceHarness(this.region, this.devices);

  final RegionHarness region;
  final EmulatedDevices devices;

  EmulatedGamepadState get gamepad => devices.gamepad!.state.value;
}

Future<_DeviceHarness> _pumpDevices(
  WidgetTester tester, {
  required JoystickRegion region,
  EmulatedGamepadConfig gamepad = const EmulatedGamepadConfig(),
  KeyboardOutput? output,
  KeyboardRepeatConfig repeatConfig = const KeyboardRepeatConfig(),
}) async {
  final devices = EmulatedDevices(gamepad: gamepad);
  addTearDown(devices.dispose);
  final harness = await pumpRegionKeyboard(
    tester,
    layout: _layout,
    regions: {_pad: region},
    devices: devices,
    output: output,
    repeatConfig: repeatConfig,
  );
  return _DeviceHarness(harness, devices);
}
