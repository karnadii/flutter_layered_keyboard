import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

/// The children of each row of [layer]'s layout, top to bottom.
List<List<LayoutChild>> _rows(KeyboardKeymap keymap, KeyboardLayer layer) {
  final root = keymap.layoutFor(layer.layoutId)!.root as ColumnNode;
  return [for (final row in root.children) (row.node as RowNode).children];
}

void main() {
  group('CalculatorKeymap', () {
    test('every row of the default layer sums flex to 4.0', () {
      final keymap = CalculatorKeymap.defaultKeymap;
      final rows = _rows(keymap, keymap.layers['default']!);
      for (var i = 0; i < rows.length; i++) {
        final sum = rows[i].fold<double>(0.0, (total, child) {
          return total + (child.flex ?? child.units ?? 0);
        });
        expect(
          sum,
          equals(4.0),
          reason: 'row $i flex sum should be 4.0 but was $sum',
        );
      }
    });

    test("the 'C' key uses the clear action", () {
      final keys = CalculatorKeymap.defaultKeymap.layers['default']!.bindings;
      final cKey = keys.values.firstWhere((key) => key.label == 'C');
      expect(cKey.action, isA<ClearAction>());
    });
  });

  group('UsEnKeymap', () {
    test("does not contain a redundant 'shift' layer", () {
      final layers = UsEnKeymap.defaultKeymap.layers;
      expect(layers.containsKey('shift'), isFalse);
    });

    test('keeps the expected active layers', () {
      final layers = UsEnKeymap.defaultKeymap.layers;
      expect(
        layers.keys,
        unorderedEquals(['default', 'symbols', 'symbolsAlt', 'numbers']),
      );
    });
  });

  group('NumericKeymap', () {
    test('the bottom row contains a balanced Backspace key', () {
      final keymap = NumericKeymap.defaultKeymap;
      final layer = keymap.layers['default']!;
      final bottomRow = _rows(keymap, layer).last;

      expect(bottomRow.map((child) => child.flex), [2, 1, 1]);
      final keys = layer.bindings.values.toList();
      final backspace = keys.firstWhere((key) => key.action is BackspaceAction);
      expect(backspace.label, '⌫');
    });
  });

  group('NavigationKeymap', () {
    test('the backspace key uses the backspace_outlined icon', () {
      final keys = NavigationKeymap.defaultKeymap.layers['default']!.bindings;
      final backspaceKey = keys.values.firstWhere((key) => key.label == '⌫');
      expect(backspaceKey.icon, equals(Icons.backspace_outlined));
    });

    test('the up arrow is right above the down arrow', () {
      final keymap = NavigationKeymap.defaultKeymap;
      final layer = keymap.layers['default']!;
      final rows = [
        for (final row in _rows(keymap, layer))
          [
            for (final child in row)
              layer.bindings[(child.node as KeySlot).id]!.label,
          ],
      ];

      expect(rows[0][2], '↑');
      expect(rows[1].sublist(1, 4), ['←', '↓', '→']);
    });

    test('no cell uses the noop action', () {
      final keys = NavigationKeymap.defaultKeymap.layers['default']!.bindings;

      expect(
        keys.values.where((key) => key.action is NoopAction),
        isEmpty,
        reason: 'empty cells must not announce a phantom "No action" button',
      );
    });

    test('navigation keys remain present and unchanged', () {
      final keys = NavigationKeymap
          .defaultKeymap
          .layers['default']!
          .bindings
          .values
          .toList();

      KeyBinding keyWithLabel(String label) =>
          keys.firstWhere((key) => key.label == label);

      expect(keyWithLabel('↑').action, isA<ArrowUpAction>());
      expect(keyWithLabel('←').action, isA<ArrowLeftAction>());
      expect(keyWithLabel('↓').action, isA<ArrowDownAction>());
      expect(keyWithLabel('→').action, isA<ArrowRightAction>());
      expect(keyWithLabel('Home').action, isA<HomeAction>());
      expect(keyWithLabel('End').action, isA<EndAction>());
      expect(keyWithLabel('PgUp').action, isA<PageUpAction>());
      expect(keyWithLabel('PgDn').action, isA<PageDownAction>());
      expect(keyWithLabel('↵').action, isA<EnterAction>());
      expect(keyWithLabel('⌫').action, isA<BackspaceAction>());
    });
  });
}
