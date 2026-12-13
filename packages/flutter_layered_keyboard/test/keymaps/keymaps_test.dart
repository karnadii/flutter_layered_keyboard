import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

/// The children of each row of [layer]'s layout, top to bottom.
List<List<LayoutChild>> _rows(KeyboardKeymap keymap, KeyboardLayer layer) {
  final root = keymap.layoutFor(layer.layoutId)!.root as ColumnNode;
  return [for (final row in root.children) (row.node as RowNode).children];
}

void main() {
  group('UsEnKeymap', () {
    test("does not contain a redundant 'shift' layer", () {
      final layers = UsEnKeymap.standard.layers;
      expect(layers.any((layer) => layer.name == 'shift'), isFalse);
    });

    test('keeps the expected active layers', () {
      final layers = UsEnKeymap.standard.layers;
      expect(
        layers.map((layer) => layer.name),
        unorderedEquals(['default', 'symbols', 'symbolsAlt', 'numbers']),
      );
    });
  });

  group('NumericKeymap', () {
    test('the bottom row contains a balanced Backspace key', () {
      final keymap = NumericKeymap.standard;
      final layer = keymap.layer('default')!;
      final bottomRow = _rows(keymap, layer).last;

      expect(bottomRow.map((child) => child.flex), [2, 1, 1]);
      final keys = layer.bindings.values.toList();
      final backspace = keys.firstWhere((key) => key.action is BackspaceAction);
      expect(backspace.label, '⌫');
    });
  });
}
