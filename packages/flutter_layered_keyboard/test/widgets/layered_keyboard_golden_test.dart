import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/src/controller/keyboard_runtime.dart';
import 'package:material_ui/material_ui.dart';

import '../devices/fake_device_output.dart';
import '../keymaps/keypad_text_fixture.dart';

/// Allows minor cross-platform font anti-aliasing differences (e.g. macOS vs
/// Linux Skia) while still failing on real visual or layout regressions.
class _TolerantGoldenComparator extends LocalFileComparator {
  _TolerantGoldenComparator(super.testFile, {required this.threshold});

  final double threshold;

  @override
  Future<bool> compare(Uint8List imageBytes, Uri golden) async {
    final result = await GoldenFileComparator.compareLists(
      imageBytes,
      await getGoldenBytes(golden),
    );
    if (!result.passed && result.diffPercent <= threshold) {
      return true;
    }
    if (!result.passed) {
      final error = await generateFailureOutput(result, golden, basedir);
      throw FlutterError(error);
    }
    return true;
  }
}

const _gamepadLayout = KeyboardLayout(
  'gamepad',
  GridNode(
    columns: 3,
    rows: 3,
    cells: [
      GridCell(
        node: KeySlot('y', shape: KeyShape.ellipse()),
        column: 1,
        row: 0,
      ),
      GridCell(
        node: KeySlot('x', shape: KeyShape.ellipse()),
        column: 0,
        row: 1,
      ),
      GridCell(
        node: KeySlot('b', shape: KeyShape.ellipse()),
        column: 2,
        row: 1,
      ),
      GridCell(
        node: KeySlot('a', shape: KeyShape.ellipse()),
        column: 1,
        row: 2,
      ),
    ],
  ),
);

const _marksLayout = KeyboardLayout(
  'marks',
  RowNode([
    LayoutChild.flex(KeySlot('a'), 1),
    LayoutChild.flex(KeySlot('b'), 1),
    LayoutChild.flex(KeySlot('c'), 1),
    LayoutChild.flex(KeySlot('d'), 1),
  ]),
);

Keymap _marksKeymap() => Keymap(
  name: 'marks',
  defaultLayerName: 'default',
  layouts: const [_marksLayout],
  layers: [
    KeyboardLayer(
      name: 'default',
      layoutId: 'marks',
      bindings: {
        'a': KeyBinding.character('a'),
        'b': KeyBinding.character('b'),
        'c': KeyBinding.character('c'),
        'd': KeyBinding.character('d'),
      },
    ),
  ],
);

Keymap _gamepadKeymap() => Keymap(
  name: 'gamepad',
  defaultLayerName: 'default',
  layouts: const [_gamepadLayout],
  layers: [
    KeyboardLayer(
      name: 'default',
      layoutId: 'gamepad',
      bindings: {
        'y': KeyBinding.character('y', label: 'Y'),
        'x': KeyBinding.character('x', label: 'X'),
        'b': KeyBinding.character('b', label: 'B'),
        'a': KeyBinding.character('a', label: 'A'),
      },
    ),
  ],
);

const _canvasGamepadLayout = KeyboardLayout(
  'canvas-gamepad',
  CanvasNode(
    width: 8,
    height: 6,
    children: [
      // Shoulder buttons along the top.
      CanvasChild(
        KeySlot('l1', shape: KeyShape.stadium()),
        x: 0.3,
        y: 0.4,
        width: 3,
        height: 0.8,
      ),
      CanvasChild(
        KeySlot('r1', shape: KeyShape.stadium()),
        x: 4.7,
        y: 0.4,
        width: 3,
        height: 0.8,
      ),
      // D-pad cluster on the left.
      CanvasChild(
        KeySlot('up', shape: KeyShape.roundedRectangle()),
        x: 1.2,
        y: 2.4,
        width: 1,
        height: 1,
      ),
      CanvasChild(
        KeySlot('left', shape: KeyShape.roundedRectangle()),
        x: 0.2,
        y: 3.4,
        width: 1,
        height: 1,
      ),
      CanvasChild(
        KeySlot('right', shape: KeyShape.roundedRectangle()),
        x: 2.2,
        y: 3.4,
        width: 1,
        height: 1,
      ),
      CanvasChild(
        KeySlot('down', shape: KeyShape.roundedRectangle()),
        x: 1.2,
        y: 4.4,
        width: 1,
        height: 1,
      ),
      // Start and Select pills between the clusters.
      CanvasChild(
        KeySlot('select', shape: KeyShape.stadium()),
        x: 3.55,
        y: 3,
        width: 0.9,
        height: 0.6,
      ),
      CanvasChild(
        KeySlot('start', shape: KeyShape.stadium()),
        x: 3.55,
        y: 4,
        width: 0.9,
        height: 0.6,
      ),
      // Face buttons in a diamond on the right.
      CanvasChild(
        KeySlot('y', shape: KeyShape.ellipse()),
        x: 6,
        y: 2.4,
        width: 1,
        height: 1,
      ),
      CanvasChild(
        KeySlot('x', shape: KeyShape.ellipse()),
        x: 5,
        y: 3.4,
        width: 1,
        height: 1,
      ),
      CanvasChild(
        KeySlot('b', shape: KeyShape.ellipse()),
        x: 7,
        y: 3.4,
        width: 1,
        height: 1,
      ),
      CanvasChild(
        KeySlot('a', shape: KeyShape.ellipse()),
        x: 6,
        y: 4.4,
        width: 1,
        height: 1,
      ),
    ],
  ),
);

Keymap _canvasGamepadKeymap() => Keymap(
  name: 'canvas-gamepad',
  defaultLayerName: 'default',
  layouts: const [_canvasGamepadLayout],
  layers: [
    KeyboardLayer(
      name: 'default',
      layoutId: 'canvas-gamepad',
      bindings: {
        'l1': KeyBinding.character('q', label: 'L1'),
        'r1': KeyBinding.character('e', label: 'R1'),
        'up': const KeyBinding(action: KeyboardAction.arrowUp(), label: '↑'),
        'left': const KeyBinding(
          action: KeyboardAction.arrowLeft(),
          label: '←',
        ),
        'right': const KeyBinding(
          action: KeyboardAction.arrowRight(),
          label: '→',
        ),
        'down': const KeyBinding(
          action: KeyboardAction.arrowDown(),
          label: '↓',
        ),
        'select': KeyBinding.character(' ', label: 'SEL'),
        'start': KeyBinding.character(' ', label: 'START'),
        'y': KeyBinding.character('y', label: 'Y'),
        'x': KeyBinding.character('x', label: 'X'),
        'b': KeyBinding.character('b', label: 'B'),
        'a': KeyBinding.character('a', label: 'A'),
      },
    ),
  ],
);

const _touchpadSensorLayout = KeyboardLayout(
  'touchpad-sensor',
  CanvasNode(
    width: 8,
    height: 4,
    children: [
      // A large touchpad on the left.
      CanvasChild(
        SensorSlot('touchpad', shape: KeyShape.roundedRectangle(radius: 0.08)),
        x: 0.4,
        y: 0.4,
        width: 4.4,
        height: 3.2,
      ),
      // A few keys beside it.
      CanvasChild(
        KeySlot('up', shape: KeyShape.roundedRectangle()),
        x: 5.2,
        y: 0.4,
        width: 1.2,
        height: 1,
      ),
      CanvasChild(
        KeySlot('left', shape: KeyShape.roundedRectangle()),
        x: 5.2,
        y: 1.5,
        width: 0.55,
        height: 1,
      ),
      CanvasChild(
        KeySlot('right', shape: KeyShape.roundedRectangle()),
        x: 5.85,
        y: 1.5,
        width: 0.55,
        height: 1,
      ),
      CanvasChild(
        KeySlot('down', shape: KeyShape.roundedRectangle()),
        x: 5.2,
        y: 2.6,
        width: 1.2,
        height: 1,
      ),
    ],
  ),
);

Keymap _touchpadSensorKeymap() => const Keymap(
  name: 'touchpad-sensor',
  defaultLayerName: 'default',
  layouts: [_touchpadSensorLayout],
  layers: [
    KeyboardLayer(
      name: 'default',
      layoutId: 'touchpad-sensor',
      bindings: {
        'up': KeyBinding(action: KeyboardAction.arrowUp(), label: '↑'),
        'left': KeyBinding(action: KeyboardAction.arrowLeft(), label: '←'),
        'right': KeyBinding(action: KeyboardAction.arrowRight(), label: '→'),
        'down': KeyBinding(action: KeyboardAction.arrowDown(), label: '↓'),
      },
      sensorBindings: {'touchpad': TouchpadBinding()},
    ),
  ],
  sensors: {'touchpad': TouchpadSensor()},
);

const _stickSensorLayout = KeyboardLayout(
  'stick-sensors',
  CanvasNode(
    width: 8,
    height: 4,
    children: [
      CanvasChild(
        SensorSlot('joystick', shape: KeyShape.ellipse()),
        x: 0.3,
        y: 0.3,
        width: 3.2,
        height: 3.2,
      ),
      CanvasChild(
        SensorSlot('dpad', shape: KeyShape.roundedRectangle(radius: 0.1)),
        x: 3.9,
        y: 0.3,
        width: 3.2,
        height: 3.2,
      ),
      CanvasChild(KeySlot('a'), x: 6.9, y: 1.4, width: 1, height: 1.2),
      CanvasChild(
        SensorSlot('stick'),
        x: 7.15,
        y: 1.5,
        width: 0.6,
        height: 0.9,
      ),
    ],
  ),
);

Keymap _stickSensorKeymap() => const Keymap(
  name: 'stick-sensors',
  defaultLayerName: 'default',
  layouts: [_stickSensorLayout],
  layers: [
    KeyboardLayer(
      name: 'default',
      layoutId: 'stick-sensors',
      bindings: {
        'a': KeyBinding(action: KeyboardAction.character('a'), label: 'A'),
        'press': KeyBinding(action: KeyboardAction.enter()),
      },
      sensorBindings: {
        'joystick': MotionBinding.leftStick(),
        'dpad': DirectionBinding.arrows(),
        'stick': DirectionBinding.arrows(),
      },
    ),
  ],
  sensors: {
    'joystick': JoystickSensor(),
    'dpad': DPadSensor(pressKeyId: 'press'),
    'stick': PointingStickSensor(),
  },
);

const _controlSensorLayout = KeyboardLayout(
  'control-sensors',
  CanvasNode(
    width: 8,
    height: 4,
    children: [
      CanvasChild(
        SensorSlot(
          'triggerLeft',
          shape: KeyShape.roundedRectangle(radius: 0.3),
        ),
        x: 0.3,
        y: 0.3,
        width: 1.1,
        height: 3.4,
      ),
      CanvasChild(
        SensorSlot(
          'triggerRight',
          shape: KeyShape.roundedRectangle(radius: 0.3),
        ),
        x: 1.5,
        y: 0.3,
        width: 1.1,
        height: 3.4,
      ),
      CanvasChild(
        SensorSlot(
          'wheelVertical',
          shape: KeyShape.roundedRectangle(radius: 0.3),
        ),
        x: 2.7,
        y: 0.3,
        width: 1.1,
        height: 3.4,
      ),
      CanvasChild(
        SensorSlot(
          'wheelHorizontal',
          shape: KeyShape.roundedRectangle(radius: 0.3),
        ),
        x: 3.9,
        y: 0.3,
        width: 1.6,
        height: 1.4,
      ),
      CanvasChild(
        SensorSlot('hatEight', shape: KeyShape.ellipse()),
        x: 5.8,
        y: 0.3,
        width: 1.8,
        height: 1.8,
      ),
      CanvasChild(
        SensorSlot('throttle', shape: KeyShape.ellipse()),
        x: 5.8,
        y: 2.1,
        width: 1.8,
        height: 1.6,
      ),
    ],
  ),
);

Keymap _controlSensorKeymap() => const Keymap(
  name: 'control-sensors',
  defaultLayerName: 'default',
  layouts: [_controlSensorLayout],
  layers: [
    KeyboardLayer(
      name: 'default',
      layoutId: 'control-sensors',
      bindings: {},
      sensorBindings: {
        'triggerLeft': MotionBinding.leftTrigger(),
        'triggerRight': MotionBinding.rightTrigger(),
        'wheelVertical': MotionBinding.scroll(),
        'wheelHorizontal': StepBinding(
          increase: KeyboardAction.deviceKey(ConsumerKeys.volumeUp),
          decrease: KeyboardAction.deviceKey(ConsumerKeys.volumeDown),
        ),
        'hatEight': DirectionBinding.hat(),
        'throttle': MotionBinding.axes(y: AuxiliaryAxis.throttle),
      },
    ),
  ],
  sensors: {
    'triggerLeft': TriggerSensor(semanticLabel: 'Left trigger'),
    'triggerRight': TriggerSensor(
      axis: Axis.horizontal,
      semanticLabel: 'Right trigger',
    ),
    'wheelVertical': WheelSensor(semanticLabel: 'Vertical wheel'),
    'wheelHorizontal': WheelSensor(
      axis: Axis.horizontal,
      semanticLabel: 'Volume wheel',
    ),
    'hatEight': DPadSensor(directions: 8, semanticLabel: 'Eight-way pad'),
    'throttle': JoystickSensor(
      isSelfCentering: false,
      semanticLabel: 'Throttle',
    ),
  },
);

Keymap _valueSensorKeymap() => Keymap(
  name: 'value-sensors',
  defaultLayerName: 'default',
  layouts: const [
    KeyboardLayout(
      'value-sensors',
      ColumnNode([
        LayoutChild.flex(
          RowNode([
            LayoutChild.flex(SensorSlot('encoder'), 3),
            LayoutChild.flex(SensorSlot('knob'), 3),
            LayoutChild.flex(SensorSlot('fader'), 1.4),
            LayoutChild.flex(SensorSlot('steps'), 1.4),
          ]),
          3,
        ),
        LayoutChild.flex(
          RowNode([
            LayoutChild.flex(SensorSlot('balance'), 4),
            LayoutChild.flex(SensorSlot('pan'), 2),
          ]),
          1.3,
        ),
        LayoutChild.flex(
          RowNode([
            LayoutChild.flex(KeySlot('a'), 1),
            LayoutChild.flex(SensorSlot('keyEncoder', isKeySized: true), 1),
            LayoutChild.flex(KeySlot('b'), 1),
            LayoutChild.flex(SensorSlot('keyKnob', isKeySized: true), 1),
            LayoutChild.flex(KeySlot('c'), 1),
            LayoutChild.flex(SensorSlot('keySlider', isKeySized: true), 2),
          ]),
          1,
        ),
      ]),
    ),
  ],
  layers: [
    KeyboardLayer(
      name: 'default',
      layoutId: 'value-sensors',
      bindings: {
        for (final letter in ['a', 'b', 'c'])
          letter: KeyBinding.character(letter),
      },
    ),
  ],
  sensors: const {
    'encoder': RotaryEncoderSensor(label: 'JOG'),
    'knob': KnobSensor(steps: 11, initialValue: 7 / 11, label: 'VOL'),
    'fader': SliderSensor(initialValue: 0.7, label: 'A'),
    'steps': SliderSensor(steps: 5, initialValue: 0.4, label: 'B'),
    'balance': SliderSensor(
      axis: Axis.horizontal,
      initialValue: 0.75,
      originValue: 0.5,
    ),
    'pan': KnobSensor(initialValue: 0.3, originValue: 0.5),
    'keyEncoder': RotaryEncoderSensor(),
    'keyKnob': KnobSensor(initialValue: 0.6),
    'keySlider': SliderSensor(axis: Axis.horizontal, initialValue: 0.4),
  },
);

const _radialSensorLayout = KeyboardLayout(
  'radial-sensor',
  CanvasNode(
    width: 8,
    height: 4,
    children: [
      CanvasChild(
        SensorSlot('radial', shape: KeyShape.roundedRectangle(radius: 0.08)),
        x: 0.4,
        y: 0.4,
        width: 7.2,
        height: 3.2,
      ),
    ],
  ),
);

Keymap _radialSensorKeymap() => const Keymap(
  name: 'radial-sensor',
  defaultLayerName: 'default',
  layouts: [_radialSensorLayout],
  layers: [
    KeyboardLayer(
      name: 'default',
      layoutId: 'radial-sensor',
      bindings: {},
      sensorBindings: {
        'radial': RadialMenuBinding([
          RadialMenuItem(action: KeyboardAction.custom('copy'), label: 'Copy'),
          RadialMenuItem(
            action: KeyboardAction.custom('paste'),
            label: 'Paste',
          ),
          RadialMenuItem(action: KeyboardAction.custom('undo'), label: 'Undo'),
          RadialMenuItem(
            action: KeyboardAction.custom('selectAll'),
            label: 'Select all',
          ),
        ]),
      },
    ),
  ],
  sensors: {'radial': RadialMenuSensor(semanticLabel: 'Edit actions')},
);

/// A 60% ANSI layout: every row is fifteen units wide.
Keymap _ansiUnitsKeymap() => Keymap(
  name: 'ansi-units',
  defaultLayerName: 'base',
  layers: [
    KeyboardLayer.rows('base', [
      [
        const KeyBinding(
          action: KeyboardAction.dismissKeyboard(),
          label: 'Esc',
        ),
        for (var i = 0; i < 10; i++)
          KeyBinding.character(
            '1234567890'.split('')[i],
            shifted: r'!@#$%^&*()'.split('')[i],
          ),
        KeyBinding.character('-', shifted: '_'),
        KeyBinding.character('=', shifted: '+'),
        const RowSpan(KeyBinding.backspace(), 2),
      ],
      [
        const RowSpan(
          KeyBinding(action: KeyboardAction.tab(), label: 'Tab'),
          1.5,
        ),
        for (final letter in 'qwertyuiop'.split(''))
          KeyBinding.character(letter),
        KeyBinding.character('[', shifted: '{'),
        KeyBinding.character(']', shifted: '}'),
        RowSpan(KeyBinding.character(r'\', shifted: '|'), 1.5),
      ],
      [
        const RowSpan(
          KeyBinding(action: KeyboardAction.capsLock(), label: 'Caps'),
          1.75,
        ),
        for (final letter in 'asdfghjkl'.split(''))
          KeyBinding.character(letter),
        KeyBinding.character(';', shifted: ':'),
        KeyBinding.character("'", shifted: '"'),
        const RowSpan(KeyBinding.enter(), 2.25),
      ],
      [
        const RowSpan(KeyBinding.shift(), 2.25),
        for (final letter in 'zxcvbnm'.split('')) KeyBinding.character(letter),
        KeyBinding.character(',', shifted: '<'),
        KeyBinding.character('.', shifted: '>'),
        KeyBinding.character('/', shifted: '?'),
        const RowSpan(KeyBinding.shift(), 2.75),
      ],
      [
        RowSpan(KeyBinding.modifier(ModifierType.ctrl, label: 'Ctrl'), 1.25),
        RowSpan(KeyBinding.modifier(ModifierType.meta, label: 'Win'), 1.25),
        RowSpan(KeyBinding.modifier(ModifierType.alt, label: 'Alt'), 1.25),
        const RowSpan(KeyBinding.space(), 6.25),
        RowSpan(KeyBinding.modifier(ModifierType.alt, label: 'Alt'), 1.25),
        RowSpan(KeyBinding.modifier(ModifierType.meta, label: 'Win'), 1.25),
        const RowSpan(
          KeyBinding(action: KeyboardAction.custom('menu'), label: 'Menu'),
          1.25,
        ),
        RowSpan(KeyBinding.modifier(ModifierType.ctrl, label: 'Ctrl'), 1.25),
      ],
    ]),
  ],
);

/// One ANSI number row, with shifted pairs and one key with alternates.
Keymap _ansiRowKeymap() => Keymap(
  name: 'ansi-row',
  defaultLayerName: 'base',
  layers: [
    KeyboardLayer.rows('base', [
      [
        KeyBinding.character('`', shifted: '~'),
        KeyBinding.character('1', shifted: '!'),
        KeyBinding.character(
          '2',
          shifted: '@',
          alternates: const [
            KeyAlternate(action: KeyboardAction.character('@'), label: '@'),
          ],
        ),
        KeyBinding.character('3', shifted: '#'),
        KeyBinding.character('4', shifted: r'$'),
        KeyBinding.character('5', shifted: '%'),
        KeyBinding.character('6', shifted: '^'),
        KeyBinding.character('7', shifted: '&'),
        KeyBinding.character('8', shifted: '*'),
        KeyBinding.character('9', shifted: '('),
        KeyBinding.character('0', shifted: ')'),
        KeyBinding.character('-', shifted: '_'),
        KeyBinding.character('=', shifted: '+'),
        const RowSpan(KeyBinding.backspace(), 2),
      ],
    ]),
  ],
);

Keymap _arrowClusterKeymap() => Keymap(
  name: 'arrows',
  defaultLayerName: 'default',
  layers: [
    KeyboardLayer.rows('default', [
      [
        KeyBinding.character('q'),
        KeyBinding.character('w'),
        KeyBinding.character('e'),
        KeyBinding.character('r'),
        KeyBinding.character('t'),
      ],
      [
        const RowSpan(KeyBinding.space(label: 'space'), 1.5),
        const RowGap(flex: 0.5),
        const KeyBinding(action: KeyboardAction.arrowLeft(), label: '←'),
        const RowSplit.vertical([
          KeyBinding(action: KeyboardAction.arrowUp(), label: '↑'),
          KeyBinding(action: KeyboardAction.arrowDown(), label: '↓'),
        ]),
        const KeyBinding(action: KeyboardAction.arrowRight(), label: '→'),
      ],
    ]),
  ],
);

void main() {
  const surfaceSize = Size(400, 400);
  late GoldenFileComparator previousComparator;

  setUpAll(() {
    previousComparator = goldenFileComparator;
    goldenFileComparator = _TolerantGoldenComparator(
      Uri.file('test/widgets/layered_keyboard_golden_test.dart'),
      threshold: 0.015,
    );
  });

  tearDownAll(() {
    goldenFileComparator = previousComparator;
  });

  Future<LayeredKeyboardController> pumpKeyboard(
    WidgetTester tester, {
    KeyboardTheme? theme,
    bool showPressPopups = false,
    bool enableHapticFeedback = false,
    String? spacebarLabel,
    double? height,
    LayeredKeyboardController? controller,
    Map<String, KeyboardPanel> panels = const {},
    KeyboardInteraction interaction = KeyboardInteraction.typing,
    ValueChanged<KeySelection>? onKeySelected,
    KeyMarks? marks,
  }) async {
    final c =
        controller ?? LayeredKeyboardController(keymap: UsEnKeymap.standard);
    addTearDown(c.dispose);

    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        home: Scaffold(
          body: Center(
            child: SizedBox.fromSize(
              size: surfaceSize,
              child: LayeredKeyboard(
                controller: c,
                theme: theme,
                sizing: KeyboardSizing.stretched(height: height),
                panels: panels,
                behavior: KeyboardBehavior(showPressPopups: showPressPopups),
                interaction: interaction,
                onKeySelected: onKeySelected,
                marks: marks,
                feedback: enableHapticFeedback
                    ? const KeyboardHapticFeedback()
                    : KeyboardFeedback.none,
                spacebarLabel: spacebarLabel,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return c;
  }

  testWidgets('materialLight keyboard golden', (tester) async {
    await pumpKeyboard(
      tester,
      theme: KeyboardTheme.materialLight,
      spacebarLabel: 'English (US)',
    );
    await expectLater(
      find.byType(LayeredKeyboard),
      matchesGoldenFile('../goldens/layered_keyboard_gboard_light.png'),
    );
  });

  testWidgets('materialDark keyboard golden', (tester) async {
    await pumpKeyboard(
      tester,
      theme: KeyboardTheme.materialDark,
      spacebarLabel: 'English (US)',
    );
    await expectLater(
      find.byType(LayeredKeyboard),
      matchesGoldenFile('../goldens/layered_keyboard_gboard_dark.png'),
    );
  });

  testWidgets('key marks golden', (tester) async {
    final controller = LayeredKeyboardController(keymap: _marksKeymap());
    final marks = KeyMarks({
      'a': const KeyMark.success(),
      'b': const KeyMark.warning(),
      'c': const KeyMark.selected(),
      'd': const KeyMark.muted(),
    });
    await pumpKeyboard(
      tester,
      controller: controller,
      theme: KeyboardTheme.materialLight,
      marks: marks,
    );
    controller.showPressed('b', isPressed: true);
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(LayeredKeyboard),
      matchesGoldenFile('../goldens/layered_keyboard_marks.png'),
    );
  });

  testWidgets('select mode golden', (tester) async {
    final marks = KeyMarks({'b': const KeyMark.selected()});
    await pumpKeyboard(
      tester,
      controller: LayeredKeyboardController(keymap: _marksKeymap()),
      theme: KeyboardTheme.materialLight,
      interaction: KeyboardInteraction.select,
      onKeySelected: (_) {},
      marks: marks,
    );
    await expectLater(
      find.byType(LayeredKeyboard),
      matchesGoldenFile('../goldens/layered_keyboard_select_mode.png'),
    );
  });

  testWidgets('ANSI at true units golden', (tester) async {
    // Nearly every pixel row here crosses a glyph, so the macOS and Linux
    // antialiasing of glyph edges alone differs by about 4%. Key geometry
    // differences still exceed this.
    final sharedComparator = goldenFileComparator;
    goldenFileComparator = _TolerantGoldenComparator(
      Uri.file('test/widgets/layered_keyboard_golden_test.dart'),
      threshold: 0.06,
    );
    addTearDown(() => goldenFileComparator = sharedComparator);
    tester.view.physicalSize = const Size(600, 200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final keymap = _ansiUnitsKeymap();
    final controller = LayeredKeyboardController(keymap: keymap);
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        home: Scaffold(
          body: KeymapView(
            keymap: keymap,
            controller: controller,
            theme: KeyboardTheme.materialLight,
            sizing: const KeyboardSizing.units(unitSize: 40),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(KeymapView),
      matchesGoldenFile('../goldens/layered_keyboard_ansi_units.png'),
    );
  });

  for (final (name, layout) in [
    ('phone', const KeyLegendLayout.phone()),
    ('top_left', const KeyLegendLayout.topLeft()),
    ('stacked', const KeyLegendLayout.stacked()),
    (
      'stacked_center',
      const KeyLegendLayout.stacked(align: KeyLegendAlignment.center),
    ),
    ('centered', const KeyLegendLayout.centered()),
  ]) {
    testWidgets('legend layout $name golden', (tester) async {
      tester.view.physicalSize = const Size(600, 140);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final keymap = _ansiRowKeymap();
      final controller = LayeredKeyboardController(keymap: keymap);
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          home: Scaffold(
            body: KeymapView(
              keymap: keymap,
              controller: controller,
              theme: KeyboardTheme.materialLight.copyWith(legendLayout: layout),
              sizing: const KeyboardSizing.units(unitSize: 40),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(KeymapView),
        matchesGoldenFile('../goldens/layered_keyboard_legends_$name.png'),
      );
    });
  }

  testWidgets('letters cut around a pointing stick golden', (tester) async {
    await pumpKeyboard(
      tester,
      controller: LayeredKeyboardController(
        keymap: UsEnKeymap.build(pointingStick: PointingStickPlacement.ghvb),
      ),
      theme: KeyboardTheme.materialLight,
      spacebarLabel: 'English (US)',
    );
    await expectLater(
      find.byType(LayeredKeyboard),
      matchesGoldenFile('../goldens/layered_keyboard_us_en_pointing_stick.png'),
    );
  });

  testWidgets('shifted uppercase state golden', (tester) async {
    final controller = await pumpKeyboard(
      tester,
      theme: KeyboardTheme.materialLight,
    );
    KeyboardRuntime.of(
      controller,
    ).tapBinding(const KeyBinding(action: KeyboardAction.shift(), label: '⇧'));
    await tester.pumpAndSettle();
    expect(controller.isShifted, isTrue);
    expect(find.text('Q'), findsOneWidget);
    await expectLater(
      find.byType(LayeredKeyboard),
      matchesGoldenFile('../goldens/layered_keyboard_shifted.png'),
    );
  });

  testWidgets('symbols layer golden', (tester) async {
    final controller = await pumpKeyboard(
      tester,
      theme: KeyboardTheme.materialLight,
    );
    KeyboardRuntime.of(controller).tapBinding(
      const KeyBinding(
        action: KeyboardAction.layerTo('symbols'),
        label: '?123',
      ),
    );
    await tester.pumpAndSettle();
    expect(controller.currentLayerName, 'symbols');
    await expectLater(
      find.byType(LayeredKeyboard),
      matchesGoldenFile('../goldens/layered_keyboard_symbols.png'),
    );
  });

  for (final (name, theme) in [
    ('light', KeyboardTheme.materialLight),
    ('dark', KeyboardTheme.materialDark),
  ]) {
    testWidgets('phone keypad $name golden', (tester) async {
      final controller = LayeredKeyboardController(
        keymap: KeypadTextKeymap.standard,
      );
      await pumpKeyboard(tester, controller: controller, theme: theme);
      await expectLater(
        find.byType(LayeredKeyboard),
        matchesGoldenFile('../goldens/layered_keyboard_keypad_$name.png'),
      );
    });
  }

  testWidgets('gamepad of round keys golden', (tester) async {
    final controller = LayeredKeyboardController(keymap: _gamepadKeymap());
    await pumpKeyboard(
      tester,
      controller: controller,
      theme: KeyboardTheme.materialLight,
      height: surfaceSize.height,
    );
    await expectLater(
      find.byType(LayeredKeyboard),
      matchesGoldenFile('../goldens/layered_keyboard_gamepad.png'),
    );
  });

  testWidgets('free-position gamepad golden', (tester) async {
    final controller = LayeredKeyboardController(
      keymap: _canvasGamepadKeymap(),
    );
    await pumpKeyboard(
      tester,
      controller: controller,
      theme: KeyboardTheme.materialLight,
      height: surfaceSize.height,
    );
    await expectLater(
      find.byType(LayeredKeyboard),
      matchesGoldenFile('../goldens/layered_keyboard_canvas_gamepad.png'),
    );
  });

  testWidgets('mac-style arrow cluster golden', (tester) async {
    final controller = LayeredKeyboardController(keymap: _arrowClusterKeymap());
    await pumpKeyboard(
      tester,
      controller: controller,
      theme: KeyboardTheme.materialLight,
    );
    await expectLater(
      find.byType(LayeredKeyboard),
      matchesGoldenFile('../goldens/layered_keyboard_arrow_cluster.png'),
    );
  });

  testWidgets('open panel with keys below golden', (tester) async {
    final controller = await pumpKeyboard(
      tester,
      theme: KeyboardTheme.materialLight,
      height: surfaceSize.height,
      panels: {
        'symbols': KeyboardPanel(
          keyLayerName: 'default',
          builder: (context, panel) => ColoredBox(
            color: panel.theme.backgroundColor,
            child: Center(
              child: Text(
                'Symbols',
                style: TextStyle(
                  color: panel.theme.textColor,
                  fontSize: 24,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ),
      },
    );
    controller.panels.open('symbols');
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(LayeredKeyboard),
      matchesGoldenFile('../goldens/layered_keyboard_panel.png'),
    );
  });

  testWidgets('touchpad sensor golden', (tester) async {
    final devices = FakeDeviceOutput(mouseButtons: 3);
    addTearDown(devices.dispose);
    final controller = LayeredKeyboardController(
      keymap: _touchpadSensorKeymap(),
      deviceOutput: devices,
    );
    await pumpKeyboard(
      tester,
      controller: controller,
      theme: KeyboardTheme.materialLight,
      height: surfaceSize.height,
    );
    await expectLater(
      find.byType(LayeredKeyboard),
      matchesGoldenFile('../goldens/layered_keyboard_touchpad_region.png'),
    );
  });

  testWidgets('joystick, D-pad and pointing stick sensors golden', (
    tester,
  ) async {
    final devices = FakeDeviceOutput(hasGamepad: true);
    addTearDown(devices.dispose);
    final controller = LayeredKeyboardController(
      keymap: _stickSensorKeymap(),
      deviceOutput: devices,
    );
    await pumpKeyboard(
      tester,
      controller: controller,
      theme: KeyboardTheme.materialLight,
      height: surfaceSize.height,
    );
    await expectLater(
      find.byType(LayeredKeyboard),
      matchesGoldenFile('../goldens/layered_keyboard_stick_regions.png'),
    );
  });

  testWidgets('trigger, wheel, 8-way D-pad and throttle sensors golden', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final devices = FakeDeviceOutput(
      mouseButtons: 3,
      hasHorizontalWheel: true,
      hasGamepad: true,
      auxiliaryAxes: {
        AuxiliaryAxis.throttle: (min: 0.0, max: 1.0, restingValue: 0.0),
      },
    );
    addTearDown(devices.dispose);
    final controller = LayeredKeyboardController(
      keymap: _controlSensorKeymap(),
      deviceOutput: devices,
    );
    await pumpKeyboard(
      tester,
      controller: controller,
      theme: KeyboardTheme.materialLight,
      height: surfaceSize.height,
    );

    Rect sensorRect(String id) =>
        tester.getRect(find.byKey(ValueKey('sensor:$id')));
    final triggerLeft = sensorRect('triggerLeft');
    final triggerRight = sensorRect('triggerRight');
    final wheelVertical = sensorRect('wheelVertical');
    final wheelHorizontal = sensorRect('wheelHorizontal');
    final hat = sensorRect('hatEight');
    final throttle = sensorRect('throttle');

    final gestures = <TestGesture>[];
    Future<void> hold(int pointer, Offset from, Offset to) async {
      final gesture = await tester.startGesture(from, pointer: pointer);
      await tester.pump();
      await gesture.moveTo(to);
      await tester.pump();
      gestures.add(gesture);
    }

    await hold(
      1,
      triggerLeft.bottomCenter - const Offset(0, 6),
      triggerLeft.center - Offset(0, triggerLeft.height * 0.2),
    );
    await hold(
      2,
      triggerRight.centerLeft + const Offset(6, 0),
      triggerRight.center + Offset(triggerRight.width * 0.15, 0),
    );
    await hold(
      3,
      wheelVertical.center,
      wheelVertical.center - const Offset(0, 30),
    );
    await hold(
      4,
      wheelHorizontal.center,
      wheelHorizontal.center + const Offset(14, 0),
    );
    await hold(5, hat.center, hat.center + const Offset(20, -20));
    await hold(6, throttle.center, throttle.center + const Offset(0, 20));

    await expectLater(
      find.byType(LayeredKeyboard),
      matchesGoldenFile('../goldens/layered_keyboard_control_regions.png'),
    );

    for (final gesture in gestures) {
      await gesture.up();
    }
    await tester.pumpAndSettle();
  });

  for (final (name, theme) in [
    ('light', KeyboardTheme.materialLight),
    ('dark', KeyboardTheme.materialDark),
  ]) {
    testWidgets('knob, slider and encoder sensors $name golden', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(400, 400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final devices = FakeDeviceOutput(mouseButtons: 3);
      addTearDown(devices.dispose);
      await pumpKeyboard(
        tester,
        controller: LayeredKeyboardController(
          keymap: _valueSensorKeymap(),
          deviceOutput: devices,
        ),
        theme: theme,
        height: 300,
      );
      await expectLater(
        find.byType(LayeredKeyboard),
        matchesGoldenFile(
          '../goldens/layered_keyboard_value_regions_$name.png',
        ),
      );
    });
  }

  testWidgets('open radial menu golden', (tester) async {
    tester.view.physicalSize = const Size(400, 400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final controller = LayeredKeyboardController(keymap: _radialSensorKeymap());
    await pumpKeyboard(
      tester,
      controller: controller,
      theme: KeyboardTheme.materialLight,
      height: surfaceSize.height,
    );
    final centre = tester.getCenter(
      find.byKey(const ValueKey('sensor:radial')),
    );
    final gesture = await tester.startGesture(centre);
    await tester.pump();
    await gesture.moveBy(const Offset(-40, -70));
    await tester.pumpAndSettle();

    expect(find.byKey(LayeredKeyboardWidgetKeys.radialMenu), findsOneWidget);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('../goldens/layered_keyboard_radial_menu.png'),
    );

    await gesture.up();
    await tester.pumpAndSettle();
  });

  group('radial menu button among the keys', () {
    const binding = RadialMenuBinding([
      RadialMenuItem(action: KeyboardAction.undo(), label: 'Undo'),
      RadialMenuItem(action: KeyboardAction.redo(), label: 'Redo'),
    ]);

    Keymap between(
      List<String> letters,
      RadialMenuSensor sensor, [
      Keymap? keymap,
    ]) => (keymap ?? UsEnKeymap.standard).withFloatingSensor(
      FloatingSensor(
        letters.join(),
        between: [for (final letter in letters) letter],
        size: 0.8,
      ),
      sensor,
      binding: binding,
    );

    for (final (name, theme) in [
      ('light', KeyboardTheme.materialLight),
      ('dark', KeyboardTheme.materialDark),
    ]) {
      testWidgets('between keys golden, $name', (tester) async {
        // Three dots, an icon and a label, on a corner and on an edge.
        final keymap = between(
          ['j', 'm'],
          const RadialMenuSensor(label: 'Fn'),
          between(
            ['f', 'g', 'c', 'v'],
            const RadialMenuSensor(icon: KeyboardIcons.language),
            between(['a', 's', 'z'], const RadialMenuSensor()),
          ),
        );
        await pumpKeyboard(
          tester,
          controller: LayeredKeyboardController(keymap: keymap),
          theme: theme,
        );
        await expectLater(
          find.byType(LayeredKeyboard),
          matchesGoldenFile(
            '../goldens/layered_keyboard_radial_between_$name.png',
          ),
        );
      });

      testWidgets('as keys golden, $name', (tester) async {
        final keymap = Keymap(
          name: 'radial-keys',
          defaultLayerName: 'default',
          sensors: const {
            'dots': RadialMenuSensor(),
            'icon': RadialMenuSensor(icon: KeyboardIcons.language),
            'label': RadialMenuSensor(label: 'Fn'),
          },
          layers: [
            KeyboardLayer.rows(
              'default',
              [
                [
                  KeyBinding.character('a'),
                  const RowSensor('dots'),
                  const KeyBinding(
                    action: KeyboardAction.backspace(),
                    icon: KeyboardIcons.backspace,
                  ),
                  const RowSensor('icon'),
                  KeyBinding.character('b'),
                  const RowSensor('label'),
                  KeyBinding.character('c'),
                ],
              ],
              sensorBindings: const {
                'dots': binding,
                'icon': binding,
                'label': binding,
              },
            ),
          ],
        );
        await pumpKeyboard(
          tester,
          controller: LayeredKeyboardController(keymap: keymap),
          theme: theme,
        );
        await expectLater(
          find.byType(LayeredKeyboard),
          matchesGoldenFile(
            '../goldens/layered_keyboard_radial_keys_$name.png',
          ),
        );
      });
    }
  });

  for (final (name, theme) in [
    ('light', KeyboardTheme.materialLight),
    ('dark', KeyboardTheme.materialDark),
  ]) {
    testWidgets('toolbar buttons golden $name', (tester) async {
      final controller = LayeredKeyboardController(keymap: UsEnKeymap.standard);
      addTearDown(controller.dispose);
      KeyboardToolbarItem item(
        String label, {
        bool isEnabled = true,
        bool isSelected = false,
        bool isProminent = false,
      }) => KeyboardToolbarItem(
        semanticLabel: label,
        icon: KeyboardIcons.mic,
        isEnabled: isEnabled,
        isSelected: isSelected,
        isProminent: isProminent,
        onPressed: () {},
      );

      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          home: Scaffold(
            body: Center(
              child: SizedBox.fromSize(
                size: surfaceSize,
                child: LayeredKeyboard(
                  controller: controller,
                  theme: theme,
                  feedback: KeyboardFeedback.none,
                  toolbar: KeyboardToolbar(
                    tabs: const [
                      KeyboardToolbarTab.layer('default', label: 'ABC'),
                      KeyboardToolbarTab.layer('symbols', label: '?!'),
                    ],
                    items: [
                      item('Ordinary'),
                      item('Off', isEnabled: false),
                      item('On', isSelected: true),
                      item('Prominent', isProminent: true),
                      item('Prominent on', isProminent: true, isSelected: true),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await expectLater(
        find.byType(LayeredKeyboard),
        matchesGoldenFile('../goldens/layered_keyboard_toolbar_$name.png'),
      );
    });
  }

  testWidgets('suggestion strip golden', (tester) async {
    final text = TextEditingController(text: 'hel')
      ..selection = const TextSelection.collapsed(offset: 3);
    addTearDown(text.dispose);
    final target = TextEditingControllerTarget(text);
    addTearDown(target.dispose);
    final controller = LayeredKeyboardController(keymap: UsEnKeymap.standard);
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        home: Scaffold(
          body: Center(
            child: SizedBox.fromSize(
              size: surfaceSize,
              child: LayeredKeyboard(
                controller: controller,
                theme: KeyboardTheme.materialLight,
                feedback: KeyboardFeedback.none,
                suggestionProvider: const _ThreeSuggestionProvider(),
                suggestionTarget: target,
                toolbar: const KeyboardToolbar(
                  tabs: [KeyboardToolbarTab.layer('default', label: 'ABC')],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(SuggestionStrip), findsOneWidget);
    await expectLater(
      find.byType(LayeredKeyboard),
      matchesGoldenFile('../goldens/layered_keyboard_suggestion_strip.png'),
    );
  });

  testWidgets('rotated cluster golden', (tester) async {
    await pumpKeyboard(
      tester,
      controller: LayeredKeyboardController(keymap: _rotatedClusterKeymap()),
      theme: KeyboardTheme.materialLight,
      height: surfaceSize.height,
    );
    await expectLater(
      find.byType(LayeredKeyboard),
      matchesGoldenFile('../goldens/layered_keyboard_rotated_cluster.png'),
    );
  });

  testWidgets('hexagon tessellation golden', (tester) async {
    tester.view.physicalSize = const Size(170, 105);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await _pumpPolygonGolden(
      tester,
      _tessellationKeymap(Tessellations.hexagons(rows: 2, columns: 3), 6),
    );
    await expectLater(
      find.byType(KeymapView),
      matchesGoldenFile('../goldens/layered_keyboard_hexagons.png'),
    );
  });

  testWidgets('triangle tessellation golden', (tester) async {
    tester.view.physicalSize = const Size(130, 95);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await _pumpPolygonGolden(
      tester,
      _tessellationKeymap(Tessellations.triangles(rows: 2, columns: 4), 8),
    );
    await expectLater(
      find.byType(KeymapView),
      matchesGoldenFile('../goldens/layered_keyboard_triangles.png'),
    );
  });

  testWidgets('ISO enter polygon golden', (tester) async {
    tester.view.physicalSize = const Size(130, 105);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await _pumpPolygonGolden(tester, _isoEnterKeymap());
    await expectLater(
      find.byType(KeymapView),
      matchesGoldenFile('../goldens/layered_keyboard_iso_enter.png'),
    );
  });

  testWidgets('rotated cluster with upright labels golden', (tester) async {
    await pumpKeyboard(
      tester,
      controller: LayeredKeyboardController(
        keymap: _rotatedClusterKeymap(uprightLabels: true),
      ),
      theme: KeyboardTheme.materialLight,
      height: surfaceSize.height,
    );
    await expectLater(
      find.byType(LayeredKeyboard),
      matchesGoldenFile(
        '../goldens/layered_keyboard_rotated_upright_labels.png',
      ),
    );
  });

  testWidgets('key group ABXY plate golden', (tester) async {
    tester.view.physicalSize = const Size(60, 60);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await _pumpPolygonGolden(tester, _groupKeymap(_groupAbxyLayout()));
    await expectLater(
      find.byType(KeymapView),
      matchesGoldenFile('../goldens/layered_keyboard_group_abxy.png'),
    );
  });

  testWidgets('key group partitioned D-pad golden', (tester) async {
    tester.view.physicalSize = const Size(60, 60);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await _pumpPolygonGolden(tester, _groupKeymap(_groupDpadLayout()));
    await expectLater(
      find.byType(KeymapView),
      matchesGoldenFile('../goldens/layered_keyboard_group_dpad.png'),
    );
  });

  testWidgets('key group marks golden', (tester) async {
    tester.view.physicalSize = const Size(60, 60);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await _pumpPolygonGolden(
      tester,
      _groupKeymap(_groupDpadLayout()),
      marks: KeyMarks({'dpad': const KeyMark.selected()}),
    );
    await expectLater(
      find.byType(KeymapView),
      matchesGoldenFile('../goldens/layered_keyboard_group_marks.png'),
    );
  });

  testWidgets('key group inverted-T golden', (tester) async {
    tester.view.physicalSize = const Size(150, 105);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await _pumpPolygonGolden(tester, _groupKeymap(_groupInvertedTLayout()));
    await expectLater(
      find.byType(KeymapView),
      matchesGoldenFile('../goldens/layered_keyboard_group_inverted_t.png'),
    );
  });
}

/// Four keys turned 25 degrees about their shared centre.
CanvasNode _rotatedCluster({bool uprightLabels = false}) => CanvasNode.fitted([
  for (final (id, x, y) in [
    ('a', 1.0, 1.0),
    ('b', 2.0, 1.0),
    ('c', 1.0, 2.0),
    ('d', 2.0, 2.0),
  ])
    CanvasChild(
      KeySlot(id),
      x: x,
      y: y,
      width: 1,
      height: 1,
      rotation: 25,
      pivot: const Offset(2, 2),
      isLabelUpright: uprightLabels,
    ),
], padding: 0.5);

Keymap _rotatedClusterKeymap({bool uprightLabels = false}) => Keymap(
  name: 'rotated-cluster',
  defaultLayerName: 'default',
  layouts: [
    KeyboardLayout(
      'rotated-cluster',
      _rotatedCluster(uprightLabels: uprightLabels),
    ),
  ],
  layers: [
    KeyboardLayer(
      name: 'default',
      layoutId: 'rotated-cluster',
      bindings: {
        for (final id in ['a', 'b', 'c', 'd'])
          id: KeyBinding.character(id, label: id.toUpperCase()),
      },
    ),
  ],
);

/// One blank-labelled key per member of a key group layout, so the golden
/// is pure plate and shape.
Keymap _groupKeymap(KeyboardLayout layout) => Keymap(
  name: layout.id,
  defaultLayerName: 'default',
  layouts: [layout],
  layers: [
    KeyboardLayer(
      name: 'default',
      layoutId: layout.id,
      bindings: {
        for (final id in layout.keyIds) id: KeyBinding.character(id, label: ''),
      },
    ),
  ],
);

KeyboardLayout _groupAbxyLayout() => KeyboardLayout(
  'group-abxy',
  KeyGroups.diamond(id: 'face', top: 'y', right: 'b', bottom: 'a', left: 'x'),
);

KeyboardLayout _groupDpadLayout() => KeyboardLayout(
  'group-dpad',
  KeyGroups.dPad(id: 'dpad', center: 'dpad.press'),
);

KeyboardLayout _groupInvertedTLayout() =>
    KeyboardLayout('group-inverted-t', KeyGroups.invertedT(id: 'arrows'));

/// Pumps [keymap] at true units, small enough that its golden stays small.
Future<void> _pumpPolygonGolden(
  WidgetTester tester,
  Keymap keymap, {
  KeyMarks? marks,
}) async {
  final controller = LayeredKeyboardController(keymap: keymap);
  addTearDown(controller.dispose);
  addTearDown(() => marks?.dispose());
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      home: KeymapView(
        keymap: keymap,
        controller: controller,
        theme: KeyboardTheme.materialLight,
        sizing: const KeyboardSizing.units(unitSize: 44),
        marks: marks,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// [count] blank character keys, one per tile of [canvas], by its slot id.
///
/// Blank, so the golden is pure shape: no glyph edges for the platform's
/// font rasteriser to disagree on.
Keymap _tessellationKeymap(CanvasNode canvas, int count) => Keymap(
  name: 'tessellation',
  defaultLayerName: 'default',
  layouts: [KeyboardLayout('tessellation', canvas)],
  layers: [
    KeyboardLayer(
      name: 'default',
      layoutId: 'tessellation',
      bindings: {
        for (var i = 0; i < count; i++)
          (canvas.children[i].node as KeySlot).id: KeyBinding.character(
            String.fromCharCode(97 + i),
            label: '',
          ),
      },
    ),
  ],
);

/// An ISO Enter: the stepped L polygon beside two plain keys.
Keymap _isoEnterKeymap() => Keymap(
  name: 'iso-enter',
  defaultLayerName: 'default',
  layouts: [
    const KeyboardLayout(
      'iso-enter',
      CanvasNode(
        width: 2.5,
        height: 2,
        children: [
          CanvasChild(
            KeySlot(
              'enter',
              shape: KeyShape.polygon([
                Offset(0.33, 0),
                Offset(1, 0),
                Offset(1, 1),
                Offset(0, 1),
                Offset(0, 0.5),
                Offset(0.33, 0.5),
              ]),
            ),
            x: 0,
            y: 0,
            width: 1.5,
            height: 2,
          ),
          CanvasChild(KeySlot('a'), x: 1.5, y: 0, width: 1, height: 1),
          CanvasChild(KeySlot('b'), x: 1.5, y: 1, width: 1, height: 1),
        ],
      ),
    ),
  ],
  layers: [
    KeyboardLayer(
      name: 'default',
      layoutId: 'iso-enter',
      bindings: {
        'enter': const KeyBinding.enter(label: ''),
        'a': KeyBinding.character('a', label: ''),
        'b': KeyBinding.character('b', label: ''),
      },
    ),
  ],
);

class _ThreeSuggestionProvider implements SuggestionProvider {
  const _ThreeSuggestionProvider();

  @override
  Future<List<Suggestion>> suggest(
    SuggestionQuery query,
    SuggestionCancellation cancel,
  ) async => const [
    Suggestion('hello'),
    Suggestion('help', kind: SuggestionKind.completion),
    Suggestion('held', kind: SuggestionKind.correction),
  ];

  @override
  void learn(String committed) {}
}
