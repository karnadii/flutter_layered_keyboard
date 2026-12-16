import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/sensor_kit.dart';
import 'package:flutter_layered_keyboard/src/controller/keyboard_runtime.dart';
import 'package:flutter_layered_keyboard/src/gestures/sensor_engines/dpad_engine.dart';
import 'package:flutter_layered_keyboard/src/gestures/sensor_engines/joystick_engine.dart';
import 'package:flutter_layered_keyboard/src/gestures/sensor_engines/touchpad_engine.dart';
import 'package:flutter_layered_keyboard/src/gestures/sensor_engines/trigger_engine.dart';
import 'package:flutter_layered_keyboard/src/gestures/sensor_press_session.dart';
import 'package:flutter_test/flutter_test.dart';

import '../devices/fake_device_output.dart';

SensorContact _contact({
  int pointer = 1,
  Offset local = Offset.zero,
  Offset delta = Offset.zero,
  Rect rect = const Rect.fromLTWH(0, 0, 100, 100),
  Duration timeStamp = Duration.zero,
}) => SensorContact(
  pointer: pointer,
  localPosition: local,
  delta: delta,
  sensorRect: rect,
  timeStamp: timeStamp,
);

const SensorEnvironment _env = SensorEnvironment();

Keymap _sensorKeymap(
  String name, {
  required Map<String, KeyboardSensor> sensors,
  required Map<String, SensorBinding> bindings,
}) => Keymap(
  name: name,
  defaultLayerName: 'default',
  sensors: sensors,
  layouts: [
    KeyboardLayout(
      'sensors',
      RowNode([
        for (final id in sensors.keys) LayoutChild.flex(SensorSlot(id), 1),
        const LayoutChild.flex(KeySlot('a'), 1),
      ]),
    ),
  ],
  layers: [
    KeyboardLayer(
      name: 'default',
      layoutId: 'sensors',
      bindings: const {
        'a': KeyBinding(action: KeyboardAction.character('a'), label: 'a'),
      },
      sensorBindings: bindings,
    ),
  ],
);

void main() {
  group('DirectionOutput._pulse re-entrancy', () {
    testWidgets('stop inside repeat listener does not re-arm pulse timer', (
      tester,
    ) async {
      const sensorId = 'pad';
      final keymap = _sensorKeymap(
        'pulse',
        sensors: const {sensorId: DPadSensor()},
        bindings: const {
          sensorId: DirectionBinding(
            up: KeyboardAction.arrowUp(),
            repeat: DirectionRepeat.pulsed,
          ),
        },
      );
      final controller = LayeredKeyboardController(keymap: keymap);
      addTearDown(controller.dispose);

      final host = KeyboardRuntime.of(controller).sensorEngines;
      final engine = host.engineFor(sensorId)!;
      final output = DirectionOutput(
        context: engine.context,
        defaultRepeat: DirectionRepeat.pulsed,
        pulseInterval: () => const Duration(milliseconds: 50),
      );

      var repeatCount = 0;
      controller.addKeyEventListener((event) {
        if (event.type == LayeredKeyboardEventType.keyRepeat) {
          repeatCount++;
          output.stop();
        }
      });

      const binding = DirectionBinding(
        up: KeyboardAction.arrowUp(),
        repeat: DirectionRepeat.pulsed,
      );
      output.update(const {SensorDirection.up}, binding, KeyboardFeedback.none);

      await tester.pump(const Duration(milliseconds: 50));
      expect(repeatCount, 1);

      // No further pulses may fire after stop().
      await tester.pump(const Duration(milliseconds: 300));
      expect(repeatCount, 1);
    });
  });

  group('TouchpadEngine.click', () {
    testWidgets(
      'cancels pending timer and releases button on dispose and releaseAll',
      (tester) async {
        final devices = FakeDeviceOutput(mouseButtons: 3);
        addTearDown(devices.dispose);
        final keymap = _sensorKeymap(
          'tp',
          sensors: const {'tp': TouchpadSensor()},
          bindings: const {'tp': TouchpadBinding()},
        );
        final controller = LayeredKeyboardController(
          keymap: keymap,
          deviceOutput: devices,
          output: KeyboardOutput.emulatedDevices,
        );
        addTearDown(controller.dispose);

        final engine =
            KeyboardRuntime.of(controller).sensorEngines.engineFor('tp')!
                as TouchpadEngine;

        engine.click();
        expect(devices.isMouseButtonHeld(MouseButton.left), isTrue);

        engine.releaseAll();
        expect(devices.isMouseButtonHeld(MouseButton.left), isFalse);

        // Timer was cancelled; advancing past minimumTapDuration emits nothing more.
        final eventCountAfterReleaseAll = devices.mouseButtonEvents.length;
        await tester.pump(const Duration(milliseconds: 200));
        expect(devices.mouseButtonEvents.length, eventCountAfterReleaseAll);

        // Disposing mid-click cancels timer and releases button; subsequent click is ignored.
        engine.click(isRight: true);
        expect(devices.isMouseButtonHeld(MouseButton.right), isTrue);
        engine.dispose();
        expect(devices.isMouseButtonHeld(MouseButton.right), isFalse);

        final eventCountAfterDispose = devices.mouseButtonEvents.length;
        engine.click();
        await tester.pump(const Duration(milliseconds: 200));
        expect(devices.mouseButtonEvents.length, eventCountAfterDispose);
      },
    );
  });

  group('TouchpadEngine one-finger double tap', () {
    testWidgets('does not start drag when enableTapAndDrag is false', (
      tester,
    ) async {
      final devices = FakeDeviceOutput(mouseButtons: 3);
      addTearDown(devices.dispose);
      final keymap = _sensorKeymap(
        'tp',
        sensors: const {'tp': TouchpadSensor(enableTapAndDrag: false)},
        bindings: const {
          'tp': TouchpadBinding(
            oneFingerDoubleTap: KeyboardAction.character('z'),
          ),
        },
      );
      final controller = LayeredKeyboardController(
        keymap: keymap,
        deviceOutput: devices,
        output: KeyboardOutput.emulatedDevices,
      );
      addTearDown(controller.dispose);

      final engine =
          KeyboardRuntime.of(controller).sensorEngines.engineFor('tp')!
              as TouchpadEngine;

      // Tap 1 down & up at t=0.
      engine.down(_contact(local: const Offset(20, 20)), _env);
      engine.up(
        _contact(
          local: const Offset(20, 20),
          timeStamp: const Duration(milliseconds: 20),
        ),
      );
      await tester.pump(const Duration(milliseconds: 50));

      // Second touch goes down within double-tap window and moves past tap slop.
      engine.down(
        _contact(
          pointer: 2,
          local: const Offset(20, 20),
          timeStamp: const Duration(milliseconds: 70),
        ),
        _env,
      );
      await tester.pump(const Duration(milliseconds: 50));
      engine.move(
        _contact(
          pointer: 2,
          local: const Offset(70, 20),
          delta: const Offset(50, 0),
          timeStamp: const Duration(milliseconds: 120),
        ),
      );

      // Must NOT have started a drag press.
      expect(devices.isMouseButtonHeld(MouseButton.left), isFalse);

      engine.up(
        _contact(
          pointer: 2,
          local: const Offset(70, 20),
          timeStamp: const Duration(milliseconds: 140),
        ),
      );
      await tester.pump(const Duration(milliseconds: 500));
    });

    testWidgets(
      'slow second-tap lift with enableTapAndDrag flushes both clicks instead of swallowing them',
      (tester) async {
        final devices = FakeDeviceOutput(mouseButtons: 3);
        addTearDown(devices.dispose);
        final keymap = _sensorKeymap(
          'tp',
          sensors: const {'tp': TouchpadSensor(enableTapAndDrag: true)},
          bindings: const {
            'tp': TouchpadBinding(
              oneFingerDoubleTap: KeyboardAction.character('z'),
            ),
          },
        );
        final controller = LayeredKeyboardController(
          keymap: keymap,
          deviceOutput: devices,
          output: KeyboardOutput.emulatedDevices,
        );
        addTearDown(controller.dispose);

        final engine =
            KeyboardRuntime.of(controller).sensorEngines.engineFor('tp')!
                as TouchpadEngine;

        // Tap 1 lifts at t = 20ms.
        engine.down(_contact(local: const Offset(20, 20)), _env);
        engine.up(
          _contact(
            local: const Offset(20, 20),
            timeStamp: const Duration(milliseconds: 20),
          ),
        );

        // Tap 2 goes down within _tapTimeout (at t = 180ms, 160ms after tap 1).
        await tester.pump(const Duration(milliseconds: 160));
        engine.down(
          _contact(
            pointer: 2,
            local: const Offset(20, 20),
            timeStamp: const Duration(milliseconds: 180),
          ),
          _env,
        );

        // Tap 2 lifts after _doubleTapTimeout (300ms) from tap 1's lift,
        // still within _tapTimeout (200ms) of tap 2's own down: t = 350ms.
        await tester.pump(const Duration(milliseconds: 170));
        engine.up(
          _contact(
            pointer: 2,
            local: const Offset(20, 20),
            timeStamp: const Duration(milliseconds: 350),
          ),
        );
        await tester.pump(const Duration(milliseconds: 200));

        final presses = devices.mouseButtonEvents
            .where((e) => e.button == MouseButton.left && e.isPressed)
            .length;
        final releases = devices.mouseButtonEvents
            .where((e) => e.button == MouseButton.left && !e.isPressed)
            .length;
        expect(presses, 2);
        expect(releases, 2);
      },
    );
  });

  group('SensorPressSession.releaseForOwnerDispose', () {
    testWidgets(
      'detaches controller listener synchronously so disposing controller in the same frame does not throw',
      (tester) async {
        final keymap = _sensorKeymap(
          'dpad',
          sensors: const {'pad': DPadSensor()},
          bindings: const {
            'pad': DirectionBinding(up: KeyboardAction.arrowUp()),
          },
        );
        final controller = LayeredKeyboardController(keymap: keymap);
        final session = SensorPressSession(
          pointer: 1,
          sensorId: 'pad',
          controller: controller,
          sensorRect: const Rect.fromLTWH(0, 0, 100, 100),
        );
        session.start(
          const PointerDownEvent(pointer: 1, position: Offset(50, 10)),
        );

        session.releaseForOwnerDispose();
        controller.dispose();

        // Post-frame _forceEnd runs after controller.dispose() without throwing.
        await tester.pump();
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('SensorEngine.releaseAll', () {
    testWidgets('DPadEngine.releaseAll stops held direction and repeat timer', (
      tester,
    ) async {
      final devices = FakeDeviceOutput();
      addTearDown(devices.dispose);
      final keymap = _sensorKeymap(
        'dpad',
        sensors: const {'pad': DPadSensor()},
        bindings: const {'pad': DirectionBinding(up: KeyboardAction.arrowUp())},
      );
      final controller = LayeredKeyboardController(
        keymap: keymap,
        deviceOutput: devices,
        output: KeyboardOutput.emulatedDevices,
      );
      addTearDown(controller.dispose);

      final engine =
          KeyboardRuntime.of(controller).sensorEngines.engineFor('pad')!
              as DPadEngine;
      engine.down(_contact(local: const Offset(50, 10)), _env);
      expect(devices.isKeyHeld(PhysicalKeyboardKey.arrowUp), isTrue);

      engine.releaseAll();
      expect(devices.isKeyHeld(PhysicalKeyboardKey.arrowUp), isFalse);
      expect(engine.visuals.directions, isEmpty);
    });

    testWidgets(
      'JoystickEngine.releaseAll stops DirectionOutput and recenters moved stick',
      (tester) async {
        final devices = FakeDeviceOutput(hasGamepad: true);
        addTearDown(devices.dispose);
        final keymap = _sensorKeymap(
          'stick',
          sensors: const {
            'stick': JoystickSensor(isSelfCentering: false),
            'dstick': JoystickSensor(),
          },
          bindings: const {
            'stick': LeftStickMotionBinding(),
            'dstick': DirectionBinding(right: KeyboardAction.arrowRight()),
          },
        );
        final controller = LayeredKeyboardController(
          keymap: keymap,
          deviceOutput: devices,
          output: KeyboardOutput.emulatedDevices,
        );
        addTearDown(controller.dispose);

        final host = KeyboardRuntime.of(controller).sensorEngines;
        final analogStick = host.engineFor('stick')! as JoystickEngine;
        final dirStick = host.engineFor('dstick')! as JoystickEngine;

        analogStick.down(_contact(local: const Offset(95, 50)), _env);
        expect(devices.leftStick.x, greaterThan(0.5));

        dirStick.down(_contact(local: const Offset(95, 50)), _env);
        expect(devices.isKeyHeld(PhysicalKeyboardKey.arrowRight), isTrue);

        analogStick.releaseAll();
        dirStick.releaseAll();

        expect(devices.leftStick, (x: 0.0, y: 0.0));
        expect(analogStick.visuals.vector, Offset.zero);
        expect(devices.isKeyHeld(PhysicalKeyboardKey.arrowRight), isFalse);
      },
    );

    testWidgets(
      'TriggerEngine.releaseAll cancels reset timer and zeroes moved trigger',
      (tester) async {
        final devices = FakeDeviceOutput(hasGamepad: true);
        addTearDown(devices.dispose);
        final keymap = _sensorKeymap(
          'trig',
          sensors: const {'trig': TriggerSensor(isSelfCentering: false)},
          bindings: const {'trig': LeftTriggerMotionBinding()},
        );
        final controller = LayeredKeyboardController(
          keymap: keymap,
          deviceOutput: devices,
          output: KeyboardOutput.emulatedDevices,
        );
        addTearDown(controller.dispose);

        final engine =
            KeyboardRuntime.of(controller).sensorEngines.engineFor('trig')!
                as TriggerEngine;
        engine.down(_contact(local: const Offset(50, 20)), _env);
        expect(devices.leftTrigger, greaterThan(0.5));

        engine.releaseAll();
        expect(devices.leftTrigger, 0);
        expect(engine.visuals.value, 0);
      },
    );
  });
}
