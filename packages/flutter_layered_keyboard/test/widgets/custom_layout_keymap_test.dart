import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// A layout mixing rows, a spanning grid cell and a nested column.
const KeyboardLayout _grid = KeyboardLayout(
  'grid',
  ColumnNode([
    LayoutChild.flex(
      RowNode([
        LayoutChild.flex(KeySlot('a'), 1),
        LayoutChild.flex(KeySlot('b'), 1),
      ]),
      1,
    ),
    LayoutChild.flex(
      GridNode(
        columns: 3,
        rows: 3,
        cells: [
          GridCell(node: KeySlot('zero'), column: 0, row: 0, columnSpan: 2),
          GridCell(
            node: ColumnNode([
              LayoutChild.flex(KeySlot('up'), 1),
              LayoutChild.flex(KeySlot('down'), 1),
            ]),
            column: 2,
            row: 0,
            rowSpan: 2,
          ),
          GridCell(node: KeySlot('dot'), column: 0, row: 1),
          GridCell(node: KeySlot('one'), column: 1, row: 1),
          // No binding: the slot stays empty space.
          GridCell(node: KeySlot('empty'), column: 2, row: 2),
        ],
      ),
      2,
    ),
  ]),
);

Keymap _keymap() => Keymap(
  name: 'grid',
  defaultLayerName: 'default',
  layouts: const [_grid],
  layers: [
    KeyboardLayer(
      name: 'default',
      layoutId: 'grid',
      bindings: {
        'a': KeyBinding.character('a'),
        'b': KeyBinding.character('b'),
        'zero': KeyBinding.character('0'),
        'dot': KeyBinding.character('.'),
        'one': KeyBinding.character('1'),
        'up': const KeyBinding(action: KeyboardAction.arrowUp(), label: '↑'),
        'down': const KeyBinding(
          action: KeyboardAction.arrowDown(),
          label: '↓',
        ),
      },
    ),
  ],
);

void main() {
  testWidgets('a custom tree layout places spanning and nested keys', (
    tester,
  ) async {
    final controller = LayeredKeyboardController(keymap: _keymap());
    addTearDown(controller.dispose);
    final events = <LayeredKeyboardEvent>[];
    controller.addKeyEventListener(events.add);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 400,
            child: LayeredKeyboard(
              controller: controller,
              feedback: KeyboardFeedback.none,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    Size keySize(String label) => tester.getSize(
      find.ancestor(
        of: find.text(label),
        matching: find.byType(LayeredKeyboardKey),
      ),
    );

    // The zero cell spans two grid columns; the dot is one column wide.
    expect(keySize('0').width, moreOrLessEquals(keySize('.').width * 2));
    // The nested column spans both grid rows, with one key per row.
    expect(keySize('↑').height, moreOrLessEquals(keySize('↓').height));
    expect(
      tester.getCenter(find.text('↑')).dy,
      lessThan(tester.getCenter(find.text('↓')).dy),
    );

    // An unbound slot draws no key.
    expect(find.text('empty'), findsNothing);

    await tester.tap(find.text('0'));
    await tester.pump();
    expect(
      events
          .where((event) => event.type == LayeredKeyboardEventType.keyTap)
          .single
          .character,
      '0',
    );

    await tester.tap(find.text('↑'));
    await tester.pump();
    expect(events.last.effectiveAction, isA<ArrowUpAction>());
  });
}
