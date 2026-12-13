import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _Harness {
  _Harness(this.controller, this.events);

  final LayeredKeyboardController controller;
  final List<LayeredKeyboardEvent> events;

  List<LayeredKeyboardEvent> ofType(LayeredKeyboardEventType type) =>
      events.where((event) => event.type == type).toList();
}

Future<_Harness> _pump(
  WidgetTester tester,
  Keymap keymap, {
  double width = 300,
}) async {
  final controller = LayeredKeyboardController(keymap: keymap);
  addTearDown(controller.dispose);
  final events = <LayeredKeyboardEvent>[];
  controller.addKeyEventListener(events.add);
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: width,
            child: LayeredKeyboard(
              controller: controller,
              theme: KeyboardThemes.materialLight,
              feedback: KeyboardFeedback.none,
              behavior: const KeyboardBehavior(showPressPopups: false),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return _Harness(controller, events);
}

Keymap _keymap(List<List<RowItem>> rows) => Keymap(
  name: 'test',
  defaultLayerName: 'default',
  layers: [KeyboardLayer.rows('default', rows)],
);

Rect _cell(WidgetTester tester, String label) => tester.getRect(
  find.byWidgetPredicate(
    (widget) => widget is LayeredKeyboardKey && widget.binding.label == label,
  ),
);

void main() {
  testWidgets('each part of a stacked split types its own key', (tester) async {
    final harness = await _pump(
      tester,
      _keymap([
        [
          RowSplit.vertical([
            KeyBinding.character('a'),
            KeyBinding.character('b'),
          ]),
        ],
      ]),
    );

    await tester.tapAt(_cell(tester, 'a').center);
    await tester.pump();
    await tester.tapAt(_cell(tester, 'b').center);
    await tester.pump();

    expect(
      harness
          .ofType(LayeredKeyboardEventType.keyTap)
          .map((event) => event.character),
      ['a', 'b'],
    );
  });

  testWidgets('each part of a side-by-side split types its own key', (
    tester,
  ) async {
    final harness = await _pump(
      tester,
      _keymap([
        [
          RowSplit.horizontal([
            KeyBinding.character('a'),
            KeyBinding.character('b'),
          ]),
        ],
      ]),
    );

    await tester.tapAt(_cell(tester, 'a').center);
    await tester.pump();
    await tester.tapAt(_cell(tester, 'b').center);
    await tester.pump();

    expect(
      harness
          .ofType(LayeredKeyboardEventType.keyTap)
          .map((event) => event.character),
      ['a', 'b'],
    );
  });

  testWidgets('a transparent part falls through to the same part below', (
    tester,
  ) async {
    final harness = await _pump(
      tester,
      Keymap(
        name: 'test',
        defaultLayerName: 'base',
        layers: [
          KeyboardLayer.rows('base', [
            [
              RowSplit.vertical([
                KeyBinding.character('a'),
                KeyBinding.character('b'),
              ]),
            ],
          ]),
          KeyboardLayer.rows('top', [
            [
              const RowSplit.vertical([
                KeyBinding.transparent(),
                KeyBinding.transparent(),
              ]),
            ],
          ]),
        ],
      ),
    );
    harness.controller.toggleLayer('top');
    await tester.pump();

    await tester.tapAt(_cell(tester, 'a').center);
    await tester.pump();
    await tester.tapAt(_cell(tester, 'b').center);
    await tester.pump();

    expect(
      harness
          .ofType(LayeredKeyboardEventType.keyTap)
          .map((event) => event.character),
      ['a', 'b'],
    );
  });

  testWidgets('keys are built in reading order around a split', (tester) async {
    await _pump(
      tester,
      _keymap([
        [
          KeyBinding.character('a'),
          RowSplit.vertical([
            KeyBinding.character('b'),
            KeyBinding.character('c'),
          ]),
          KeyBinding.character('d'),
        ],
      ]),
    );

    expect(
      tester
          .widgetList<LayeredKeyboardKey>(find.byType(LayeredKeyboardKey))
          .map((key) => key.binding.label),
      ['a', 'b', 'c', 'd'],
    );
  });
}
