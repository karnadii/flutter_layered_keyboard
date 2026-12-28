import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/sensor_kit.dart';
import 'package:flutter_test/flutter_test.dart';

import 'sensor_harness.dart';

const _id = 'custom';

const _layout = KeyboardLayout(
  'sensors',
  RowNode([LayoutChild.flex(SensorSlot(_id), 1)]),
);

/// An engine that reports its x as a value while a custom binding is on.
final class _TestEngine extends SensorEngine {
  _TestEngine({required super.context});

  double x = 0.5;

  @override
  bool canSwitch(SensorBinding? from, SensorBinding? to) => true;

  @override
  void onSequenceStart(SensorContact contact) => _move(contact);

  @override
  void onPointerMove(SensorContact contact, SensorContact previous) =>
      _move(contact);

  void _move(SensorContact contact) {
    final size = contact.sensorRect.size;
    if (size.width <= 0) return;
    x = (contact.localPosition.dx / size.width).clamp(0.0, 1.0);
    context.storeValue(x);
    if (context.currentBinding is CustomSensorBinding) {
      context.emit(SensorValueEvent(sensorId, value: x, isChanging: true));
    }
    notifyListeners();
  }

  @override
  void onSequenceEnd() {
    if (context.currentBinding is CustomSensorBinding) {
      context.emit(SensorValueEvent(sensorId, value: x, isChanging: false));
      context.emit(CustomSensorEvent(sensorId, id: 'done', data: x));
    }
  }

  @override
  SensorPressVisuals get visuals => SensorPressVisuals(value: x);
}

/// A context made outside the keyboard, as a test double would be.
final class _ForeignContext extends SensorEngineContext {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  group('custom sensors', () {
    test('a keymap accepts any binding on a custom sensor', () {
      CustomSensor sensor() => CustomSensor(
        createEngine: (context) => _TestEngine(context: context),
        buildFace: (context, details) => const SizedBox.shrink(),
      );
      for (final binding in <SensorBinding>[
        const CustomSensorBinding(id: 'anything'),
        const DirectionBinding.arrows(),
        const StepBinding(
          increase: KeyboardAction.character('a'),
          decrease: KeyboardAction.character('b'),
        ),
      ]) {
        Keymap(
          name: 'custom',
          layouts: const [_layout],
          sensors: {_id: sensor()},
          layers: [
            KeyboardLayer(
              name: 'base',
              layoutId: 'sensors',
              bindings: const {},
              sensorBindings: {_id: binding},
            ),
          ],
        ).validate();
      }
    });

    test('a custom binding validates on a built-in sensor', () {
      for (final sensor in <KeyboardSensor>[
        const TouchpadSensor(),
        const JoystickSensor(),
        const PointingStickSensor(),
        const DPadSensor(),
        const TriggerSensor(),
        const WheelSensor(),
        const RotaryEncoderSensor(),
        const KnobSensor(),
        const RadialMenuSensor(),
      ]) {
        expect(sensor.supports(const CustomSensorBinding(id: 'x')), isTrue);
      }
      const Keymap(
        name: 'custom-on-built-in',
        layouts: [_layout],
        sensors: {_id: TouchpadSensor()},
        layers: [
          KeyboardLayer(
            name: 'base',
            layoutId: 'sensors',
            bindings: {},
            sensorBindings: {_id: CustomSensorBinding(id: 'x')},
          ),
        ],
      ).validate();
    });

    test('custom bindings compare by id and data', () {
      const binding = CustomSensorBinding(id: 'xy', data: 3);
      expect(binding, const CustomSensorBinding(id: 'xy', data: 3));
      expect(
        binding.hashCode,
        const CustomSensorBinding(id: 'xy', data: 3).hashCode,
      );
      expect(binding, isNot(const CustomSensorBinding(id: 'xy', data: 4)));
      expect(binding, isNot(const CustomSensorBinding(id: 'yz', data: 3)));
    });

    test('custom events compare by sensor, id, data and layer', () {
      const event = CustomSensorEvent('pad', id: 'xy', data: 3);
      expect(event, const CustomSensorEvent('pad', id: 'xy', data: 3));
      expect(
        event.hashCode,
        const CustomSensorEvent('pad', id: 'xy', data: 3).hashCode,
      );
      expect(event, isNot(const CustomSensorEvent('pad', id: 'xy', data: 4)));
      expect(event, isNot(const CustomSensorEvent('pad', id: 'yz', data: 3)));
      expect(event, isNot(const CustomSensorEvent('other', id: 'xy', data: 3)));
      expect(
        event,
        isNot(
          const CustomSensorEvent('pad', id: 'xy', data: 3, layerName: 'fn'),
        ),
      );
    });

    test('a direction output needs the context the keyboard passes', () {
      expect(
        () => DirectionOutput(
          context: _ForeignContext(),
          defaultRepeat: DirectionRepeat.hold,
        ),
        throwsA(
          isA<StateError>().having(
            (error) => error.message,
            'message',
            contains('the keyboard passes'),
          ),
        ),
      );
    });

    testWidgets('a custom engine and face work like a built-in', (
      tester,
    ) async {
      final seen = <SensorFaceDetails>[];
      final events = <SensorEvent>[];
      final harness = await pumpSensorKeymap(
        tester,
        Keymap(
          name: 'custom',
          layouts: const [_layout],
          sensors: {
            _id: CustomSensor(
              createEngine: (context) => _TestEngine(context: context),
              buildFace: (context, details) {
                seen.add(details);
                return SizedBox(
                  key: const Key('custom-face'),
                  width: details.size.width,
                  height: details.size.height,
                );
              },
              semanticLabel: 'Test pad',
            ),
          },
          layers: const [
            KeyboardLayer(
              name: 'base',
              layoutId: 'sensors',
              bindings: {},
              sensorBindings: {_id: CustomSensorBinding(id: 'test')},
            ),
          ],
        ),
      );
      harness.controller.addSensorEventListener(events.add);
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.byKey(const Key('custom-face')), findsOneWidget);
      expect(find.bySemanticsLabel('Test pad'), findsOneWidget);
      expect(seen, isNotEmpty);
      expect(seen.last.engine, isA<_TestEngine>());
      expect(seen.last.size.width, greaterThan(0));

      final center = sensorCenter(tester, _id);
      final gesture = await tester.startGesture(center);
      await tester.pump();
      await gesture.moveBy(const Offset(60, 0));
      await tester.pump();
      expect(seen.any((details) => details.isPressed), isTrue);
      expect(
        events.whereType<SensorValueEvent>().map((event) => event.value),
        isNotEmpty,
      );

      await gesture.up();
      await tester.pump(const Duration(milliseconds: 100));
      expect(events.whereType<SensorValueEvent>().last.isChanging, isFalse);
      final custom = events.whereType<CustomSensorEvent>().single;
      expect(custom.sensorId, _id);
      expect(custom.id, 'done');
      expect(custom.data, isA<double>());
    });

    testWidgets('a custom sensor takes focus when it asks for it', (
      tester,
    ) async {
      final seen = <SensorFaceDetails>[];
      await pumpSensorKeymap(
        tester,
        Keymap(
          name: 'custom',
          layouts: const [_layout],
          sensors: {
            _id: CustomSensor(
              createEngine: (context) => _TestEngine(context: context),
              buildFace: (context, details) {
                seen.add(details);
                return const SizedBox(key: Key('custom-face'));
              },
              semanticLabel: 'Test pad',
            ),
          },
          layers: const [
            KeyboardLayer(
              name: 'base',
              layoutId: 'sensors',
              bindings: {},
              sensorBindings: {_id: CustomSensorBinding(id: 'test')},
            ),
          ],
        ),
        enableFocusNavigation: true,
      );
      await tester.pump(const Duration(milliseconds: 100));
      expect(seen.last.isFocused, isFalse);

      Focus.of(
        tester.element(find.byKey(const Key('custom-face'))),
      ).requestFocus();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(seen.last.isFocused, isTrue);
    });
  });
}
