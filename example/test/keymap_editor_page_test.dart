import 'package:flutter_layered_keyboard_example/editor/editor_board.dart';
import 'package:flutter_layered_keyboard_example/editor/editor_keycodes.dart';
import 'package:flutter_layered_keyboard_example/editor/keymap_editor_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _pumpEditor(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1400, 1800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    const MaterialApp(home: Scaffold(body: KeymapEditorPage())),
  );
  await tester.pumpAndSettle();
}

String _export(WidgetTester tester) =>
    tester.widget<SelectableText>(find.byKey(const Key('editor-export'))).data!;

Text _selection(WidgetTester tester) =>
    tester.widget<Text>(find.byKey(const Key('editor-selection')));

Future<void> _tapPalette(WidgetTester tester, String label) async {
  await tester.tap(find.widgetWithText(OutlinedButton, label));
  await tester.pumpAndSettle();
}

void main() {
  test('the default keymap fills every key of every layer', () {
    final layers = defaultEditorLayers();
    expect(layers, hasLength(editorLayerCount));
    expect(editorBoard.slots, hasLength(81));
    for (final layer in layers) {
      expect([for (final row in layer) ...row], hasLength(81));
    }
    editorKeymap(layers).validate();
  });

  test('the exports spell each firmware its own way', () {
    final layers = defaultEditorLayers();
    expect(exportQmk(layers), contains('[1] = LAYOUT('));
    expect(exportQmk(layers), contains('KC_ESC, KC_F1'));
    expect(exportQmk(layers), contains('MO(1)'));
    expect(exportZmk(layers), contains('&kp ESC &kp F1'));
    expect(exportZmk(layers), contains('&mo 1'));
    expect(exportZmk(layers), contains('&trans'));
    expect(exportJson(layers), contains('"ESC", "F1"'));
  });

  testWidgets('assigning a keycode edits the layer and moves on', (
    tester,
  ) async {
    await _pumpEditor(tester);
    expect(_selection(tester).data, 'No key selected');

    await tester.tap(find.text('Q').first);
    await tester.pumpAndSettle();
    expect(_selection(tester).data, 'Layer 0, key 31: Q');

    await _tapPalette(tester, 'Z');
    expect(_selection(tester).data, 'Layer 0, key 32: W');
    expect(_export(tester), contains('KC_TAB, KC_Z, KC_W'));

    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(_export(tester), contains('KC_TAB, KC_Q, KC_W'));
    expect(_selection(tester).data, 'Layer 0, key 31: Q');
  });

  testWidgets('the editor fits a 360 px phone in light and dark', (
    tester,
  ) async {
    for (final brightness in Brightness.values) {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(brightness: brightness),
          home: const Scaffold(body: KeymapEditorPage()),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: '$brightness');
    }
  });

  testWidgets('layers, categories and formats switch', (tester) async {
    await _pumpEditor(tester);
    await tester.tap(find.widgetWithText(ChoiceChip, '2'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Media'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(OutlinedButton, 'Vol +'), findsOneWidget);

    await tester.tap(find.text('ZMK'));
    await tester.pumpAndSettle();
    expect(_export(tester), contains('compatible = "zmk,keymap"'));

    await tester.tap(find.text('Reset keymap'));
    await tester.pumpAndSettle();
    expect(_selection(tester).data, 'No key selected');
  });
}
