import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard_example/ergo_example.dart';
import 'package:flutter_layered_keyboard_example/kle_import_example.dart';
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

void main() {
  group('Import KLE', () {
    testWidgets('imports the bracketless raw-data preset', (tester) async {
      await _pump(tester, const KleImportExample());
      expect(find.text('Imported 21 keys'), findsOneWidget);
      expect(find.text('Caps Lock'), findsOneWidget);
      expect(find.byType(KeymapView), findsOneWidget);
      // The imported document is shown back as KLE source.
      expect(find.byKey(const Key('import-export')), findsOneWidget);
    });

    testWidgets('switches the keycaps between sculpted and flat', (
      tester,
    ) async {
      await _pump(tester, const KleImportExample());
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
      await _pump(tester, const KleImportExample());
      await tester.tap(find.text('ANSI 60%'));
      await tester.pumpAndSettle();
      expect(find.text('Imported 61 keys'), findsOneWidget);
    });

    testWidgets('reports a bad paste and keeps the last import', (
      tester,
    ) async {
      await _pump(tester, const KleImportExample());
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
      await _pump(tester, const KleImportExample());
      await tester.tap(find.text('Caps Lock'));
      await tester.pumpAndSettle();
      final readout = tester.widget<Text>(
        find.byKey(const Key('import-selection')),
      );
      expect(readout.data, contains('"Caps Lock"'));
    });
  });

  group('Import Ergogen', () {
    testWidgets('imports the 36-key split preset', (tester) async {
      await _pump(tester, const ErgoImportExample());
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
      await _pump(tester, const ErgoImportExample());
      await tester.tap(find.text('Small split'));
      await tester.pumpAndSettle();
      expect(find.text('Imported 20 keys'), findsOneWidget);
    });

    testWidgets('reports a bad config', (tester) async {
      await _pump(tester, const ErgoImportExample());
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
  });

  testWidgets('the import pages fit a 360 px phone in light and dark', (
    tester,
  ) async {
    for (final page in <Widget>[
      const KleImportExample(),
      const ErgoImportExample(),
    ]) {
      for (final brightness in Brightness.values) {
        await _pump(
          tester,
          page,
          size: const Size(360, 800),
          brightness: brightness,
        );
        expect(
          tester.takeException(),
          isNull,
          reason: '${page.runtimeType} in $brightness',
        );
      }
    }
  });
}
