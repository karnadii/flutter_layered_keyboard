import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/src/layout/layout_node.dart';
import 'package:flutter_layered_keyboard/src/layout/rows_layout_builder.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a repeated key id is kept once and suffixed after that', () {
    const shift = KeyDefinition.transparent(id: KeyId('shift'));
    const taken = KeyDefinition.transparent(id: KeyId('shift#1'));

    final layout = layoutFromRows('letters', const [
      [shift, shift, taken],
    ]);

    expect(layout.keyIds.map((id) => id.value), [
      'shift',
      'shift#2',
      'shift#1',
    ]);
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

  test('every slot maps to the key that built it', () {
    const first = KeyDefinition(
      action: KeyboardAction.character('a'),
      label: 'a',
      id: KeyId('letter'),
    );
    const second = KeyDefinition(
      action: KeyboardAction.character('b'),
      label: 'b',
      id: KeyId('letter'),
    );
    const plain = KeyDefinition(
      action: KeyboardAction.character('c'),
      label: 'c',
    );

    final rows = buildRowsLayout('letters', const [
      [first, KeyDefinition.spacer(flex: 2), second],
      [plain],
    ]);

    expect(rows.layout.keyIds.map((id) => id.value), [
      'letter',
      'letter#1',
      'auto:1:0',
    ]);
    expect(rows.keys[const KeyId('letter')], same(first));
    expect(rows.keys[const KeyId('letter#1')], same(second));
    expect(rows.keys[const KeyId('auto:1:0')], same(plain));
    expect(rows.keys, hasLength(3));
  });
}
