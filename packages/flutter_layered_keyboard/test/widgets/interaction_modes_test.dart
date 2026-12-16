import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/src/widgets/keyboard_sensor_surface.dart';
import 'package:flutter_test/flutter_test.dart';

import 'keyboard_harness.dart';

Keymap _sensorKeymap() => Keymap(
  name: 'select',
  defaultLayerName: 'default',
  layouts: const [
    KeyboardLayout(
      'main',
      RowNode([
        LayoutChild.flex(KeySlot('a'), 1),
        LayoutChild.flex(SensorSlot('pad'), 1),
        LayoutChild.flex(KeySlot('gap'), 1),
        LayoutChild.flex(KeySlot('b'), 1),
      ]),
    ),
  ],
  sensors: const {'pad': DPadSensor()},
  layers: [
    KeyboardLayer(
      name: 'default',
      layoutId: 'main',
      bindings: {
        'a': KeyBinding.character('a'),
        'b': KeyBinding.character('b'),
      },
      sensorBindings: const {'pad': DirectionBinding.arrows()},
    ),
  ],
);

Future<KeyboardHarness> _pump(
  WidgetTester tester, {
  required KeyboardInteraction interaction,
  ValueChanged<KeySelection>? onKeySelected,
  bool enableFocusNavigation = false,
  KeyMarks? marks,
  KeyboardStrings? strings,
}) async {
  final controller = LayeredKeyboardController(keymap: _sensorKeymap());
  addTearDown(controller.dispose);
  await pumpHosted(
    tester,
    LayeredKeyboard(
      controller: controller,
      theme: KeyboardTheme.materialLight,
      feedback: KeyboardFeedback.none,
      interaction: interaction,
      onKeySelected: onKeySelected,
      marks: marks,
      strings: strings,
      behavior: KeyboardBehavior(enableFocusNavigation: enableFocusNavigation),
    ),
  );
  return KeyboardHarness(controller);
}

List<String?> _customActionLabels(SemanticsNode node) => [
  for (final id
      in node.getSemanticsData().customSemanticsActionIds ?? const <int>[])
    CustomSemanticsAction.getAction(id)?.label,
];

void main() {
  group('select mode', () {
    testWidgets('a tap on a key selects it and runs nothing', (tester) async {
      final selections = <KeySelection>[];
      final harness = await _pump(
        tester,
        interaction: KeyboardInteraction.select,
        onKeySelected: selections.add,
      );

      await tester.tap(find.text('a'));
      await tester.pumpAndSettle();

      expect(selections, hasLength(1));
      final selection = selections.single;
      expect(selection.slotId, 'a');
      expect(selection.layerName, 'default');
      expect(selection.binding?.label, 'a');
      expect(selection.isSensor, isFalse);
      expect(selection.sensorBinding, isNull);
      expect(selection.bounds.width, greaterThan(0));
      expect(harness.events, isEmpty);
      expect(harness.controller.pressedBindings.value, isEmpty);
    });

    testWidgets('a tap on an empty slot selects the slot', (tester) async {
      final selections = <KeySelection>[];
      final harness = await _pump(
        tester,
        interaction: KeyboardInteraction.select,
        onKeySelected: selections.add,
      );

      final aCenter = tester.getCenter(find.text('a'));
      final bCenter = tester.getCenter(find.text('b'));
      await tester.tapAt((aCenter + bCenter) / 2);
      await tester.pumpAndSettle();

      expect(selections, hasLength(1));
      expect(selections.single.slotId, 'gap');
      expect(selections.single.binding, isNull);
      expect(selections.single.isSensor, isFalse);
      expect(harness.events, isEmpty);
    });

    testWidgets('a tap on a sensor selects the sensor', (tester) async {
      final selections = <KeySelection>[];
      final harness = await _pump(
        tester,
        interaction: KeyboardInteraction.select,
        onKeySelected: selections.add,
      );

      await tester.tap(find.byType(KeyboardSensorSurface));
      await tester.pumpAndSettle();

      expect(selections, hasLength(1));
      final selection = selections.single;
      expect(selection.slotId, 'pad');
      expect(selection.isSensor, isTrue);
      expect(selection.binding, isNull);
      expect(selection.sensorBinding, isA<DirectionBinding>());
      expect(harness.events, isEmpty);
    });

    testWidgets('Enter on the focused key selects it', (tester) async {
      final selections = <KeySelection>[];
      await _pump(
        tester,
        interaction: KeyboardInteraction.select,
        onKeySelected: selections.add,
      );

      Focus.of(tester.element(find.text('a'))).requestFocus();
      await tester.pumpAndSettle();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();

      expect(selections, hasLength(1));
      expect(selections.single.slotId, 'a');
    });

    testWidgets('the tap action is Select for screen readers', (tester) async {
      final handle = tester.ensureSemantics();
      await _pump(
        tester,
        interaction: KeyboardInteraction.select,
        onKeySelected: (_) {},
      );

      final node = tester.getSemantics(find.text('a'));
      final data = node.getSemanticsData();
      expect(data.label, contains('a'));
      expect(data.hasAction(SemanticsAction.tap), isTrue);
      final labels = [
        for (final id in data.customSemanticsActionIds ?? const <int>[])
          CustomSemanticsAction.getAction(id)?.label,
      ];
      expect(labels, contains('Select'));
      handle.dispose();
    });

    testWidgets('the Select action is spoken through the keyboard strings', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await _pump(
        tester,
        interaction: KeyboardInteraction.select,
        onKeySelected: (_) {},
        strings: const KeyboardStrings(select: 'Choisir'),
      );

      final labels = _customActionLabels(tester.getSemantics(find.text('a')));
      expect(labels, contains('Choisir'));
      expect(labels, isNot(contains('Select')));
      handle.dispose();
    });

    testWidgets('switching modes while a key is held releases it', (
      tester,
    ) async {
      final selections = <KeySelection>[];
      final harness = await _pump(
        tester,
        interaction: KeyboardInteraction.typing,
      );

      final gesture = await tester.startGesture(
        tester.getCenter(find.text('a')),
      );
      await tester.pump();
      expect(harness.count(LayeredKeyboardEventType.keyDown), 1);

      await tester.pumpWidget(
        _hosted(
          harness.controller,
          interaction: KeyboardInteraction.select,
          onKeySelected: selections.add,
        ),
      );
      await tester.pumpAndSettle();

      expect(harness.count(LayeredKeyboardEventType.keyUp), 1);
      expect(harness.count(LayeredKeyboardEventType.keyTap), 0);
      expect(harness.controller.pressedBindings.value, isEmpty);

      await gesture.up();
      await tester.pumpAndSettle();
      expect(harness.count(LayeredKeyboardEventType.keyUp), 1);
      expect(selections, isEmpty);
    });
  });

  group('display mode', () {
    testWidgets('pointers pass through to the widgets behind', (tester) async {
      var behindTaps = 0;
      final controller = LayeredKeyboardController(keymap: _sensorKeymap());
      addTearDown(controller.dispose);
      final harness = KeyboardHarness(controller);
      await tester.pumpWidget(
        MaterialApp(
          home: Stack(
            children: [
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => behindTaps++,
                  child: const ColoredBox(color: Color(0xFF000000)),
                ),
              ),
              Align(
                alignment: Alignment.bottomCenter,
                child: SizedBox(
                  width: 400,
                  child: LayeredKeyboard(
                    controller: controller,
                    theme: KeyboardTheme.materialLight,
                    feedback: KeyboardFeedback.none,
                    interaction: KeyboardInteraction.display,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tapAt(tester.getCenter(find.text('a')));
      await tester.pumpAndSettle();

      expect(behindTaps, 1);
      expect(harness.events, isEmpty);
    });

    testWidgets('showPressed paints and semantics are read-only', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final harness = await _pump(
        tester,
        interaction: KeyboardInteraction.display,
      );

      final node = tester.getSemantics(find.text('a'));
      final data = node.getSemanticsData();
      expect(data.hasAction(SemanticsAction.tap), isFalse);
      expect(data.label, contains('a'));

      harness.controller.showPressed('a', isPressed: true);
      await tester.pumpAndSettle();
      expect(harness.controller.pressedKeyIds.value, {'a'});
      expect(harness.events, isEmpty);

      await tester.tap(find.text('a'), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(harness.events, isEmpty);
      handle.dispose();
    });
  });

  testWidgets('LayeredKeyboardInput passes the mode through', (tester) async {
    final selections = <KeySelection>[];
    final textController = TextEditingController();
    addTearDown(textController.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: LayeredKeyboardInput(
          interaction: KeyboardInteraction.select,
          onKeySelected: selections.add,
          child: Scaffold(body: TextField(controller: textController)),
        ),
      ),
    );
    await tester.tap(find.byType(TextField));
    await tester.pumpAndSettle();

    await tester.tap(find.text('a'));
    await tester.pumpAndSettle();

    expect(selections, hasLength(1));
    expect(selections.single.binding?.label, 'a');
    expect(textController.text, isEmpty);
  });
}

/// The `pumpHosted` widget around a keyboard driven by [controller],
/// for rebuilding the same keyboard in another interaction mode.
Widget _hosted(
  LayeredKeyboardController controller, {
  required KeyboardInteraction interaction,
  ValueChanged<KeySelection>? onKeySelected,
}) {
  return WidgetsApp(
    color: const Color(0xFF000000),
    builder: (context, _) => Overlay.wrap(
      child: Align(
        alignment: Alignment.bottomCenter,
        child: SizedBox(
          width: 400,
          child: LayeredKeyboard(
            controller: controller,
            theme: KeyboardTheme.materialLight,
            feedback: KeyboardFeedback.none,
            interaction: interaction,
            onKeySelected: onKeySelected,
          ),
        ),
      ),
    ),
  );
}
