import 'dart:typed_data';

import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard_ergo/flutter_layered_keyboard_ergo.dart';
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

/// The split ergonomic demo: column stagger, a splayed pinky
/// column, and a thumb fan mirrored to the other half. The same
/// config drives the example app's page.
const ergoDemoSource = '''
units:
  kx: cx
points:
  zones:
    matrix:
      key: {spread: kx, padding: cy}
      columns:
        pinky: {key: {splay: 8, stagger: 4}, rows: {top: {skip: true}}}
        ring: {key: {stagger: 2}}
        middle: {}
        index: {key: {stagger: -3}}
        inner: {key: {stagger: -5}, rows: {bottom: {skip: true}}}
      rows: {bottom: {}, home: {}, top: {}}
    thumbfan:
      anchor: {ref: matrix_inner_bottom, shift: [-2, -cy]}
      key: {spread: 0, origin: [0, -57]}
      columns:
        inner: {rows: {near: {}, far: {}}}
        home: {key: {splay: -20}, rows: {near: {}, far: {}}}
        outer: {key: {splay: -20}, rows: {near: {}, far: {}}}
  mirror: {ref: matrix_inner_top, distance: 126}
''';

Keymap ergoDemoKeymap() {
  final result = ErgoConfig.parseYaml(ergoDemoSource).resolve();
  final bindings = <String, KeyBinding>{
    for (final point in result.points.values)
      point.meta.name: KeyBinding.character(point.meta.row[0].toUpperCase()),
  };
  final keymap = Keymap(
    name: 'ergo-split',
    layers: [KeyboardLayer(name: 'base', layoutId: 'ergo', bindings: bindings)],
    layouts: [result.toLayout()],
  );
  keymap.validate();
  return keymap;
}

void main() {
  const surfaceSize = Size(760, 240);
  late GoldenFileComparator previousComparator;

  setUpAll(() {
    previousComparator = goldenFileComparator;
    // Single-letter legends cover much of every key, so macOS and
    // Linux glyph-edge antialiasing alone can differ by more than
    // the usual 1.5%; geometry differences still exceed this.
    goldenFileComparator = _TolerantGoldenComparator(
      Uri.file('test/ergo_golden_test.dart'),
      threshold: 0.03,
    );
  });

  tearDownAll(() {
    goldenFileComparator = previousComparator;
  });

  testWidgets('the split demo renders at true units', (tester) async {
    tester.view.physicalSize = surfaceSize;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        home: Scaffold(
          body: KeymapView(
            keymap: ergoDemoKeymap(),
            theme: KeyboardTheme.materialLight,
            sizing: const KeyboardSizing.units(unitSize: 34),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(KeymapView),
      matchesGoldenFile('goldens/ergo_split.png'),
    );
  });
}
