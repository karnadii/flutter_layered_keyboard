import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';

const _press = KeyId('press');
const _a = KeyboardAction.character('a');
const _b = KeyboardAction.character('b');

/// Expects [different] values to differ from [base], and [base] from nothing
/// but them.
void _expectValues<T extends Object>(T base, T copy, List<T> different) {
  expect(copy, base);
  expect(copy.hashCode, base.hashCode);
  for (final other in different) {
    expect(other, isNot(base), reason: '$other');
  }
}

void main() {
  test('sensors compare by value', () {
    // The copies are made at run time so that they are not the same object.
    final one = int.parse('1').toDouble();
    _expectValues<KeyboardSensor>(
      const TouchpadSensor(),
      TouchpadSensor(sensitivity: one),
      const [
        TouchpadSensor(semanticLabel: 'Touch area'),
        TouchpadSensor(sensitivity: 2),
        TouchpadSensor(acceleration: PointerAcceleration()),
        TouchpadSensor(scrolling: TouchpadScrolling(detentPixels: 8)),
        TouchpadSensor(edgeScrolling: EdgeScrolling()),
        TouchpadSensor(clickpadZone: ClickpadZone()),
        TouchpadSensor(rotationStep: 8),
      ],
    );
    _expectValues<KeyboardSensor>(
      const JoystickSensor(),
      JoystickSensor(directions: int.parse('8')),
      const [
        JoystickSensor(response: StickResponse(deadZone: 0.2)),
        JoystickSensor(directions: 4),
        JoystickSensor(pressKey: _press),
      ],
    );
    _expectValues<KeyboardSensor>(
      const PointingStickSensor(),
      PointingStickSensor(directions: int.parse('4')),
      const [
        PointingStickSensor(directions: 8),
        PointingStickSensor(curve: PointingStickCurve.fast),
        PointingStickSensor(middleButton: MiddleButtonScrolling.byHost),
        PointingStickSensor(pressKey: _press),
      ],
    );
    _expectValues<KeyboardSensor>(
      const DPadSensor(),
      DPadSensor(directions: int.parse('4')),
      const [DPadSensor(directions: 8), DPadSensor(pressKey: _press)],
    );
    _expectValues<KeyboardSensor>(
      const TriggerSensor(),
      TriggerSensor(pressThreshold: one / 2),
      const [
        TriggerSensor(axis: Axis.horizontal),
        TriggerSensor(pressThreshold: 0.7),
        TriggerSensor(pressKey: _press),
      ],
    );
    _expectValues<KeyboardSensor>(
      const RotaryEncoderSensor(detentsPerTurn: 20),
      RotaryEncoderSensor(detentsPerTurn: int.parse('20')),
      const [
        RotaryEncoderSensor(detentsPerTurn: 12),
        RotaryEncoderSensor(detentsPerTurn: 20, pressKey: _press),
      ],
    );
    expect(const WheelSensor(isNotched: true), isNot(const WheelSensor()));
  });

  test('bindings compare by value', () {
    final pulsed = DirectionRepeat.values.byName('pulsed');
    _expectValues<SensorBinding>(
      const DirectionBinding.arrows(repeat: DirectionRepeat.pulsed),
      DirectionBinding.arrows(repeat: pulsed),
      const [
        DirectionBinding.arrows(repeat: DirectionRepeat.hold),
        DirectionBinding.wasd(),
        DirectionBinding.hat(),
        DirectionBinding(up: _a),
      ],
    );
    _expectValues<SensorBinding>(
      const StepBinding(increase: _a, decrease: _b),
      StepBinding(increase: KeyboardAction.character('ab'[0]), decrease: _b),
      const [
        StepBinding(increase: _b, decrease: _a),
        StepBinding(increase: _a, decrease: _b, label: 'A'),
        MotionBinding.scroll(),
        SensorBinding.none(),
      ],
    );
    _expectValues<SensorBinding>(
      const MotionBinding.axes(x: AuxiliaryAxis.twist),
      MotionBinding.axes(x: AuxiliaryAxis.values.byName('twist')),
      const [
        MotionBinding.axes(y: AuxiliaryAxis.twist),
        MotionBinding.axis(AuxiliaryAxis.twist),
        MotionBinding.leftStick(),
        MotionBinding.rightStick(),
      ],
    );
    expect(
      const MotionBinding.mouse(speed: 2),
      isNot(const MotionBinding.mouse()),
    );
  });

  test('every sensor has a default spoken label', () {
    const sensor = TouchpadSensor();
    expect(sensor.defaultSemanticLabel, 'Touchpad');
    expect(sensor.semanticLabel, isNull);
  });

  test('directions and gestures keep what the layer below binds', () {
    const lower = DirectionBinding.wasd(repeat: DirectionRepeat.hold);
    const upper = DirectionBinding(up: _a);
    final merged = upper.over(lower);
    expect(merged.up, _a);
    expect(merged.down, lower.actions.elementAt(1));
    expect(merged.repeat, DirectionRepeat.hold);

    expect(upper.over(const MotionBinding.mouse()), upper);
    const none = SensorBinding.none();
    expect(none.over(lower), none);
    const steps = StepBinding(increase: _a, decrease: _b);
    expect(steps.over(lower), steps);
  });

  group('sensors of a keymap', () {
    const layout = KeyboardLayout(
      'sensors',
      RowNode([
        LayoutChild.flex(KeySlot(KeyId('a')), 1),
        LayoutChild.flex(RegionSlot('pad'), 1),
      ]),
    );
    const key = KeyBinding(action: _a, label: 'a');
    const layer = KeyboardLayer(
      name: 'default',
      layoutId: 'sensors',
      bindings: {KeyId('a'): key},
      sensorBindings: {'pad': TouchpadBinding()},
    );

    KeyboardKeymap keymap(
      KeyboardLayer layer, [
      Map<String, KeyboardSensor> sensors = const {'pad': TouchpadSensor()},
    ]) => KeyboardKeymap(
      name: 'sensors',
      defaultLayerName: 'default',
      layouts: const {'sensors': layout},
      sensors: sensors,
      layers: {'default': layer},
    );

    Matcher rejectsWith(String message) => throwsA(
      isA<ArgumentError>().having(
        (error) => error.message,
        'message',
        contains(message),
      ),
    );

    test('a layer keeps its bindings in copyWith', () {
      expect(layer.copyWith().sensorBindings, layer.sensorBindings);
      final unbound = layer.copyWith(sensorBindings: const {});
      expect(unbound.sensorBindings, isEmpty);
      expect(layer, isNot(unbound));
      final bound = keymap(layer);
      expect(bound.copyWith().sensors, bound.sensors);
      expect(bound.copyWith(sensors: const {}), isNot(bound));
    });

    test('a layer may bind a sensor or leave it', () {
      expect(keymap(layer).validate, returnsNormally);
      expect(
        keymap(layer.copyWith(sensorBindings: const {})).validate,
        returnsNormally,
      );
    });

    test('a press key is a key without a slot', () {
      final pressable = layer.copyWith(
        bindings: const {KeyId('a'): key, _press: key},
        sensorBindings: const {'pad': MotionBinding.leftStick()},
      );
      expect(
        keymap(pressable, const {
          'pad': JoystickSensor(pressKey: _press),
        }).validate,
        returnsNormally,
      );
      expect(
        keymap(pressable, const {'pad': JoystickSensor()}).validate,
        throwsArgumentError,
      );
    });

    test('a sensor needs a region slot', () {
      expect(
        keymap(layer, const {
          'pad': TouchpadSensor(),
          'wheel': WheelSensor(),
        }).validate,
        rejectsWith('wheel'),
      );
    });

    test('a layer binds sensors that are installed', () {
      expect(keymap(layer, const {}).validate, rejectsWith('pad'));
    });
  });
}
