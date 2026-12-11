import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard_example/math_example.dart';
import 'package:flutter_layered_keyboard_example/math_keymap.dart';
import 'package:flutter_layered_keyboard_example/math_word_composer.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('validates with three four-row layouts and no Greek layout', () {
    final keymap = MathKeymap.defaultKeymap;
    expect(() => keymap.validate(), returnsNormally);
    expect(keymap.layers.keys, [
      MathLayerIds.numbers,
      MathLayerIds.functions,
      MathLayerIds.abc,
    ]);
  });

  test('each bottom row carries layer keys to the other two layouts', () {
    final keymap = MathKeymap.defaultKeymap;
    for (final layer in keymap.layers.values) {
      final switches = layer.bindings.values
          .map((b) => b.action)
          .whereType<LayerToAction>()
          .toList();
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

  test('digits stay pinned on the four-row home layout', () {
    final home = MathKeymap.defaultKeymap.layers[MathLayerIds.numbers]!;
    final labels = home.bindings.values.map((b) => b.label).toList();
    expect(
      labels,
      containsAll([
        'x',
        'y',
        'π',
        'θ',
        'e',
        'ans',
        '0',
        '1',
        '2',
        '3',
        '4',
        '5',
        '6',
        '7',
        '8',
        '9',
        '.',
        ',',
        '%',
      ]),
    );
    // Relations were demoted off the home row: alternates and panel.
    expect(labels, isNot(contains('<')));
    expect(labels, isNot(contains('≤')));
    final equals = home.bindings.values.firstWhere((b) => b.label == '=');
    expect(
      equals.alternates.map((alt) => alt.label),
      containsAll(['≠', '≤', '≥']),
    );
  });

  test('a trackpoint rides every layer, and no radial remains', () {
    final keymap = MathKeymap.defaultKeymap;
    expect(keymap.sensors.keys, [MathSensorIds.trackpoint]);
    for (final layer in keymap.layers.values) {
      final stick = layer.sensorBindings[MathSensorIds.trackpoint];
      expect(stick, isA<DirectionBinding>(), reason: layer.name);
      final arrows = stick! as DirectionBinding;
      expect(arrows.left, const KeyboardAction.arrowLeft());
      expect(arrows.right, const KeyboardAction.arrowRight());
      expect(arrows.up, const KeyboardAction.arrowUp());
      expect(arrows.down, const KeyboardAction.arrowDown());
      expect(
        layer.sensorBindings.values.whereType<RadialMenuBinding>(),
        isEmpty,
        reason: layer.name,
      );
    }
  });

  test('no cursor-arrow keys remain; the trackpoint moves the cursor', () {
    for (final layer in MathKeymap.defaultKeymap.layers.values) {
      final actions = layer.bindings.values.map((b) => b.action).toList();
      expect(
        actions.where(
          (a) =>
              a is ArrowLeftAction ||
              a is ArrowRightAction ||
              a is ArrowUpAction ||
              a is ArrowDownAction,
        ),
        isEmpty,
        reason: layer.name,
      );
    }
  });

  test('the home zero is a plain digit with no alternates', () {
    final home = MathKeymap.defaultKeymap.layers[MathLayerIds.numbers]!;
    final zero = home.bindings.values.firstWhere(
      (b) => b.label == '0' && b.action is CharacterAction,
    );
    expect(zero.alternates, isEmpty);
  });

  testWidgets('the ƒx key opens the functions panel and inserts a pick', (
    tester,
  ) async {
    // The panel grows the keyboard by its header height, which the
    // default test surface is too short for.
    tester.view.physicalSize = const Size(800, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: MathExampleView())),
    );
    await tester.pumpAndSettle();

    final keyboard = find.byType(LayeredKeyboard);
    await tester.tap(
      find.descendant(of: keyboard, matching: find.text('\u0192x')),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('math-functions-list')), findsOneWidget);

    // One scrolling list with every section; the Trig tab scrolls it
    // to the Trig section, where csc lives below Frequent.
    await tester.tap(find.text('Trig'));
    await tester.pumpAndSettle();
    expect(find.text('csc'), findsWidgets);
    bool tabSelected(String label) => tester
        .widgetList<KeyboardBarButton>(find.byType(KeyboardBarButton))
        .any((button) => button.label == label && button.selected);
    expect(tabSelected('Trig'), isTrue);

    // Scrolling the one list moves the highlight with it.
    await tester.drag(
      find.byKey(const ValueKey('math-functions-list')),
      const Offset(0, -800),
    );
    await tester.pumpAndSettle();
    expect(tabSelected('Frequent'), isFalse);

    // The letters below type into the panel's search, not the field:
    // searching csc surfaces a long-tail function the home layer does
    // not carry.
    for (final letter in ['c', 's', 'c']) {
      await tester.tap(
        find.descendant(of: keyboard, matching: find.text(letter)),
      );
      await tester.pump();
    }
    expect(find.byKey(const ValueKey('math-functions-query')), findsOneWidget);
    expect(
      tester
          .widget<Text>(find.byKey(const ValueKey('math-functions-query')))
          .data,
      'csc',
    );
    // The chip and the query box both read csc; the chip comes first.
    expect(find.text('csc'), findsNWidgets(2));

    await tester.tap(find.text('csc').first);
    await tester.pumpAndSettle();

    // The pick inserted csc() at the end, cursor inside its
    // parentheses, and the panel stayed open for the next pick.
    expect(find.byKey(const ValueKey('math-functions-list')), findsOneWidget);
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.controller!.text, endsWith('csc()'));
    expect(
      field.controller!.selection.extentOffset,
      field.controller!.text.length - 1,
    );

    // Only the panel's own back button closes it.
    await tester.tap(find.bySemanticsLabel('Back to keyboard'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('math-functions-list')), findsNothing);
  });

  testWidgets('Enter is accent-filled from the keyboard theme', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: MathExampleView())),
    );
    await tester.pumpAndSettle();

    final enter = tester.widget<LayeredKeyboardKey>(
      find.byWidgetPredicate(
        (widget) =>
            widget is LayeredKeyboardKey &&
            widget.definition.action is EnterAction,
      ),
    );
    final override = enter.definition.themeOverride!;
    final theme = KeyboardThemes.materialDark;
    // Fill and pressed both come from the theme's primary pair, so the
    // chosen state stays vivid instead of the muted action tone.
    expect(override.actionKeyColor, theme.primaryKeyColor);
    expect(override.actionKeyPressedColor, theme.primaryKeyPressedColor);
    expect(override.hintColor, theme.primaryKeyTextColor);
  });

  test('typed names convert: sin( opens, pi+ becomes π+', () {
    final handler = TextInputHandler(wordComposer: const MathWordComposer());
    addTearDown(handler.dispose);
    LayeredKeyboardEvent typed(String char) => LayeredKeyboardEvent(
      type: LayeredKeyboardEventType.keyTap,
      key: KeyBinding.char(char),
      layerName: MathLayerIds.abc,
    );

    var value = TextEditingValue.empty;
    for (final char in 'sin('.split('')) {
      value = handler.applyEventToValue(value, typed(char));
    }
    expect(value.text, 'sin(');
    expect(value.selection.extentOffset, 4);

    final constants = TextInputHandler(wordComposer: const MathWordComposer());
    addTearDown(constants.dispose);
    var other = TextEditingValue.empty;
    for (final char in 'pi+'.split('')) {
      other = constants.applyEventToValue(other, typed(char));
    }
    expect(other.text, 'π+');
    expect(other.selection.extentOffset, 2);
  });

  testWidgets('the keyboard keeps its height on the letters layer', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: MathExampleView())),
    );
    await tester.pumpAndSettle();
    final homeHeight = tester.getSize(find.byType(LayeredKeyboard)).height;

    await tester.tap(
      find.descendant(
        of: find.byType(LayeredKeyboard),
        matching: find.text('ABC'),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.getSize(find.byType(LayeredKeyboard)).height, homeHeight);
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

  test('the ABC layer is four rows with no number row', () {
    final abc = MathKeymap.defaultKeymap.layers[MathLayerIds.abc]!;
    final labels = abc.bindings.values.map((b) => b.label).toList();
    for (final digit in '1234567890'.split('')) {
      expect(labels, isNot(contains(digit)), reason: digit);
    }
    // QWERTY (10) + home (9) + shift row (shift, 7 letters, backspace)
    // + bottom row (123, fx, parens, space, enter).
    expect(abc.bindings, hasLength(34));
  });
}
