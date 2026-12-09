import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  List<List<LayoutChild>> rowsOf(KeyboardKeymap keymap) {
    final layout = keymap.layoutFor(keymap.layers['default']!.layoutId)!;
    return [
      for (final row in (layout.root as ColumnNode).children)
        (row.node as RowNode).children,
    ];
  }

  final pads = <String, KeyboardKeymap>{
    'digit pad': DigitPadKeymap.defaultKeymap,
    'phone': PhoneKeymap.defaultKeymap,
    'date and time': DateTimeKeymap.defaultKeymap,
    'numeric': NumericKeymap.defaultKeymap,
    'decimal': NumericKeymap.decimalKeymap,
    'signed': NumericKeymap.signedKeymap,
    'calculator': CalculatorKeymap.defaultKeymap,
    'navigation': NavigationKeymap.defaultKeymap,
  };

  for (final MapEntry(key: name, value: keymap) in pads.entries) {
    test('every row of the $name pad has the same width', () {
      final widths = {
        for (final row in rowsOf(keymap))
          row.fold<double>(0, (sum, child) => sum + (child.flex ?? 0)),
      };
      expect(widths, hasLength(1));
    });
  }

  for (final name in ['phone', 'date and time', 'decimal', 'signed']) {
    test('the $name pad keeps Backspace above Enter', () {
      final keymap = pads[name]!;
      final bindings = keymap.layers['default']!.bindings;
      final lastColumn = [
        for (final row in rowsOf(keymap))
          bindings[(row.last.node as KeySlot).id]!.action,
      ];
      expect(lastColumn[2], isA<BackspaceAction>());
      expect(lastColumn[3], isA<EnterAction>());
    });
  }

  test('the date and time pad types a full timestamp', () {
    final actions = DateTimeKeymap.defaultKeymap.layers['default']!.bindings;
    final typed = {
      for (final key in actions.values)
        if (key.action case CharacterAction(:final value)) value,
    };
    expect(typed, containsAll(['0', '9', '-', '/', ':']));
    expect(
      actions.values.map((key) => key.action),
      contains(isA<SpaceAction>()),
    );
  });

  for (final keymap in [EmailKeymap.defaultKeymap, UrlKeymap.defaultKeymap]) {
    test('${keymap.name} changes only the letters layer', () {
      for (final layer in UsEnKeymap.defaultKeymap.layers.values) {
        if (layer.name == 'default') continue;
        expect(keymap.layers[layer.name]!.bindings, layer.bindings);
      }
    });
  }
}
