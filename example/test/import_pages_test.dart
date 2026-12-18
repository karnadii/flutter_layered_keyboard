import 'dart:io';

import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard_ergo/flutter_layered_keyboard_ergo.dart';
import 'package:flutter_layered_keyboard_example/ergo_example.dart';
import 'package:flutter_layered_keyboard_example/import_example.dart';
import 'package:flutter_layered_keyboard_example/kle_import_example.dart';
import 'package:flutter_layered_keyboard_kle/flutter_layered_keyboard_kle.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void _view(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Future<void> _pump(
  WidgetTester tester,
  Widget page, {
  Size size = const Size(1200, 1400),
  Brightness brightness = Brightness.light,
}) async {
  _view(tester, size);
  await tester.pumpWidget(
    MaterialApp(
      theme: ThemeData(brightness: brightness),
      home: Scaffold(body: page),
    ),
  );
  await tester.pumpAndSettle();
}

/// Checks that each shown text is the expression written after its marker
/// in [path], ignoring layout, `const` and trailing commas.
void _expectShownCode(String path, Map<String, String> shownByMarker) {
  String code(String text) => text
      .replaceAll(RegExp(r'\bconst\b|\s'), '')
      .replaceAll(RegExp(r',(?=[)\]])'), '');
  final file = File(path).readAsStringSync();
  for (final MapEntry(key: marker, value: shown) in shownByMarker.entries) {
    final start = file.indexOf(marker);
    expect(start, isNonNegative, reason: marker);
    expect(
      code(file.substring(start + marker.length)),
      startsWith(code(shown)),
      reason: marker,
    );
  }
}

void main() {
  group('Import KLE', () {
    testWidgets('imports the bracketless raw-data preset', (tester) async {
      await _pump(tester, const ImportExample());
      expect(find.text('Imported 21 keys'), findsOneWidget);
      expect(find.text('Caps Lock'), findsOneWidget);
      expect(find.byType(KeymapView), findsOneWidget);
      // The imported document is shown back as KLE source.
      expect(find.byKey(const Key('import-export')), findsOneWidget);
    });

    testWidgets('switches the keycaps between sculpted and flat', (
      tester,
    ) async {
      await _pump(tester, const ImportExample());
      expect(
        tester.widget<KeymapView>(find.byType(KeymapView)).theme?.keycap,
        isA<SculptedKeycap>(),
      );
      await tester.tap(find.text('Flat'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<KeymapView>(find.byType(KeymapView)).theme?.keycap,
        isA<FlatKeycap>(),
      );
    });

    testWidgets('switches to the ANSI 60% preset', (tester) async {
      await _pump(tester, const ImportExample());
      await tester.tap(find.text('ANSI 60%'));
      await tester.pumpAndSettle();
      expect(find.text('Imported 61 keys'), findsOneWidget);
    });

    testWidgets('reports a bad paste and keeps the last import', (
      tester,
    ) async {
      await _pump(tester, const ImportExample());
      await tester.enterText(
        find.byKey(const Key('import-source-field')),
        '[["A",{"r":25},"B"]]',
      );
      await tester.tap(find.text('Import KLE'));
      await tester.pumpAndSettle();
      expect(find.textContaining('row 0, key 1'), findsOneWidget);
      expect(find.text('Imported 21 keys'), findsOneWidget);
    });

    testWidgets('tapping a key inspects it', (tester) async {
      await _pump(tester, const ImportExample());
      await tester.tap(find.text('Caps Lock'));
      await tester.pumpAndSettle();
      final readout = tester.widget<Text>(
        find.byKey(const Key('import-selection')),
      );
      expect(readout.data, contains('"Caps Lock"'));
    });

    testWidgets('a preset toggles between its source and its Dart', (
      tester,
    ) async {
      await _pump(tester, const ImportExample());
      expect(find.byKey(const Key('import-source-field')), findsOneWidget);
      expect(find.byKey(const Key('import-dart')), findsNothing);

      await tester.tap(find.text('Dart'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('import-source-field')), findsNothing);
      final dart = tester
          .widget<SelectableText>(find.byKey(const Key('import-dart')))
          .data!;
      expect(dart, contains('KleDocument.rows('));
      expect(dart, contains("Kle.key('Caps Lock', w: 1.75)"));

      await tester.tap(find.text('Source'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('import-source-field')), findsOneWidget);
    });

    testWidgets('pasted source has no Dart view', (tester) async {
      await _pump(tester, const ImportExample());
      await tester.enterText(
        find.byKey(const Key('import-source-field')),
        '[["A"]]',
      );
      await tester.pumpAndSettle();
      expect(find.text('Dart'), findsNothing);
    });
  });

  group('KLE presets', () {
    test('the shown Dart is the code that runs', () {
      _expectShownCode('lib/kle_import_example.dart', {
        'buildKleSteppedEnter() =>': kleSteppedEnterDart,
        'buildKleAnsi60() =>': kleAnsi60Dart,
      });
    });

    test('the shown Dart builds each preset', () {
      for (final preset in klePresets) {
        // The authored documents differ in how they spell properties (on the
        // key or in a bag before it), so the resolved board is what counts.
        expect(
          preset.build().resolve(),
          KleDocument.parse(preset.source).resolve(),
          reason: preset.name,
        );
      }
    });

    test('the shown Dart mentions every key', () {
      for (final preset in klePresets) {
        final keys = KleDocument.parse(preset.source).rows
            .expand((row) => row)
            .whereType<KleKeyItem>()
            .length;
        expect('Kle.key('.allMatches(preset.dart).length, keys);
      }
    });
  });

  testWidgets('the import page switches between KLE and Ergogen', (
    tester,
  ) async {
    await _pump(tester, const ImportExample());
    expect(find.text('Imported 21 keys'), findsOneWidget);

    await tester.tap(find.text('Ergogen'));
    await tester.pumpAndSettle();
    expect(find.text('Imported 36 keys'), findsOneWidget);

    await tester.tap(find.text('KLE'));
    await tester.pumpAndSettle();
    expect(find.text('Imported 21 keys'), findsOneWidget);
  });

  group('Import Ergogen', () {
    testWidgets('imports the 36-key split preset', (tester) async {
      await _pump(tester, const ImportExample(format: ImportFormat.ergo));
      expect(find.text('Imported 36 keys'), findsOneWidget);
      expect(importErgogen(ergoSplit36Source).keyCount, 36);
      // The typed config is shown back as Ergogen YAML.
      expect(find.byKey(const Key('import-export')), findsOneWidget);
    });

    testWidgets('binds the matrix as a QWERTY split', (tester) async {
      final keymap = importErgogen(ergoSplit36Source).keymap;
      final bindings = keymap.defaultLayer.bindings;
      expect(bindings['matrix_pinky_home']?.label, 'a');
      expect(bindings['mirror_matrix_pinky_home']?.label, ';');
      expect(bindings['matrix_inner_top']?.label, 't');
    });

    testWidgets('switches to the small split preset', (tester) async {
      await _pump(tester, const ImportExample(format: ImportFormat.ergo));
      await tester.tap(find.text('Small split'));
      await tester.pumpAndSettle();
      expect(find.text('Imported 20 keys'), findsOneWidget);
    });

    testWidgets('reports a bad config', (tester) async {
      await _pump(tester, const ImportExample(format: ImportFormat.ergo));
      await tester.enterText(
        find.byKey(const Key('import-source-field')),
        'points: [1, 2',
      );
      await tester.tap(find.text('Import Ergogen'));
      await tester.pumpAndSettle();
      expect(find.text('Imported 36 keys'), findsOneWidget);
      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is Text &&
              widget.style?.color ==
                  Theme.of(tester.element(find.byType(KeymapView)))
                      .colorScheme
                      .error,
        ),
        findsOneWidget,
      );
    });

    testWidgets('a preset toggles between its YAML and its Dart', (
      tester,
    ) async {
      await _pump(tester, const ImportExample(format: ImportFormat.ergo));
      await tester.tap(find.text('Dart'));
      await tester.pumpAndSettle();
      final dart = tester
          .widget<SelectableText>(find.byKey(const Key('import-dart')))
          .data!;
      expect(dart, contains('ErgoConfig('));
      expect(dart, contains("ErgoZone("));

      await tester.tap(find.text('Source'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('import-source-field')), findsOneWidget);
    });
  });

  group('Ergogen presets', () {
    test('the shown Dart is the code that runs', () {
      _expectShownCode('lib/ergo_example.dart', {
        'ergoSplit36Config =': ergoSplit36Dart,
        'ergoSmallSplitConfig =': ergoSmallSplitDart,
      });
    });

    test('the shown Dart builds each preset', () {
      for (final preset in ergoPresets) {
        expect(
          preset.build(),
          ErgoConfig.parseYaml(preset.source),
          reason: preset.name,
        );
      }
    });

    test('the shown Dart mentions every zone, column and row', () {
      for (final preset in ergoPresets) {
        final config = ErgoConfig.parseYaml(preset.source);
        expect(preset.dart, contains('ErgoConfig('));
        for (final zone in config.zones) {
          expect(preset.dart, contains("'${zone.name}'"));
          for (final column in zone.columns) {
            expect(preset.dart, contains("'${column.name}'"));
          }
          for (final row in zone.rows) {
            expect(preset.dart, contains("'${row.name}'"));
          }
        }
      }
    });
  });

  testWidgets('the import pages fit a 360 px phone in light and dark', (
    tester,
  ) async {
    for (final (name, page) in <(String, Widget)>[
      ('KLE', const ImportExample()),
      ('Ergogen', const ImportExample(format: ImportFormat.ergo)),
    ]) {
      for (final brightness in Brightness.values) {
        await _pump(
          tester,
          page,
          size: const Size(360, 800),
          brightness: brightness,
        );
        expect(tester.takeException(), isNull, reason: '$name in $brightness');
      }
    }
  });
}
