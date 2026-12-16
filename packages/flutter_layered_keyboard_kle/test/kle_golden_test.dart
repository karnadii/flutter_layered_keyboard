import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard_kle/flutter_layered_keyboard_kle.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Allows minor cross-platform font anti-aliasing differences while
/// still failing on real visual or layout regressions.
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
  const surfaceSize = Size(920, 280);
  late GoldenFileComparator previousComparator;

  setUpAll(() {
    previousComparator = goldenFileComparator;
    // Nearly every pixel row of a 104-key board crosses a glyph, so
    // macOS and Linux glyph-edge antialiasing alone differs by more
    // than the usual 1.5%; geometry differences still exceed this.
    goldenFileComparator = _TolerantGoldenComparator(
      Uri.file('test/kle_golden_test.dart'),
      threshold: 0.06,
    );
  });

  tearDownAll(() {
    goldenFileComparator = previousComparator;
  });

  testWidgets('the ANSI 104 fixture renders at true units', (tester) async {
    tester.view.physicalSize = surfaceSize;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final kle = KleLayout.parse(
      File('test/fixtures/ansi_104.json').readAsStringSync(),
    );
    final keymap = Keymap(
      name: 'kle-ansi-104',
      layers: [kle.toLayer('base', layoutId: 'kle')],
      layouts: [kle.toLayout()],
    );
    keymap.validate();
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        home: Scaffold(
          body: KeymapView(
            keymap: keymap,
            theme: KeyboardTheme.materialLight,
            sizing: const KeyboardSizing.units(unitSize: 40),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(KeymapView),
      matchesGoldenFile('goldens/kle_ansi_104.png'),
    );
  });

  testWidgets('a blank key paints like the labelled keys around it', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(200, 120);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final kle = KleLayout.parse('[["A","","B"]]');
    final keymap = Keymap(
      name: 'kle-blank-keys',
      layers: [kle.toLayer('base', layoutId: 'kle')],
      layouts: [kle.toLayout()],
    );
    keymap.validate();
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        home: Scaffold(
          body: KeymapView(
            keymap: keymap,
            theme: KeyboardTheme.materialLight,
            sizing: const KeyboardSizing.units(unitSize: 40),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(KeymapView),
      matchesGoldenFile('goldens/kle_blank_keys.png'),
    );
  });
}
