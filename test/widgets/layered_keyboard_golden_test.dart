import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:material_ui/material_ui.dart';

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
        node: KeySlot(KeyId('y'), shape: KeyShape.ellipse()),
        column: 1,
        row: 0,
      ),
      GridCell(
        node: KeySlot(KeyId('x'), shape: KeyShape.ellipse()),
        column: 0,
        row: 1,
      ),
      GridCell(
        node: KeySlot(KeyId('b'), shape: KeyShape.ellipse()),
        column: 2,
        row: 1,
      ),
      GridCell(
        node: KeySlot(KeyId('a'), shape: KeyShape.ellipse()),
        column: 1,
        row: 2,
      ),
    ],
  ),
);

KeyboardKeymap _gamepadKeymap() => KeyboardKeymap(
  name: 'gamepad',
  defaultLayerName: 'default',
  layouts: const {'gamepad': _gamepadLayout},
  layers: {
    'default': KeyboardLayer(
      name: 'default',
      layoutId: 'gamepad',
      bindings: {
        const KeyId('y'): KeyBinding.char('y', label: 'Y'),
        const KeyId('x'): KeyBinding.char('x', label: 'X'),
        const KeyId('b'): KeyBinding.char('b', label: 'B'),
        const KeyId('a'): KeyBinding.char('a', label: 'A'),
      },
    ),
  },
);

const _canvasGamepadLayout = KeyboardLayout(
  'canvas-gamepad',
  CanvasNode(
    width: 8,
    height: 6,
    children: [
      // Shoulder buttons along the top.
      PlacedChild(
        KeySlot(KeyId('l1'), shape: KeyShape.stadium()),
        x: 0.3,
        y: 0.4,
        width: 3,
        height: 0.8,
      ),
      PlacedChild(
        KeySlot(KeyId('r1'), shape: KeyShape.stadium()),
        x: 4.7,
        y: 0.4,
        width: 3,
        height: 0.8,
      ),
      // D-pad cluster on the left.
      PlacedChild(
        KeySlot(KeyId('up'), shape: KeyShape.roundedRectangle()),
        x: 1.2,
        y: 2.4,
        width: 1,
        height: 1,
      ),
      PlacedChild(
        KeySlot(KeyId('left'), shape: KeyShape.roundedRectangle()),
        x: 0.2,
        y: 3.4,
        width: 1,
        height: 1,
      ),
      PlacedChild(
        KeySlot(KeyId('right'), shape: KeyShape.roundedRectangle()),
        x: 2.2,
        y: 3.4,
        width: 1,
        height: 1,
      ),
      PlacedChild(
        KeySlot(KeyId('down'), shape: KeyShape.roundedRectangle()),
        x: 1.2,
        y: 4.4,
        width: 1,
        height: 1,
      ),
      // Start and Select pills between the clusters.
      PlacedChild(
        KeySlot(KeyId('select'), shape: KeyShape.stadium()),
        x: 3.55,
        y: 3,
        width: 0.9,
        height: 0.6,
      ),
      PlacedChild(
        KeySlot(KeyId('start'), shape: KeyShape.stadium()),
        x: 3.55,
        y: 4,
        width: 0.9,
        height: 0.6,
      ),
      // Face buttons in a diamond on the right.
      PlacedChild(
        KeySlot(KeyId('y'), shape: KeyShape.ellipse()),
        x: 6,
        y: 2.4,
        width: 1,
        height: 1,
      ),
      PlacedChild(
        KeySlot(KeyId('x'), shape: KeyShape.ellipse()),
        x: 5,
        y: 3.4,
        width: 1,
        height: 1,
      ),
      PlacedChild(
        KeySlot(KeyId('b'), shape: KeyShape.ellipse()),
        x: 7,
        y: 3.4,
        width: 1,
        height: 1,
      ),
      PlacedChild(
        KeySlot(KeyId('a'), shape: KeyShape.ellipse()),
        x: 6,
        y: 4.4,
        width: 1,
        height: 1,
      ),
    ],
  ),
);

KeyboardKeymap _canvasGamepadKeymap() => KeyboardKeymap(
  name: 'canvas-gamepad',
  defaultLayerName: 'default',
  layouts: const {'canvas-gamepad': _canvasGamepadLayout},
  layers: {
    'default': KeyboardLayer(
      name: 'default',
      layoutId: 'canvas-gamepad',
      bindings: {
        const KeyId('l1'): KeyBinding.char('q', label: 'L1'),
        const KeyId('r1'): KeyBinding.char('e', label: 'R1'),
        const KeyId('up'): const KeyBinding(
          action: KeyboardAction.arrowUp(),
          label: '↑',
        ),
        const KeyId('left'): const KeyBinding(
          action: KeyboardAction.arrowLeft(),
          label: '←',
        ),
        const KeyId('right'): const KeyBinding(
          action: KeyboardAction.arrowRight(),
          label: '→',
        ),
        const KeyId('down'): const KeyBinding(
          action: KeyboardAction.arrowDown(),
          label: '↓',
        ),
        const KeyId('select'): KeyBinding.char(' ', label: 'SEL'),
        const KeyId('start'): KeyBinding.char(' ', label: 'START'),
        const KeyId('y'): KeyBinding.char('y', label: 'Y'),
        const KeyId('x'): KeyBinding.char('x', label: 'X'),
        const KeyId('b'): KeyBinding.char('b', label: 'B'),
        const KeyId('a'): KeyBinding.char('a', label: 'A'),
      },
    ),
  },
);

const _touchpadRegionLayout = KeyboardLayout(
  'touchpad-region',
  CanvasNode(
    width: 8,
    height: 4,
    children: [
      // A large touchpad on the left.
      PlacedChild(
        RegionSlot('touchpad', shape: KeyShape.roundedRectangle(radius: 0.08)),
        x: 0.4,
        y: 0.4,
        width: 4.4,
        height: 3.2,
      ),
      // A few keys beside it.
      PlacedChild(
        KeySlot(KeyId('up'), shape: KeyShape.roundedRectangle()),
        x: 5.2,
        y: 0.4,
        width: 1.2,
        height: 1,
      ),
      PlacedChild(
        KeySlot(KeyId('left'), shape: KeyShape.roundedRectangle()),
        x: 5.2,
        y: 1.5,
        width: 0.55,
        height: 1,
      ),
      PlacedChild(
        KeySlot(KeyId('right'), shape: KeyShape.roundedRectangle()),
        x: 5.85,
        y: 1.5,
        width: 0.55,
        height: 1,
      ),
      PlacedChild(
        KeySlot(KeyId('down'), shape: KeyShape.roundedRectangle()),
        x: 5.2,
        y: 2.6,
        width: 1.2,
        height: 1,
      ),
    ],
  ),
);

KeyboardKeymap _touchpadRegionKeymap() => const KeyboardKeymap(
  name: 'touchpad-region',
  defaultLayerName: 'default',
  layouts: {'touchpad-region': _touchpadRegionLayout},
  layers: {
    'default': KeyboardLayer(
      name: 'default',
      layoutId: 'touchpad-region',
      bindings: {
        KeyId('up'): KeyBinding(action: KeyboardAction.arrowUp(), label: '↑'),
        KeyId('left'): KeyBinding(
          action: KeyboardAction.arrowLeft(),
          label: '←',
        ),
        KeyId('right'): KeyBinding(
          action: KeyboardAction.arrowRight(),
          label: '→',
        ),
        KeyId('down'): KeyBinding(
          action: KeyboardAction.arrowDown(),
          label: '↓',
        ),
      },
      sensorBindings: {'touchpad': TouchpadBinding()},
    ),
  },
  sensors: {'touchpad': TouchpadSensor()},
);

const _stickRegionLayout = KeyboardLayout(
  'stick-regions',
  CanvasNode(
    width: 8,
    height: 4,
    children: [
      PlacedChild(
        RegionSlot('joystick', shape: KeyShape.ellipse()),
        x: 0.3,
        y: 0.3,
        width: 3.2,
        height: 3.2,
      ),
      PlacedChild(
        RegionSlot('dpad', shape: KeyShape.roundedRectangle(radius: 0.1)),
        x: 3.9,
        y: 0.3,
        width: 3.2,
        height: 3.2,
      ),
      PlacedChild(KeySlot(KeyId('a')), x: 6.9, y: 1.4, width: 1, height: 1.2),
      PlacedChild(
        RegionSlot('stick'),
        x: 7.15,
        y: 1.5,
        width: 0.6,
        height: 0.9,
      ),
    ],
  ),
);

KeyboardKeymap _stickRegionKeymap() => const KeyboardKeymap(
  name: 'stick-regions',
  defaultLayerName: 'default',
  layouts: {'stick-regions': _stickRegionLayout},
  layers: {
    'default': KeyboardLayer(
      name: 'default',
      layoutId: 'stick-regions',
      bindings: {
        KeyId('a'): KeyBinding(
          action: KeyboardAction.character('a'),
          label: 'A',
        ),
        KeyId('press'): KeyBinding(action: KeyboardAction.enter()),
      },
      sensorBindings: {
        'joystick': MotionBinding.leftStick(),
        'dpad': DirectionBinding.arrows(),
        'stick': DirectionBinding.arrows(),
      },
    ),
  },
  sensors: {
    'joystick': JoystickSensor(),
    'dpad': DPadSensor(pressKey: KeyId('press')),
    'stick': PointingStickSensor(),
  },
);

const _controlRegionLayout = KeyboardLayout(
  'control-regions',
  CanvasNode(
    width: 8,
    height: 4,
    children: [
      PlacedChild(
        RegionSlot(
          'triggerLeft',
          shape: KeyShape.roundedRectangle(radius: 0.3),
        ),
        x: 0.3,
        y: 0.3,
        width: 1.1,
        height: 3.4,
      ),
      PlacedChild(
        RegionSlot(
          'triggerRight',
          shape: KeyShape.roundedRectangle(radius: 0.3),
        ),
        x: 1.5,
        y: 0.3,
        width: 1.1,
        height: 3.4,
      ),
      PlacedChild(
        RegionSlot(
          'wheelVertical',
          shape: KeyShape.roundedRectangle(radius: 0.3),
        ),
        x: 2.7,
        y: 0.3,
        width: 1.1,
        height: 3.4,
      ),
      PlacedChild(
        RegionSlot(
          'wheelHorizontal',
          shape: KeyShape.roundedRectangle(radius: 0.3),
        ),
        x: 3.9,
        y: 0.3,
        width: 1.6,
        height: 1.4,
      ),
      PlacedChild(
        RegionSlot('hatEight', shape: KeyShape.ellipse()),
        x: 5.8,
        y: 0.3,
        width: 1.8,
        height: 1.8,
      ),
      PlacedChild(
        RegionSlot('throttle', shape: KeyShape.ellipse()),
        x: 5.8,
        y: 2.1,
        width: 1.8,
        height: 1.6,
      ),
    ],
  ),
);

KeyboardKeymap _controlRegionKeymap() => const KeyboardKeymap(
  name: 'control-regions',
  defaultLayerName: 'default',
  layouts: {'control-regions': _controlRegionLayout},
  layers: {
    'default': KeyboardLayer(
      name: 'default',
      layoutId: 'control-regions',
      bindings: {},
      sensorBindings: {
        'triggerLeft': MotionBinding.leftTrigger(),
        'triggerRight': MotionBinding.rightTrigger(),
        'wheelVertical': MotionBinding.scroll(),
        'wheelHorizontal': StepBinding(
          increase: KeyboardAction.key(ConsumerKeys.volumeUp),
          decrease: KeyboardAction.key(ConsumerKeys.volumeDown),
        ),
        'hatEight': DirectionBinding.hat(),
        'throttle': MotionBinding.axes(y: AuxiliaryAxis.throttle),
      },
    ),
  },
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

KeyboardKeymap _valueRegionKeymap() => KeyboardKeymap(
  name: 'value-regions',
  defaultLayerName: 'default',
  layouts: const {
    'value-regions': KeyboardLayout(
      'value-regions',
      ColumnNode([
        LayoutChild.flex(
          RowNode([
            LayoutChild.flex(RegionSlot('encoder'), 3),
            LayoutChild.flex(RegionSlot('knob'), 3),
            LayoutChild.flex(RegionSlot('fader'), 1.4),
            LayoutChild.flex(RegionSlot('steps'), 1.4),
          ]),
          3,
        ),
        LayoutChild.flex(
          RowNode([
            LayoutChild.flex(RegionSlot('balance'), 4),
            LayoutChild.flex(RegionSlot('pan'), 2),
          ]),
          1.3,
        ),
        LayoutChild.flex(
          RowNode([
            LayoutChild.flex(KeySlot(KeyId('a')), 1),
            LayoutChild.flex(RegionSlot('keyEncoder', isKeySized: true), 1),
            LayoutChild.flex(KeySlot(KeyId('b')), 1),
            LayoutChild.flex(RegionSlot('keyKnob', isKeySized: true), 1),
            LayoutChild.flex(KeySlot(KeyId('c')), 1),
            LayoutChild.flex(RegionSlot('keySlider', isKeySized: true), 2),
          ]),
          1,
        ),
      ]),
    ),
  },
  layers: {
    'default': KeyboardLayer(
      name: 'default',
      layoutId: 'value-regions',
      bindings: {
        for (final letter in ['a', 'b', 'c'])
          KeyId(letter): KeyBinding.char(letter),
      },
    ),
  },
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

const _radialRegionLayout = KeyboardLayout(
  'radial-region',
  CanvasNode(
    width: 8,
    height: 4,
    children: [
      PlacedChild(
        RegionSlot('radial', shape: KeyShape.roundedRectangle(radius: 0.08)),
        x: 0.4,
        y: 0.4,
        width: 7.2,
        height: 3.2,
      ),
    ],
  ),
);

KeyboardKeymap _radialRegionKeymap() => const KeyboardKeymap(
  name: 'radial-region',
  defaultLayerName: 'default',
  layouts: {'radial-region': _radialRegionLayout},
  layers: {
    'default': KeyboardLayer(
      name: 'default',
      layoutId: 'radial-region',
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
  },
  sensors: {'radial': RadialMenuSensor(semanticLabel: 'Edit actions')},
);

KeyboardKeymap _arrowClusterKeymap() => KeyboardKeymap(
  name: 'arrows',
  defaultLayerName: 'default',
  layers: {
    'default': KeyboardLayer.rows('default', [
      [
        KeyBinding.char('q'),
        KeyBinding.char('w'),
        KeyBinding.char('e'),
        KeyBinding.char('r'),
        KeyBinding.char('t'),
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
  },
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
    bool showModifierBar = false,
    bool showPressPopups = false,
    bool enableHapticFeedback = false,
    String? spacebarLabel,
    double? height,
    LayeredKeyboardController? controller,
    Map<String, KeyboardPanel> panels = const {},
  }) async {
    final c =
        controller ??
        LayeredKeyboardController(keymap: UsEnKeymap.defaultKeymap);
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
                height: height,
                panels: panels,
                modifierBar: showModifierBar
                    ? const ModifierIndicatorBar()
                    : null,
                showPressPopups: showPressPopups,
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

  testWidgets('gboardLight keyboard golden', (tester) async {
    await pumpKeyboard(
      tester,
      theme: KeyboardThemes.gboardLight,
      spacebarLabel: 'English (US)',
    );
    await expectLater(
      find.byType(LayeredKeyboard),
      matchesGoldenFile('../goldens/layered_keyboard_gboard_light.png'),
    );
  });

  testWidgets('gboardDark keyboard golden', (tester) async {
    await pumpKeyboard(
      tester,
      theme: KeyboardThemes.gboardDark,
      spacebarLabel: 'English (US)',
    );
    await expectLater(
      find.byType(LayeredKeyboard),
      matchesGoldenFile('../goldens/layered_keyboard_gboard_dark.png'),
    );
  });

  testWidgets('letters cut around a pointing stick golden', (tester) async {
    await pumpKeyboard(
      tester,
      controller: LayeredKeyboardController(
        keymap: UsEnKeymap.withPointingStick(),
      ),
      theme: KeyboardThemes.gboardLight,
      spacebarLabel: 'English (US)',
    );
    await expectLater(
      find.byType(LayeredKeyboard),
      matchesGoldenFile('../goldens/layered_keyboard_us_en_pointing_stick.png'),
    );
  });

  testWidgets('materialLight with modifierBar golden', (tester) async {
    final controller = await pumpKeyboard(
      tester,
      theme: KeyboardThemes.materialLight,
      showModifierBar: true,
    );
    controller.tapKey(
      const KeyBinding(action: KeyboardAction.shift(), label: '⇧'),
    );
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(LayeredKeyboard),
      matchesGoldenFile(
        '../goldens/layered_keyboard_material_light_modbar.png',
      ),
    );
  });

  testWidgets('shifted uppercase state golden', (tester) async {
    final controller = await pumpKeyboard(
      tester,
      theme: KeyboardThemes.gboardLight,
    );
    controller.tapKey(
      const KeyBinding(action: KeyboardAction.shift(), label: '⇧'),
    );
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
      theme: KeyboardThemes.gboardLight,
    );
    controller.tapKey(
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
    ('light', KeyboardThemes.gboardLight),
    ('dark', KeyboardThemes.gboardDark),
  ]) {
    testWidgets('phone keypad $name golden', (tester) async {
      final controller = LayeredKeyboardController(
        keymap: KeypadTextKeymap.defaultKeymap,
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
      theme: KeyboardThemes.gboardLight,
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
      theme: KeyboardThemes.gboardLight,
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
      theme: KeyboardThemes.gboardLight,
    );
    await expectLater(
      find.byType(LayeredKeyboard),
      matchesGoldenFile('../goldens/layered_keyboard_arrow_cluster.png'),
    );
  });

  testWidgets('open panel with keys below golden', (tester) async {
    final controller = await pumpKeyboard(
      tester,
      theme: KeyboardThemes.gboardLight,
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
    controller.openPanel('symbols');
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(LayeredKeyboard),
      matchesGoldenFile('../goldens/layered_keyboard_panel.png'),
    );
  });

  for (final (name, theme) in [
    ('light', KeyboardThemes.gboardLight),
    ('dark', KeyboardThemes.gboardDark),
  ]) {
    for (final mode in ['normal', 'edit', 'off']) {
      testWidgets('clipboard panel $name $mode golden', (tester) async {
        final clipboard = ClipboardPanelController()
          ..add('A pinned note about the trip')
          ..add('first line\nsecond line\nthird line\nfourth line')
          ..add('short');
        addTearDown(clipboard.dispose);
        clipboard.pin(clipboard.entries.last);
        if (mode == 'off') clipboard.isEnabled = false;

        final controller = await pumpKeyboard(
          tester,
          theme: theme,
          height: surfaceSize.height,
          panels: ClipboardPanel.panels(controller: clipboard),
        );
        controller.openPanel(ClipboardPanel.defaultPanelId);
        await tester.pumpAndSettle();
        if (mode == 'edit') {
          await tester.longPress(find.text('short'));
          await tester.pumpAndSettle();
        }
        final suffix = mode == 'normal' ? '' : '_$mode';
        await expectLater(
          find.byType(LayeredKeyboard),
          matchesGoldenFile(
            '../goldens/layered_keyboard_clipboard_$name$suffix.png',
          ),
        );
      });
    }
  }

  for (final (name, theme) in [
    ('light', KeyboardThemes.gboardLight),
    ('dark', KeyboardThemes.gboardDark),
  ]) {
    testWidgets('text editing panel $name golden', (tester) async {
      final controller = await pumpKeyboard(
        tester,
        theme: theme,
        height: surfaceSize.height,
        panels: TextEditingPanel.panels(),
      );
      controller.openPanel(TextEditingPanel.defaultPanelId);
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(LayeredKeyboard),
        matchesGoldenFile('../goldens/layered_keyboard_text_editing_$name.png'),
      );
    });
  }

  for (final (name, theme) in [
    ('light', KeyboardThemes.gboardLight),
    ('dark', KeyboardThemes.gboardDark),
  ]) {
    testWidgets('menu panel $name golden', (tester) async {
      final controller = await pumpKeyboard(
        tester,
        theme: theme,
        height: surfaceSize.height,
        panels: MenuPanel.panels(),
      );
      controller.openPanel(MenuPanel.defaultPanelId);
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(LayeredKeyboard),
        matchesGoldenFile('../goldens/layered_keyboard_menu_$name.png'),
      );
    });
  }

  testWidgets('menu panel short height golden', (tester) async {
    // A short keyboard cuts nothing: rows shrink to the height the
    // panel actually has, dots included.
    final controller = await pumpKeyboard(
      tester,
      theme: KeyboardThemes.gboardDark,
      height: 260,
      panels: MenuPanel.panels(),
    );
    controller.openPanel(MenuPanel.defaultPanelId);
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(LayeredKeyboard),
      matchesGoldenFile('../goldens/layered_keyboard_menu_short.png'),
    );
  });

  testWidgets('touchpad region golden', (tester) async {
    final devices = EmulatedDevices(mouse: const EmulatedMouseConfig());
    addTearDown(devices.dispose);
    final controller = LayeredKeyboardController(
      keymap: _touchpadRegionKeymap(),
      devices: devices,
    );
    await pumpKeyboard(
      tester,
      controller: controller,
      theme: KeyboardThemes.gboardLight,
      height: surfaceSize.height,
    );
    await expectLater(
      find.byType(LayeredKeyboard),
      matchesGoldenFile('../goldens/layered_keyboard_touchpad_region.png'),
    );
  });

  testWidgets('joystick, D-pad and pointing stick regions golden', (
    tester,
  ) async {
    final devices = EmulatedDevices(gamepad: const EmulatedGamepadConfig());
    addTearDown(devices.dispose);
    final controller = LayeredKeyboardController(
      keymap: _stickRegionKeymap(),
      devices: devices,
    );
    await pumpKeyboard(
      tester,
      controller: controller,
      theme: KeyboardThemes.gboardLight,
      height: surfaceSize.height,
    );
    await expectLater(
      find.byType(LayeredKeyboard),
      matchesGoldenFile('../goldens/layered_keyboard_stick_regions.png'),
    );
  });

  testWidgets('trigger, wheel, 8-way D-pad and throttle regions golden', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final devices = EmulatedDevices(
      gamepad: const EmulatedGamepadConfig(
        auxiliaryAxes: {
          AuxiliaryAxis.throttle: AuxiliaryAxisConfig(isBipolar: false),
        },
      ),
      mouse: const EmulatedMouseConfig(hasHorizontalWheel: true),
    );
    addTearDown(devices.dispose);
    final controller = LayeredKeyboardController(
      keymap: _controlRegionKeymap(),
      devices: devices,
    );
    await pumpKeyboard(
      tester,
      controller: controller,
      theme: KeyboardThemes.gboardLight,
      height: surfaceSize.height,
    );

    Rect regionRect(String id) =>
        tester.getRect(find.byKey(ValueKey('region:$id')));
    final triggerLeft = regionRect('triggerLeft');
    final triggerRight = regionRect('triggerRight');
    final wheelVertical = regionRect('wheelVertical');
    final wheelHorizontal = regionRect('wheelHorizontal');
    final hat = regionRect('hatEight');
    final throttle = regionRect('throttle');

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
    ('light', KeyboardThemes.gboardLight),
    ('dark', KeyboardThemes.gboardDark),
  ]) {
    testWidgets('knob, slider and encoder regions $name golden', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(400, 400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final devices = EmulatedDevices(mouse: const EmulatedMouseConfig());
      addTearDown(devices.dispose);
      await pumpKeyboard(
        tester,
        controller: LayeredKeyboardController(
          keymap: _valueRegionKeymap(),
          devices: devices,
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
    final controller = LayeredKeyboardController(keymap: _radialRegionKeymap());
    await pumpKeyboard(
      tester,
      controller: controller,
      theme: KeyboardThemes.gboardLight,
      height: surfaceSize.height,
    );
    final centre = tester.getCenter(
      find.byKey(const ValueKey('region:radial')),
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

    KeyboardKeymap between(
      List<String> letters,
      RadialMenuSensor sensor, [
      KeyboardKeymap? keymap,
    ]) => (keymap ?? UsEnKeymap.defaultKeymap).withFloatingRegion(
      FloatingRegion(
        letters.join(),
        between: [for (final letter in letters) KeyId(letter)],
        size: 0.8,
      ),
      sensor,
      binding: binding,
    );

    for (final (name, theme) in [
      ('light', KeyboardThemes.gboardLight),
      ('dark', KeyboardThemes.gboardDark),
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
        final keymap = KeyboardKeymap(
          name: 'radial-keys',
          defaultLayerName: 'default',
          sensors: const {
            'dots': RadialMenuSensor(),
            'icon': RadialMenuSensor(icon: KeyboardIcons.language),
            'label': RadialMenuSensor(label: 'Fn'),
          },
          layers: {
            'default': KeyboardLayer.rows(
              'default',
              [
                [
                  KeyBinding.char('a'),
                  const RowRegion('dots'),
                  const KeyBinding(
                    action: KeyboardAction.backspace(),
                    icon: KeyboardIcons.backspace,
                  ),
                  const RowRegion('icon'),
                  KeyBinding.char('b'),
                  const RowRegion('label'),
                  KeyBinding.char('c'),
                ],
              ],
              sensorBindings: const {
                'dots': binding,
                'icon': binding,
                'label': binding,
              },
            ),
          },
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
    ('light', KeyboardThemes.gboardLight),
    ('dark', KeyboardThemes.gboardDark),
  ]) {
    testWidgets('toolbar buttons golden $name', (tester) async {
      final controller = LayeredKeyboardController(
        keymap: UsEnKeymap.defaultKeymap,
      );
      addTearDown(controller.dispose);
      KeyboardToolbarItem item(
        String label, {
        bool enabled = true,
        bool selected = false,
        bool isProminent = false,
      }) => KeyboardToolbarItem(
        semanticLabel: label,
        icon: KeyboardIcons.mic,
        enabled: enabled,
        selected: selected,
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
                      item('Off', enabled: false),
                      item('On', selected: true),
                      item('Prominent', isProminent: true),
                      item('Prominent on', isProminent: true, selected: true),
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
    final controller = LayeredKeyboardController(
      keymap: UsEnKeymap.defaultKeymap,
    );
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
                theme: KeyboardThemes.gboardLight,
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
}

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
