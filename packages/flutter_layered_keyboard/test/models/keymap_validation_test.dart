import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';

KeyboardLayout _layout(String id, List<String> slots) => KeyboardLayout(
  id,
  ColumnNode([
    LayoutChild.flex(
      RowNode([for (final slot in slots) LayoutChild.flex(KeySlot(slot), 1)]),
      1,
    ),
  ]),
);

void main() {
  group('Keymap validation', () {
    test('rejects a layer with an unknown layout id', () {
      final keymap = Keymap(
        name: 'bad',
        defaultLayerName: 'default',
        layouts: [
          _layout('letters', ['a']),
        ],
        layers: [
          KeyboardLayer(
            name: 'default',
            layoutId: 'missing',
            bindings: {'a': KeyBinding.character('a')},
          ),
        ],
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
      final keymap = Keymap(
        name: 'bad',
        defaultLayerName: 'default',
        layouts: [
          _layout('letters', ['a']),
        ],
        layers: [
          KeyboardLayer(
            name: 'default',
            layoutId: 'letters',
            bindings: {'b': KeyBinding.character('b')},
          ),
        ],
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
      final keymap = Keymap(
        name: 'partial',
        defaultLayerName: 'default',
        layouts: [
          _layout('letters', ['a', 'b']),
        ],
        layers: [
          KeyboardLayer(
            name: 'default',
            layoutId: 'letters',
            bindings: {'a': KeyBinding.character('a')},
          ),
        ],
      );

      expect(keymap.validate, returnsNormally);
    });

    test('rejects two different layouts with one id', () {
      final keymap = Keymap(
        name: 'bad',
        defaultLayerName: 'default',
        layouts: [
          _layout('default', ['a']),
        ],
        layers: [
          KeyboardLayer.rows('default', [
            [KeyBinding.character('b')],
          ]),
        ],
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
      final keymap = Keymap(
        name: 'bad',
        defaultLayerName: 'default',
        layouts: [
          const KeyboardLayout(
            'letters',
            RowNode([
              LayoutChild.flex(KeySlot('a'), 1),
              LayoutChild.flex(KeySlot('a'), 1),
            ]),
          ),
        ],
        layers: [
          KeyboardLayer(
            name: 'default',
            layoutId: 'letters',
            bindings: {'a': KeyBinding.character('a')},
          ),
        ],
      );

      expect(keymap.validate, throwsArgumentError);
    });

    test('the controller validates its keymap', () {
      final keymap = const Keymap(
        name: 'bad',
        defaultLayerName: 'default',
        layers: [
          KeyboardLayer(name: 'default', layoutId: 'missing', bindings: {}),
        ],
      );

      expect(
        () => LayeredKeyboardController(keymap: keymap),
        throwsArgumentError,
      );
    });

    test('rejects an explicit defaultLayerName that does not exist', () {
      final keymap = Keymap(
        name: 'bad',
        defaultLayerName: 'missing',
        layers: [
          KeyboardLayer.rows('default', [
            [KeyBinding.character('a')],
          ]),
        ],
      );

      expect(
        keymap.validate,
        throwsA(
          isA<ArgumentError>().having(
            (error) => error.message,
            'message',
            contains('Unknown default layer "missing"'),
          ),
        ),
      );
    });

    test('rejects a conditional layer with empty ifLayerNames', () {
      final keymap = Keymap(
        name: 'bad',
        defaultLayerName: 'base',
        conditionalLayers: const [
          ConditionalLayer(ifLayerNames: {}, thenLayerName: 'adjust'),
        ],
        layers: [
          KeyboardLayer.rows('base', [
            [KeyBinding.character('a')],
          ]),
          KeyboardLayer.rows('adjust', [
            [KeyBinding.character('b')],
          ]),
        ],
      );

      expect(
        keymap.validate,
        throwsA(
          isA<ArgumentError>().having(
            (error) => error.message,
            'message',
            contains('has no ifLayerNames'),
          ),
        ),
      );
    });

    test('rejects a conditional layer with an unknown ifLayerNames entry', () {
      final keymap = Keymap(
        name: 'bad',
        defaultLayerName: 'base',
        conditionalLayers: const [
          ConditionalLayer(
            ifLayerNames: {'base', 'missing'},
            thenLayerName: 'adjust',
          ),
        ],
        layers: [
          KeyboardLayer.rows('base', [
            [KeyBinding.character('a')],
          ]),
          KeyboardLayer.rows('adjust', [
            [KeyBinding.character('b')],
          ]),
        ],
      );

      expect(
        keymap.validate,
        throwsA(
          isA<ArgumentError>().having(
            (error) => error.message,
            'message',
            contains('unknown layer "missing"'),
          ),
        ),
      );
    });

    test('rejects a conditional layer with an unknown thenLayerName', () {
      final keymap = Keymap(
        name: 'bad',
        defaultLayerName: 'base',
        conditionalLayers: const [
          ConditionalLayer(ifLayerNames: {'base'}, thenLayerName: 'missing'),
        ],
        layers: [
          KeyboardLayer.rows('base', [
            [KeyBinding.character('a')],
          ]),
        ],
      );

      expect(
        keymap.validate,
        throwsA(
          isA<ArgumentError>().having(
            (error) => error.message,
            'message',
            contains('unknown layer "missing"'),
          ),
        ),
      );
    });

    test('rejects TapDanceBehavior with empty taps', () {
      final keymap = Keymap(
        name: 'bad',
        defaultLayerName: 'default',
        layers: [
          KeyboardLayer.rows('default', [
            [
              const KeyBinding(
                action: KeyboardAction.behavior(TapDanceBehavior(taps: [])),
              ),
            ],
          ]),
        ],
      );

      expect(
        keymap.validate,
        throwsA(
          isA<ArgumentError>().having(
            (error) => error.message,
            'message',
            contains('TapDanceBehavior'),
          ),
        ),
      );
    });
  });

  group('Keymap layouts', () {
    test('collects the layouts rows layers built', () {
      final keymap = Keymap(
        name: 'rows',
        defaultLayerName: 'default',
        layers: [
          KeyboardLayer.rows('default', [
            [KeyBinding.character('a')],
          ]),
          KeyboardLayer.rows('symbols', [
            [KeyBinding.character('1')],
            [KeyBinding.character('2')],
          ]),
        ],
      );

      expect(
        keymap.layouts.map((layout) => layout.id),
        unorderedEquals(['default', 'symbols']),
      );
      expect(keymap.defaultLayoutId, isNull);
      expect(keymap.resolvedDefaultLayoutId, 'default');
      expect(keymap.layoutFor(null)!.id, 'default');
      expect(keymap.bodyUnits, 2);
    });

    test('a layer without a layout id uses the keymap default', () {
      final keymap = Keymap(
        name: 'defaults',
        defaultLayerName: 'second',
        layouts: [
          _layout('one', ['a']),
          _layout('two', ['b']),
        ],
        layers: [
          KeyboardLayer(
            name: 'second',
            bindings: {'b': KeyBinding.character('b')},
          ),
        ],
      );

      expect(keymap.resolvedDefaultLayoutId, 'one');
      expect(keymap.layoutFor(null), keymap.layout('one'));
    });

    test('bodyUnits is the tallest layout', () {
      final keymap = Keymap(
        name: 'tall',
        defaultLayerName: 'default',
        layouts: [
          _layout('short', ['a']),
          const KeyboardLayout(
            'tall',
            ColumnNode([
              LayoutChild.flex(RowNode([]), 1),
              LayoutChild.flex(RowNode([]), 1),
              LayoutChild.flex(RowNode([]), 1),
            ]),
          ),
        ],
        layers: [const KeyboardLayer(name: 'default', bindings: {})],
      );

      expect(keymap.bodyUnits, 3);
    });
  });
}
