import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/src/layout/rows_layout_builder.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('rows name slots by position, gaps included', () {
    final rows = buildRowsLayout('letters', [
      [KeyBinding.char('a'), const RowGap(flex: 0.5), KeyBinding.char('b')],
      [KeyBinding.char('c')],
    ]);

    expect(rows.layout.keyIds.map((id) => id.value), [
      'auto:0:0',
      'auto:0:2',
      'auto:1:0',
    ]);
    expect(
      rows.bindings[const KeyId('auto:0:0')]!.action,
      isA<CharacterAction>(),
    );
    expect(
      rows.bindings[const KeyId('auto:1:0')]!.action,
      isA<CharacterAction>(),
    );
  });

  test('a repeated binding id keeps both keys', () {
    const left = KeyBinding.shift();
    const right = KeyBinding.shift();

    final rows = buildRowsLayout('letters', [
      [left, KeyBinding.char('a'), right],
    ]);

    final ids = rows.bindings.values.map((key) => key.id).toList();
    expect(ids, [const KeyId('shift'), null, const KeyId('shift')]);
  });

  test('a row is as tall as its tallest child', () {
    const column = ColumnNode([
      LayoutChild.flex(KeySlot(KeyId('a')), 1),
      LayoutChild.flex(KeySlot(KeyId('b')), 1),
    ]);
    const row = RowNode([
      LayoutChild.flex(column, 1),
      LayoutChild.flex(KeySlot(KeyId('c')), 1),
    ]);

    expect(row.intrinsicUnits, 2);
    expect(const RowNode([]).intrinsicUnits, 1);
  });

  test('rows reject non-finite widths', () {
    expect(
      () => buildRowsLayout('letters', [
        [const RowGap(flex: double.infinity)],
      ]),
      throwsArgumentError,
    );
    expect(
      () => buildRowsLayout('letters', [
        [
          const RowSpan(
            KeyBinding(action: KeyboardAction.character('a')),
            double.infinity,
          ),
        ],
      ]),
      throwsArgumentError,
    );
  });

  test('every slot maps to the key that built it, at its width', () {
    const first = KeyBinding(
      action: KeyboardAction.character('a'),
      label: 'a',
      id: KeyId('letter'),
    );
    const second = KeyBinding(
      action: KeyboardAction.character('b'),
      label: 'b',
      id: KeyId('letter'),
    );
    const plain = KeyBinding(action: KeyboardAction.character('c'), label: 'c');

    final rows = buildRowsLayout('letters', [
      [first, const RowSpan(KeyBinding.noop(), 2), second],
      [plain],
    ]);

    expect(rows.layout.keyIds.map((id) => id.value), [
      'auto:0:0',
      'auto:0:1',
      'auto:0:2',
      'auto:1:0',
    ]);
    expect(rows.bindings[const KeyId('auto:0:0')], first);
    expect(rows.bindings[const KeyId('auto:0:2')], second);
    expect(rows.bindings[const KeyId('auto:1:0')], plain);
    expect(rows.bindings, hasLength(4));

    final firstRow = rows.layout.root as ColumnNode;
    final widths = (firstRow.children.first.node as RowNode).children;
    expect(widths.map((child) => child.flex), [1, 2, 1]);
  });
}
