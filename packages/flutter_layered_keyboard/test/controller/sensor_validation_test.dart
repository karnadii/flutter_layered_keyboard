import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';

import '../devices/fake_device_output.dart';

const _layout = KeyboardLayout(
  'sensors',
  RowNode([LayoutChild.flex(SensorSlot('pad'), 1)]),
);

Keymap _keymap(
  KeyboardSensor sensor,
  SensorBinding binding, {
  Map<String, KeyBinding> bindings = const {},
}) => Keymap(
  name: 'sensors',
  defaultLayerName: 'default',
  layouts: const [_layout],
  sensors: {'pad': sensor},
  layers: [
    KeyboardLayer(
      name: 'default',
      layoutId: 'sensors',
      bindings: bindings,
      sensorBindings: {'pad': binding},
    ),
  ],
);

Matcher _stateError(String message) => throwsA(
  isA<StateError>().having(
    (error) => error.message,
    'message',
    contains(message),
  ),
);

void _accepts(
  KeyboardSensor sensor,
  SensorBinding binding, [
  FakeDeviceOutput? output,
]) {
  if (output != null) addTearDown(output.dispose);
  final controller = LayeredKeyboardController(
    keymap: _keymap(sensor, binding),
    deviceOutput: output,
  );
  addTearDown(controller.dispose);
}

void _rejects(
  KeyboardSensor sensor,
  SensorBinding binding,
  Matcher matcher, [
  FakeDeviceOutput? output,
]) {
  if (output != null) addTearDown(output.dispose);
  expect(
    () => LayeredKeyboardController(
      keymap: _keymap(sensor, binding),
      deviceOutput: output,
    ),
    matcher,
  );
}

void main() {
  const steps = StepBinding(
    increase: KeyboardAction.arrowUp(),
    decrease: KeyboardAction.arrowDown(),
  );

  group('devices of a sensor binding', () {
    test('a stick, a hat and a trigger need a gamepad', () {
      final gamepad = _stateError('gamepad');
      _rejects(
        const JoystickSensor(),
        const MotionBinding.leftStick(),
        gamepad,
      );
      _rejects(
        const JoystickSensor(),
        const MotionBinding.leftStick(),
        gamepad,
        FakeDeviceOutput(),
      );
      _rejects(const DPadSensor(), const DirectionBinding.hat(), gamepad);
      _rejects(
        const TriggerSensor(),
        const MotionBinding.leftTrigger(),
        gamepad,
      );
    });

    test('an auxiliary axis must be configured', () {
      _rejects(
        const JoystickSensor(),
        const MotionBinding.axes(x: AuxiliaryAxis.twist),
        _stateError('twist'),
        FakeDeviceOutput(hasGamepad: true),
      );
      for (final sensor in const [TriggerSensor(), KnobSensor()]) {
        _rejects(
          sensor,
          const MotionBinding.axis(AuxiliaryAxis.dial),
          _stateError('dial'),
          FakeDeviceOutput(hasGamepad: true),
        );
      }
      _accepts(
        const JoystickSensor(),
        const MotionBinding.axes(x: AuxiliaryAxis.twist),
        FakeDeviceOutput(
          hasGamepad: true,
          auxiliaryAxes: {
            AuxiliaryAxis.twist: const AuxiliaryAxisRange(
              min: -1.0,
              max: 1.0,
              restingValue: 0.0,
            ),
          },
        ),
      );
    });

    test('the mouse and its horizontal wheel', () {
      const scroll = MotionBinding.scroll();
      const horizontal = WheelSensor(axis: Axis.horizontal);
      _rejects(const WheelSensor(), scroll, _stateError('mouse'));
      _rejects(
        horizontal,
        scroll,
        _stateError('horizontal'),
        FakeDeviceOutput(mouseButtons: 3),
      );
      _accepts(
        horizontal,
        scroll,
        FakeDeviceOutput(mouseButtons: 3, hasHorizontalWheel: true),
      );
      for (final sensor in const [JoystickSensor(), PointingStickSensor()]) {
        _rejects(sensor, const MotionBinding.mouse(), _stateError('mouse'));
        _accepts(
          sensor,
          const MotionBinding.mouse(),
          FakeDeviceOutput(mouseButtons: 3),
        );
      }
    });

    test('actions and arrows need nothing beyond the keyboard', () {
      _accepts(const WheelSensor(), steps);
      _accepts(const RotaryEncoderSensor(), steps);
      _accepts(const PointingStickSensor(), const DirectionBinding.arrows());
      _accepts(const JoystickSensor(), const DirectionBinding.arrows());
      _accepts(const DPadSensor(), const DirectionBinding.wasd());
    });

    test('a touchpad needs what its motion drives', () {
      _rejects(
        const TouchpadSensor(),
        const TouchpadBinding(),
        _stateError('mouse'),
      );
      _rejects(
        const TouchpadSensor(),
        const TouchpadBinding(motion: TouchpadMotion.scroll),
        _stateError('mouse'),
      );
      _rejects(
        const TouchpadSensor(),
        const TouchpadBinding(motion: TouchpadMotion.multiTouch),
        _stateError('touchpad'),
      );
      _accepts(
        const TouchpadSensor(),
        const TouchpadBinding(motion: TouchpadMotion.multiTouch),
        FakeDeviceOutput(hasTouchpad: true),
      );
    });

    test('a gesture action is validated like a key action', () {
      _rejects(
        const TouchpadSensor(),
        const TouchpadBinding(
          threeFingerUp: KeyboardAction.gamepadButton(GamepadButton.south),
        ),
        _stateError('gamepad'),
        FakeDeviceOutput(mouseButtons: 3),
      );
    });

    test('a new keymap is validated like the first', () {
      final output = FakeDeviceOutput(mouseButtons: 3);
      addTearDown(output.dispose);
      final controller = LayeredKeyboardController(
        keymap: _keymap(const TouchpadSensor(), const TouchpadBinding()),
        deviceOutput: output,
      );
      addTearDown(controller.dispose);
      expect(
        () => controller.keymap = _keymap(
          const JoystickSensor(),
          const MotionBinding.leftStick(),
        ),
        _stateError('gamepad'),
      );
      expect(controller.keymap.sensors['pad'], isA<TouchpadSensor>());
    });
  });

  test('a sensor checks its own options', () {
    const directions = DirectionBinding.arrows();
    const pad = TouchpadBinding();
    for (final (sensor, binding) in const <(KeyboardSensor, SensorBinding)>[
      (JoystickSensor(response: StickResponse(deadZone: 2)), directions),
      (DPadSensor(directions: 6), directions),
      (WheelSensor(detentPixels: 0), steps),
      (TriggerSensor(pressThreshold: 2), MotionBinding.leftTrigger()),
      (TouchpadSensor(sensitivity: 0), pad),
      (TouchpadSensor(clickpadZone: ClickpadZone(width: 2)), pad),
      (TouchpadSensor(tapTimeout: Duration(milliseconds: -1)), pad),
      (TouchpadSensor(rotationStep: 0), pad),
      (TouchpadSensor(rotationStep: double.infinity), pad),
      (PointingStickSensor(directions: 6), directions),
      (PointingStickSensor(fastRepeatDistance: 0), directions),
      (
        PointingStickSensor(curve: PointingStickCurve(deadZone: -1)),
        directions,
      ),
      (PointingStickSensor(negativeInertia: -1), directions),
      (PointingStickSensor(scrollPixelsPerDetent: 0), directions),
    ]) {
      expect(
        _keymap(sensor, binding).validate,
        throwsArgumentError,
        reason: '$sensor',
      );
    }
  });

  group('a sensor rejects a binding it cannot do', () {
    const menu = RadialMenuBinding([
      RadialMenuItem(action: KeyboardAction.character('a'), label: 'A'),
    ]);
    const stick = MotionBinding.leftStick();
    for (final (sensor, binding) in const <(KeyboardSensor, SensorBinding)>[
      (TouchpadSensor(), steps),
      (JoystickSensor(), steps),
      (JoystickSensor(), TouchpadBinding()),
      (PointingStickSensor(), stick),
      (DPadSensor(), MotionBinding.mouse()),
      (TriggerSensor(), stick),
      (WheelSensor(), DirectionBinding.arrows()),
      (RotaryEncoderSensor(), MotionBinding.mouse()),
      (KnobSensor(), MotionBinding.scroll()),
      (KnobSensor(), steps),
      (RadialMenuSensor(), steps),
      (DPadSensor(), menu),
    ]) {
      test('${sensor.runtimeType} with a ${binding.runtimeType}', () {
        expect(
          _keymap(sensor, binding).validate,
          throwsA(
            isA<ArgumentError>()
                .having((error) => error.name, 'name', contains('default'))
                .having(
                  (error) => error.message,
                  'message',
                  allOf(contains('"pad"'), contains('${binding.runtimeType}')),
                ),
          ),
        );
      });
    }

    test('but every sensor accepts being disabled', () {
      for (final sensor in const <KeyboardSensor>[
        TouchpadSensor(),
        JoystickSensor(),
        PointingStickSensor(),
        DPadSensor(),
        TriggerSensor(),
        WheelSensor(),
        RotaryEncoderSensor(),
        KnobSensor(),
        SliderSensor(),
        RadialMenuSensor(),
      ]) {
        _accepts(sensor, const SensorBinding.none());
      }
    });
  });
}
