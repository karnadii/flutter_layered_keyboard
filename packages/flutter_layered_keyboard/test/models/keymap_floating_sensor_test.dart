import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';

const _stick = PointingStickSensor();

const _bound = {'stick': DirectionBinding.arrows()};

FloatingSensor _between(List<String> keys) =>
    FloatingSensor('stick', between: [for (final key in keys) key]);

List<String> _slots(Keymap keymap, String layoutId) => [
  for (final id in keymap.layout(layoutId)!.floatingSensors.single.between) id,
];

const _tree = KeyboardLayout(
  'tree',
  RowNode([
    LayoutChild.flex(KeySlot('left'), 1),
    LayoutChild.flex(KeySlot('right'), 2),
  ]),
);

final _treeKeymap = Keymap(
  name: 'tree',
  defaultLayerName: 'base',
  layouts: const [_tree],
  layers: [
    for (final name in ['base', 'upper'])
      KeyboardLayer(
        name: name,
        layoutId: name == 'base' ? 'tree' : null,
        bindings: {
          'left': KeyBinding.character('a'),
          'right': KeyBinding.character('b'),
        },
      ),
    KeyboardLayer.rows('other', [
      [KeyBinding.character('x'), KeyBinding.character('y')],
    ]),
  ],
);

void main() {
  group('Keymap.withFloatingSensor', () {
    test('finds keys of a built-in keymap by what they type', () {
      final keymap = UsEnKeymap.standard.withFloatingSensor(
        _between(['j', 'k', 'n', 'm']),
        _stick,
        binding: const DirectionBinding.arrows(),
      );

      expect(keymap.validate, returnsNormally);
      expect(_slots(keymap, 'default'), [
        'auto:1:7',
        'auto:1:8',
        'auto:2:6',
        'auto:2:7',
      ]);
      expect(keymap.layer('default')!.sensorBindings, _bound);
      expect(keymap.layer('symbols')!.sensorBindings, isEmpty);
    });

    test('works on every built-in layer and keymap', () {
      final symbols = UsEnKeymap.standard.withFloatingSensor(
        _between(['@', '#']),
        _stick,
        binding: const DirectionBinding.arrows(),
        layerName: 'symbols',
      );
      expect(symbols.validate, returnsNormally);
      expect(symbols.layer('symbols')!.sensorBindings, _bound);

      final english = UsEnKeymap.standard.withFloatingSensor(
        _between(['g', 'h']),
        _stick,
        binding: const DirectionBinding.arrows(),
      );
      expect(english.validate, returnsNormally);
    });

    test('works on a layout tree, in every layer that shows it', () {
      for (final keys in [
        ['left', 'right'],
        ['a', 'b'],
      ]) {
        final keymap = _treeKeymap.withFloatingSensor(
          _between(keys),
          _stick,
          binding: const DirectionBinding.arrows(),
        );

        expect(keymap.validate, returnsNormally);
        expect(_slots(keymap, 'tree'), ['left', 'right']);
        expect(keymap.layer('base')!.sensorBindings, _bound);
        expect(keymap.layer('upper')!.sensorBindings, _bound);
        expect(keymap.layer('other')!.sensorBindings, isEmpty);
      }
    });

    test('rejects a missing key or layer and a taken id', () {
      expect(
        () => _treeKeymap.withFloatingSensor(
          _between(['a', 'z']),
          _stick,
          binding: const DirectionBinding.arrows(),
        ),
        throwsArgumentError,
      );
      expect(
        () => _treeKeymap.withFloatingSensor(
          _between(['a']),
          _stick,
          binding: const DirectionBinding.arrows(),
          layerName: 'none',
        ),
        throwsArgumentError,
      );
      final once = _treeKeymap.withFloatingSensor(
        _between(['a']),
        _stick,
        binding: const DirectionBinding.arrows(),
      );
      expect(
        () => once.withFloatingSensor(
          _between(['b']),
          _stick,
          binding: const DirectionBinding.arrows(),
        ),
        throwsArgumentError,
      );
    });
  });

  test('KeyboardLayer.rows finds keys by slot, own id and character', () {
    final layer = KeyboardLayer.rows(
      'letters',
      [
        [
          KeyBinding.character('a'),
          const KeyBinding(
            fallThroughId: 'space',
            action: KeyboardAction.space(),
          ),
          KeyBinding.character('b'),
        ],
      ],
      floatingSensors: [
        _between(['auto:0:0', 'space', 'b']),
      ],
    );

    expect(layer.layout!.floatingSensors.single.between.map((id) => id), [
      'auto:0:0',
      'auto:0:1',
      'auto:0:2',
    ]);
  });
}
