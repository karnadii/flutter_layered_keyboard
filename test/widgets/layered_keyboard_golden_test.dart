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
      const KeyDefinition(action: KeyboardAction.shift(), label: '⇧'),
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
      const KeyDefinition(action: KeyboardAction.shift(), label: '⇧'),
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
      const KeyDefinition(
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
}
