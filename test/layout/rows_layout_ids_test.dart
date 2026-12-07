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
}
