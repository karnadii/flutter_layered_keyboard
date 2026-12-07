import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

void main() {
  group('CalculatorKeymap', () {
    test('every row of the default layer sums flex to 4.0', () {
      final rows = CalculatorKeymap.defaultKeymap.layers['default']!.rows;
      for (var i = 0; i < rows.length; i++) {
        final sum = rows[i].fold<double>(0.0, (total, key) => total + key.flex);
        expect(
          sum,
          equals(4.0),
          reason: 'row $i flex sum should be 4.0 but was $sum',
        );
      }
    });

    test("the 'C' key uses the clear action", () {
      final rows = CalculatorKeymap.defaultKeymap.layers['default']!.rows;
      final cKey = rows[0].firstWhere((key) => key.label == 'C');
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
      final rows = NumericKeymap.defaultKeymap.layers['default']!.rows;
      final bottomRow = rows.last;

      expect(bottomRow.map((key) => key.flex), [3, 1, 1]);
      expect(bottomRow[1].action, isA<BackspaceAction>());
      expect(bottomRow[1].label, '⌫');
    });
  });

  group('NavigationKeymap', () {
    test('the backspace key uses the backspace_outlined icon', () {
      final rows = NavigationKeymap.defaultKeymap.layers['default']!.rows;
      final backspaceKey = rows
          .expand((row) => row)
          .firstWhere((key) => key.label == '⌫');
      expect(backspaceKey.icon, equals(Icons.backspace_outlined));
    });

    test('no cell uses the noop action and there are at least 6 spacers', () {
      final keys = NavigationKeymap.defaultKeymap.layers['default']!.rows
          .expand((row) => row)
          .toList();

      expect(
        keys.where((key) => key.action is NoopAction),
        isEmpty,
        reason: 'empty cells must not announce a phantom "No action" button',
      );
      expect(
        keys.where((key) => key.action is SpacerAction).length,
        greaterThanOrEqualTo(6),
      );
    });

    test('navigation keys remain present and unchanged', () {
      final keys = NavigationKeymap.defaultKeymap.layers['default']!.rows
          .expand((row) => row)
          .toList();

      KeyDefinition keyWithLabel(String label) =>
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
