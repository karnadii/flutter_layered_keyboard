import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard_example/math_example.dart';
import 'package:flutter_layered_keyboard_example/math_keymap.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('validates with three layouts and no Greek layout', () {
    final keymap = MathKeymap.defaultKeymap;
    expect(() => keymap.validate(), returnsNormally);
    expect(keymap.layers.keys, [
      MathLayerIds.numbers,
      MathLayerIds.functions,
      MathLayerIds.abc,
    ]);
  });

  test('layer keys sit in every bottom row and switch by layerTo', () {
    final keymap = MathKeymap.defaultKeymap;
    for (final layer in keymap.layers.values) {
      final actions = layer.bindings.values.map((b) => b.action).toList();
      final switches = actions.whereType<LayerToAction>().toList();
      // Each layout carries keys to the other two.
      expect(switches, hasLength(2), reason: layer.name);
      expect(
        switches.map((a) => a.layerName).toSet(),
        containsAll(keymap.layers.keys.where((n) => n != layer.name)),
        reason: layer.name,
      );
    }
  });

  test('Greek letters are alternates on their Latin keys', () {
    final abc = MathKeymap.defaultKeymap.layers[MathLayerIds.abc]!;
    KeyBinding letter(String label) => abc.bindings.values.firstWhere(
      (b) => b.label == label && b.action is CharacterAction,
    );

    final a = letter('a');
    expect(a.hintLabel, 'α');
    // Lowercase only: capitals come from Shift, not from alternates.
    expect(a.alternates.map((alt) => alt.label), ['α']);

    final p = letter('p');
    expect(p.alternates.map((alt) => alt.label), contains('π'));
  });

  test('theta and e are keys of their own on the home layout', () {
    final home = MathKeymap.defaultKeymap.layers[MathLayerIds.numbers]!;
    final labels = home.bindings.values.map((b) => b.label).toList();
    expect(labels, containsAll(['θ', 'e', '∞', '<', '>', '≤', '≥', '≠', '!']));
  });

  test('a trackpoint and a quick-functions radial ride every layer', () {
    final keymap = MathKeymap.defaultKeymap;
    expect(keymap.sensors.keys, [
      MathSensorIds.trackpoint,
      MathSensorIds.functions,
    ]);
    for (final layer in keymap.layers.values) {
      final stick = layer.sensorBindings[MathSensorIds.trackpoint];
      expect(stick, isA<DirectionBinding>(), reason: layer.name);
      final arrows = (stick! as DirectionBinding);
      expect(arrows.left, const KeyboardAction.arrowLeft());
      expect(arrows.right, const KeyboardAction.arrowRight());
      expect(arrows.up, const KeyboardAction.arrowUp());
      expect(arrows.down, const KeyboardAction.arrowDown());

      final radial =
          layer.sensorBindings[MathSensorIds.functions] as RadialMenuBinding;
      expect(radial.items, hasLength(RadialMenuBinding.maxItems));
      expect(
        radial.items.map((item) => item.label),
        containsAll(['sin', 'cos', 'tan', 'ln', 'log', '√', '∫', '∑']),
      );
    }
  });

  test('no cursor-arrow keys remain for the trackpoint to replace', () {
    final actions = MathKeymap.defaultKeymap.layers.values
        .expand((layer) => layer.bindings.values)
        .map((b) => b.action);
    expect(
      actions.where(
        (a) =>
            a is ArrowLeftAction ||
            a is ArrowRightAction ||
            a is ArrowUpAction ||
            a is ArrowDownAction,
      ),
      isEmpty,
    );
  });

  test('zero offers double and triple zero', () {
    final home = MathKeymap.defaultKeymap.layers[MathLayerIds.numbers]!;
    final zero = home.bindings.values.firstWhere(
      (b) => b.label == '0' && b.action is CharacterAction,
    );
    expect(zero.alternates.map((alt) => alt.label), containsAll(['00', '000']));
  });

  testWidgets('dragging from ƒ opens quick functions and inserts one', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: MathExampleView())),
    );
    await tester.pumpAndSettle();

    final menu = find.byKey(
      const ValueKey('region:${MathSensorIds.functions}'),
    );
    expect(menu, findsOneWidget);
    final gesture = await tester.startGesture(tester.getCenter(menu));
    await gesture.moveBy(const Offset(0, -110));
    await tester.pump();
    // The fan is open: its labels are on screen (the home layer has
    // no sin key of its own).
    expect(find.text('sin'), findsWidgets);

    await gesture.up();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.textContaining('last: —'), findsNothing);
  });

  testWidgets('pushing the trackpoint moves the cursor', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: MathExampleView())),
    );
    await tester.pumpAndSettle();

    final stick = find.byKey(
      const ValueKey('region:${MathSensorIds.trackpoint}'),
    );
    expect(stick, findsOneWidget);
    final gesture = await tester.startGesture(tester.getCenter(stick));
    await gesture.moveBy(const Offset(80, 0));
    await tester.pump(const Duration(milliseconds: 400));
    await gesture.up();
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.textContaining('ArrowRightAction'), findsOneWidget);
  });

  test('no alternate is a capital letter on any layer', () {
    bool isCapitalLabel(String? label) =>
        label != null &&
        label.length == 1 &&
        label == label.toUpperCase() &&
        label != label.toLowerCase();
    for (final layer in MathKeymap.defaultKeymap.layers.values) {
      for (final binding in layer.bindings.values) {
        for (final alternate in binding.alternates) {
          expect(
            isCapitalLabel(alternate.label),
            isFalse,
            reason: '${layer.name}: ${alternate.label}',
          );
        }
      }
    }
  });

  test('the ABC layer has a number row above the letters', () {
    final abc = MathKeymap.defaultKeymap.layers[MathLayerIds.abc]!;
    final labels = abc.bindings.values.map((b) => b.label).toList();
    expect(
      labels,
      containsAll(['1', '2', '3', '4', '5', '6', '7', '8', '9', '0']),
    );
  });
}
