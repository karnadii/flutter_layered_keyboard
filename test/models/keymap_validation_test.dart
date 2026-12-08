import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';

KeyboardLayout _layout(String id, List<String> slots) => KeyboardLayout(
  id,
  ColumnNode([
    LayoutChild.flex(
      RowNode([
        for (final slot in slots) LayoutChild.flex(KeySlot(KeyId(slot)), 1),
      ]),
      1,
    ),
  ]),
);

void main() {
  group('KeyboardKeymap validation', () {
    test('rejects a layer with an unknown layout id', () {
      final keymap = KeyboardKeymap(
        name: 'bad',
        defaultLayerName: 'default',
        layouts: {
          'letters': _layout('letters', ['a']),
        },
        layers: {
          'default': KeyboardLayer(
            name: 'default',
            layoutId: 'missing',
            bindings: {const KeyId('a'): KeyBinding.char('a')},
          ),
        },
      );

      expect(
        keymap.validate,
        throwsA(
          isA<ArgumentError>().having(
            (error) => error.message,
            'message',
            contains('Unknown layout id "missing"'),
          ),
        ),
      );
    });

    test('rejects a binding with no slot', () {
      final keymap = KeyboardKeymap(
        name: 'bad',
        defaultLayerName: 'default',
        layouts: {
          'letters': _layout('letters', ['a']),
        },
        layers: {
          'default': KeyboardLayer(
            name: 'default',
            layoutId: 'letters',
            bindings: {const KeyId('b'): KeyBinding.char('b')},
          ),
        },
      );

      expect(
        keymap.validate,
        throwsA(
          isA<ArgumentError>().having(
            (error) => error.message,
            'message',
            contains('has no slot'),
          ),
        ),
      );
    });

    test('a slot without a binding is empty space', () {
      final keymap = KeyboardKeymap(
        name: 'partial',
        defaultLayerName: 'default',
        layouts: {
          'letters': _layout('letters', ['a', 'b']),
        },
        layers: {
          'default': KeyboardLayer(
            name: 'default',
            layoutId: 'letters',
            bindings: {const KeyId('a'): KeyBinding.char('a')},
          ),
        },
      );

      expect(keymap.validate, returnsNormally);
    });

    test('rejects two different layouts with one id', () {
      final keymap = KeyboardKeymap(
        name: 'bad',
        defaultLayerName: 'default',
        layouts: {
          'default': _layout('default', ['a']),
        },
        layers: {
          'default': KeyboardLayer.rows('default', [
            [KeyBinding.char('b')],
          ]),
        },
      );

      expect(
        keymap.validate,
        throwsA(
          isA<ArgumentError>().having(
            (error) => error.message,
            'message',
            contains('Two different layouts have the id "default"'),
          ),
        ),
      );
    });

    test('rejects an invalid layout tree', () {
      final keymap = KeyboardKeymap(
        name: 'bad',
        defaultLayerName: 'default',
        layouts: {
          'letters': const KeyboardLayout(
            'letters',
            RowNode([
              LayoutChild.flex(KeySlot(KeyId('a')), 1),
              LayoutChild.flex(KeySlot(KeyId('a')), 1),
            ]),
          ),
        },
        layers: {
          'default': KeyboardLayer(
            name: 'default',
            layoutId: 'letters',
            bindings: {const KeyId('a'): KeyBinding.char('a')},
          ),
        },
      );

      expect(keymap.validate, throwsArgumentError);
    });

    test('the controller validates its keymap', () {
      final keymap = const KeyboardKeymap(
        name: 'bad',
        defaultLayerName: 'default',
        layers: {
          'default': KeyboardLayer(
            name: 'default',
            layoutId: 'missing',
            bindings: {},
          ),
        },
      );

      expect(
        () => LayeredKeyboardController(keymap: keymap),
        throwsArgumentError,
      );
    });
  });

  group('KeyboardKeymap layouts', () {
    test('collects the layouts rows layers built', () {
      final keymap = KeyboardKeymap(
        name: 'rows',
        defaultLayerName: 'default',
        layers: {
          'default': KeyboardLayer.rows('default', [
            [KeyBinding.char('a')],
          ]),
          'symbols': KeyboardLayer.rows('symbols', [
            [KeyBinding.char('1')],
            [KeyBinding.char('2')],
          ]),
        },
      );

      expect(keymap.layouts.keys, unorderedEquals(['default', 'symbols']));
      expect(keymap.defaultLayoutId, isNull);
      expect(keymap.resolvedDefaultLayoutId, 'default');
      expect(keymap.layoutFor(null)!.id, 'default');
      expect(keymap.bodyUnits, 2);
    });

    test('a layer without a layout id uses the keymap default', () {
      final keymap = KeyboardKeymap(
        name: 'defaults',
        defaultLayerName: 'second',
        layouts: {
          'one': _layout('one', ['a']),
          'two': _layout('two', ['b']),
        },
        layers: {
          'second': KeyboardLayer(
            name: 'second',
            bindings: {const KeyId('b'): KeyBinding.char('b')},
          ),
        },
      );

      expect(keymap.resolvedDefaultLayoutId, 'one');
      expect(keymap.layoutFor(null), keymap.layouts['one']);
    });

    test('bodyUnits is the tallest layout', () {
      final keymap = KeyboardKeymap(
        name: 'tall',
        defaultLayerName: 'default',
        layouts: {
          'short': _layout('short', ['a']),
          'tall': const KeyboardLayout(
            'tall',
            ColumnNode([
              LayoutChild.flex(RowNode([]), 1),
              LayoutChild.flex(RowNode([]), 1),
              LayoutChild.flex(RowNode([]), 1),
            ]),
          ),
        },
        layers: {'default': const KeyboardLayer(name: 'default', bindings: {})},
      );

      expect(keymap.bodyUnits, 3);
    });
  });
}
