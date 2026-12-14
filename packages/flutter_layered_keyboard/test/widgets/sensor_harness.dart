import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/src/controller/keyboard_runtime.dart';
import 'package:flutter_layered_keyboard/src/gestures/sensor_engines/sensor_engine.dart';
import 'package:flutter_test/flutter_test.dart';

import 'keyboard_harness.dart';

/// The id of the key that a [Control] presses.
const pressId = 'press';

/// A sensor with what it does on the layer that a test shows.
class Control {
  /// Creates a control that does [binding], and [press] when it is pressed.
  const Control(this.sensor, [this.binding, this.press]);

  /// The sensor to install.
  final KeyboardSensor sensor;

  /// What it does, or null for nothing.
  final SensorBinding? binding;

  /// The action of its press key, or null for none.
  final KeyboardAction? press;
}

/// [layout] under the id [id], keeping its tree.
KeyboardLayout _renamed(KeyboardLayout layout, String id) => layout.id == id
    ? layout
    : KeyboardLayout.validated(
        id,
        layout.root,
        pinnedRoot: layout.pinnedRoot,
        floatingSensors: layout.floatingSensors,
      );

/// A layer without keys on which the sensors do what [sensorBindings] says.
KeyboardLayer sensorLayer(
  String name, [
  Map<String, SensorBinding> sensorBindings = const {},
  Map<String, KeyBinding> bindings = const {},
]) => KeyboardLayer(
  name: name,
  layoutId: 'sensors',
  bindings: bindings,
  sensorBindings: sensorBindings,
);

/// A keymap with [layers] over [sensors] in [layout], which is `sensors`.
///
/// The first layer is the default one.
Keymap layeredSensorKeymap(
  KeyboardLayout layout,
  Map<String, KeyboardSensor> sensors,
  List<KeyboardLayer> layers,
) => Keymap(
  name: 'sensors',
  defaultLayerName: layers.first.name,
  layouts: [_renamed(layout, 'sensors')],
  sensors: sensors,
  layers: [for (final layer in layers) layer],
);

/// A pumped keyboard with its key events recorded.
class SensorHarness {
  /// Records the events of [controller].
  SensorHarness(this.controller) {
    controller.addKeyEventListener(keyEvents.add);
  }

  /// The controller driving the pumped keyboard.
  final LayeredKeyboardController controller;

  /// The engine of the sensor [id], or null when there is none.
  SensorEngine? engineFor(String id) =>
      KeyboardRuntime.of(controller).sensorEngines.engineFor(id);

  /// Every key event so far, oldest first.
  final List<LayeredKeyboardEvent> keyEvents = [];

  /// The key events since [mark].
  List<LayeredKeyboardEvent> keyEventsAfter(int mark) =>
      keyEvents.sublist(mark);

  /// The actions of the key taps since [mark].
  List<KeyboardAction> tappedActionsAfter(int mark) => keyEventsAfter(mark)
      .where((event) => event.type == LayeredKeyboardEventType.keyTap)
      .map((event) => event.effectiveAction)
      .toList();

  /// The actions of the key repeats since [mark].
  List<KeyboardAction> repeatedActionsAfter(int mark) => keyEventsAfter(mark)
      .where((event) => event.type == LayeredKeyboardEventType.keyRepeat)
      .map((event) => event.effectiveAction)
      .toList();
}

/// Pumps a keyboard with one layer of [controls] and a layer without a place for
/// them.
///
/// The plain layer is there to remove a sensor in the middle of a touch.
Future<SensorHarness> pumpSensorKeyboard(
  WidgetTester tester, {
  required KeyboardLayout layout,
  required Map<String, Control> controls,
  Map<String, KeyBinding> bindings = const {},
  KeyboardRepeatConfig repeatConfig = const KeyboardRepeatConfig(),
  KeyboardFeedback feedback = KeyboardFeedback.none,
  DeviceOutput? deviceOutput,
  KeyboardOutput? output,
  double width = 400,
  double? height,
  bool enableFocusNavigation = false,
  double textScale = 1,
  bool disableAnimations = false,
}) {
  final keymap = Keymap(
    name: 'sensors',
    defaultLayerName: 'default',
    layouts: [_renamed(layout, 'sensors'), _plainLayout],
    sensors: {
      for (final MapEntry(:key, :value) in controls.entries) key: value.sensor,
    },
    layers: [
      KeyboardLayer(
        name: 'default',
        layoutId: 'sensors',
        bindings: {
          ...bindings,
          for (final control in controls.values)
            if (control.press case final press?)
              control.sensor.pressKeyId!: KeyBinding(action: press),
        },
        sensorBindings: {
          for (final MapEntry(:key, :value) in controls.entries)
            key: ?value.binding,
        },
      ),
      const KeyboardLayer(name: 'plain', layoutId: 'plain', bindings: {}),
    ],
  );
  return pumpSensorKeymap(
    tester,
    keymap,
    repeatConfig: repeatConfig,
    feedback: feedback,
    deviceOutput: deviceOutput,
    output: output,
    width: width,
    height: height,
    enableFocusNavigation: enableFocusNavigation,
    textScale: textScale,
    disableAnimations: disableAnimations,
  );
}

/// Pumps a keyboard showing [keymap].
Future<SensorHarness> pumpSensorKeymap(
  WidgetTester tester,
  Keymap keymap, {
  KeyboardRepeatConfig repeatConfig = const KeyboardRepeatConfig(),
  KeyboardFeedback feedback = KeyboardFeedback.none,
  DeviceOutput? deviceOutput,
  KeyboardOutput? output,
  double width = 400,
  double? height,
  bool enableFocusNavigation = false,
  double textScale = 1,
  bool disableAnimations = false,
}) async {
  final controller = LayeredKeyboardController(
    keymap: keymap,
    repeatConfig: repeatConfig,
    deviceOutput: deviceOutput,
    output: output,
    // The test clock, so motion measured by the sensor engines follows
    // `tester.pump` instead of the wall clock.
    clock: () => tester.binding.clock.now(),
  );
  addTearDown(controller.dispose);
  final harness = SensorHarness(controller);
  await pumpHosted(
    tester,
    LayeredKeyboard(
      controller: controller,
      theme: KeyboardTheme.materialLight,
      feedback: feedback,
      sizing: KeyboardSizing.stretched(height: height),
      behavior: KeyboardBehavior(enableFocusNavigation: enableFocusNavigation),
    ),
    width: width,
    textScale: textScale,
    disableAnimations: disableAnimations,
  );
  return harness;
}

const _plainLayout = KeyboardLayout(
  'plain',
  RowNode([LayoutChild.flex(KeySlot('plainKey'), 1)]),
);

/// The box of sensor [id] in a pumped keyboard.
Finder sensorBox(String id) => find.byKey(ValueKey('sensor:$id'));

/// The centre of sensor [id].
Offset sensorCenter(WidgetTester tester, String id) =>
    tester.getCenter(sensorBox(id));
