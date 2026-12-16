import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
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
    expect(_selection(tester).data, 'Layer 0, key 31: Q · switch Key Q');

    await _tapPalette(tester, 'Z');
    expect(_selection(tester).data, 'Layer 0, key 32: W · switch Key W');
    expect(_export(tester), contains('KC_TAB, KC_Z, KC_W'));

    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(_export(tester), contains('KC_TAB, KC_Q, KC_W'));
    expect(_selection(tester).data, 'Layer 0, key 31: Q · switch Key Q');
  });

  testWidgets('a key keeps its physical identity across edits and layers', (
    tester,
  ) async {
    await _pumpEditor(tester);
    await tester.tap(find.text('Q').first);
    await tester.pumpAndSettle();
    expect(_selection(tester).data, contains('switch Key Q'));

    await _tapPalette(tester, 'Z');
    expect(_selection(tester).data, contains('switch Key W'));
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(_selection(tester).data, contains('switch Key Q'));

    await tester.tap(find.widgetWithText(ChoiceChip, '2'));
    await tester.pumpAndSettle();
    expect(_selection(tester).data, startsWith('Layer 2'));
    expect(_selection(tester).data, contains('switch Key Q'));
  });

  testWidgets('selecting a key does not rebuild the board', (tester) async {
    await _pumpEditor(tester);
    final before = tester.widget<KeymapView>(find.byType(KeymapView));
    await tester.tap(find.text('Q').first);
    await tester.pumpAndSettle();
    final after = tester.widget<KeymapView>(find.byType(KeymapView));
    expect(identical(before, after), isTrue);
  });

  test('layer and modifier keys get their own colours', () {
    final colors = EditorKeyColors(
      layer: const Color(0xFFEADDFF),
      onLayer: const Color(0xFF21005D),
      modifier: const Color(0xFFD7E3FF),
      onModifier: const Color(0xFF001B3F),
      legendLayers: const [
        Color(0xFF1565C0),
        Color(0xFF2E7D32),
        Color(0xFFC62828),
        Color(0xFF6A1B9A),
      ],
    );
    final keymap = editorKeymap(defaultEditorLayers(), colors: colors);
    final bindings = keymap.defaultLayer.bindings.values;
    KeyBinding withLabel(String label) =>
        bindings.firstWhere((binding) => binding.label == label);

    expect(withLabel('MO(1)').style?.color, colors.layer);
    expect(withLabel('MO(1)').style?.textColor, colors.onLayer);
    expect(withLabel('Left Shift').style?.color, colors.modifier);
    expect(withLabel('Left Shift').style?.textColor, colors.onModifier);
    expect(withLabel('Q').style, isNull);
  });

  test('other layers print on one cap, each in its own colour', () {
    final base = defaultEditorLayers();
    // Give one slot content on every layer.
    final layers = [
      for (var n = 0; n < base.length; n++)
        [
          for (var r = 0; r < base[n].length; r++)
            [
              for (var c = 0; c < base[n][r].length; c++)
                r == 0 && c == 0
                    ? keycodesById[['ESC', 'BRID', 'A', 'F1'][n]]!
                    : base[n][r][c],
            ],
        ],
    ];
    final colors = EditorKeyColors(
      legendLayers: const [
        Color(0xFF1565C0),
        Color(0xFF2E7D32),
        Color(0xFFC62828),
        Color(0xFF6A1B9A),
      ],
    );
    final keymap = editorKeymap(layers, colors: colors, printOtherLayers: true);
    final binding = keymap.layer('0')!.bindings[editorBoard.slotRows[0][0]]!;
    expect(binding.legends, hasLength(3));
    expect(
      binding.legends.values.map((legend) => legend.style?.color).toSet(),
      {colors.legendLayers[1], colors.legendLayers[2], colors.legendLayers[3]},
    );
  });

  testWidgets('the other-layers switch prints legends on the caps', (
    tester,
  ) async {
    await _pumpEditor(tester);
    Keymap shown() => tester.widget<KeymapView>(find.byType(KeymapView)).keymap;
    expect(
      shown().defaultLayer.bindings.values.expand((b) => b.legends.entries),
      isEmpty,
    );
    await tester.tap(find.text('Other layers on caps'));
    await tester.pumpAndSettle();
    expect(
      shown().defaultLayer.bindings.values.expand((b) => b.legends.entries),
      isNotEmpty,
    );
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
