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
}
