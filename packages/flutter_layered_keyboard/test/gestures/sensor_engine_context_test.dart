import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/sensor_kit.dart';
import 'package:flutter_test/flutter_test.dart';

/// A context made without the keyboard, as a host's own test would.
final class _FakeSensorContext extends SensorEngineContext {
  _FakeSensorContext({this.sensor = const DPadSensor(pressKeyId: 'center')});

  @override
  SensorBinding? currentBinding = const SensorBinding.none();

  @override
  final KeyboardSensor sensor;

  @override
  String get sensorId => 'dpad';

  final List<String> pressedKeys = [];
  final List<String> releasedKeys = [];
  final List<KeyboardAction> tappedActions = [];
  final List<SensorEvent> events = [];
  final List<KeyboardFeedbackEvent> feedbackEvents = [];
  final List<String> announcements = [];

  double? _storedValue;

  @override
  double? get storedValue => _storedValue;

  @override
  void storeValue(double value) => _storedValue = value;

  @override
  void pressKey(String keyId) => pressedKeys.add(keyId);

  @override
  void releaseKey(String keyId) => releasedKeys.add(keyId);

  @override
  void tapAction(KeyboardAction action) => tappedActions.add(action);

  @override
  void emit(SensorEvent event) => events.add(event);

  @override
  void feedback(KeyboardFeedbackEvent event) => feedbackEvents.add(event);

  @override
  DeviceOutput? get deviceOutput => null;

  @override
  KeyboardOutput get output => KeyboardOutput.textInput;

  @override
  DateTime Function() get clock =>
      () => DateTime(2020);

  @override
  void announce(String message) => announcements.add(message);
}

/// A custom engine that only works through the [SensorEngineContext]
/// facade.
final class _ProbeEngine extends SensorEngine {
  _ProbeEngine({required super.context});

  final List<String> steps = [];

  @override
  void onSequenceStart(SensorContact contact) =>
      steps.add('start:${contact.pointer}');

  @override
  void onPointerDown(SensorContact contact) =>
      steps.add('down:${contact.pointer}');

  @override
  void onPointerMove(SensorContact contact, SensorContact previous) =>
      steps.add('move:${contact.pointer}');

  @override
  void onPointerUp(SensorContact contact, {required bool isLast}) =>
      steps.add('up:${contact.pointer}:$isLast');

  @override
  void onPointerCancel(SensorContact contact, {required bool isLast}) =>
      steps.add('cancel:${contact.pointer}:$isLast');

  @override
  void onSequenceEnd() => steps.add('end');

  double? readValue(SensorBinding? binding) => storedValueOf(binding);

  void writeValue(SensorBinding? binding, double value) =>
      storeValueOf(binding, value);
}

SensorContact _contact({int pointer = 1}) => SensorContact(
  pointer: pointer,
  localPosition: Offset.zero,
  delta: Offset.zero,
  sensorRect: const Rect.fromLTWH(0, 0, 100, 100),
  timeStamp: Duration.zero,
);

void main() {
  group('SensorEngine on a plain context', () {
    test('runs a whole touch sequence', () {
      final context = _FakeSensorContext();
      final engine = _ProbeEngine(context: context);

      engine.down(_contact(), const SensorEnvironment());
      expect(engine.steps, ['start:1']);
      expect(engine.isSequenceActive, isTrue);
      expect(engine.binding, const SensorBinding.none());
      expect(engine.bindingLayerName, isNull);

      engine.move(
        _contact().at(const Offset(30, 30), delta: const Offset(30, 30)),
      );
      expect(engine.steps, ['start:1', 'move:1']);
      expect(engine.hasMoved, isTrue);

      engine.up(_contact());
      expect(engine.steps, ['start:1', 'move:1', 'up:1:true', 'end']);
      expect(engine.isSequenceActive, isFalse);

      engine.releaseAll();
      engine.dispose();
      expect(engine.isDisposed, isTrue);
    });

    test('keeps the binding the sequence began with', () {
      final context = _FakeSensorContext();
      final engine = _ProbeEngine(context: context);

      engine.down(_contact(), const SensorEnvironment());
      context.currentBinding = null;
      expect(engine.binding, const SensorBinding.none());
    });

    test('cancels a sequence and disposes', () {
      final context = _FakeSensorContext();
      final engine = _ProbeEngine(context: context);

      engine.down(_contact(), const SensorEnvironment());
      engine.cancel(_contact());
      expect(engine.steps, ['start:1', 'cancel:1:true', 'end']);

      engine.dispose();
      expect(engine.isDisposed, isTrue);
    });

    test('finishes a sequence', () {
      final context = _FakeSensorContext();
      final engine = _ProbeEngine(context: context);

      engine.down(_contact(), const SensorEnvironment());
      engine.finish();
      expect(engine.steps, ['start:1', 'end']);
      expect(engine.isSequenceActive, isFalse);
    });

    test('falls back for the sensor key and stored values', () {
      final context = _FakeSensorContext();
      final engine = _ProbeEngine(context: context);

      expect(engine.pressKeyBinding, isNull);
      engine.tapPressKey();
      expect(context.pressedKeys, ['center']);
      expect(context.releasedKeys, ['center']);

      expect(engine.readValue(null), isNull);
      engine.writeValue(null, 0.5);
      expect(context.storedValue, 0.5);
      expect(engine.readValue(null), 0.5);
    });

    test('a sensor without a press key taps nothing', () {
      final context = _FakeSensorContext(sensor: const DPadSensor());
      final engine = _ProbeEngine(context: context);

      engine.tapPressKey();
      expect(context.pressedKeys, isEmpty);
      expect(context.releasedKeys, isEmpty);
    });
  });
}
