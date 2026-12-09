import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';

const _stick = PointingStickSensor();

const _bound = {'stick': DirectionBinding.arrows()};

FloatingRegion _between(List<String> keys) =>
    FloatingRegion('stick', between: [for (final key in keys) KeyId(key)]);

List<String> _slots(KeyboardKeymap keymap, String layoutId) => [
  for (final id in keymap.layouts[layoutId]!.floatingRegions.single.between)
    id.value,
];

const _tree = KeyboardLayout(
  'tree',
  RowNode([
    LayoutChild.flex(KeySlot(KeyId('left')), 1),
    LayoutChild.flex(KeySlot(KeyId('right')), 2),
  ]),
);

final _treeKeymap = KeyboardKeymap(
  name: 'tree',
  defaultLayerName: 'base',
  layouts: const {'tree': _tree},
  layers: {
    for (final name in ['base', 'upper'])
      name: KeyboardLayer(
        name: name,
        layoutId: name == 'base' ? 'tree' : null,
        bindings: {
          const KeyId('left'): KeyBinding.char('a'),
          const KeyId('right'): KeyBinding.char('b'),
        },
      ),
    'other': KeyboardLayer.rows('other', [
      [KeyBinding.char('x'), KeyBinding.char('y')],
    ]),
  },
);

void main() {
  group('KeyboardKeymap.withFloatingRegion', () {
    test('finds keys of a built-in keymap by what they type', () {
      final keymap = UsEnKeymap.defaultKeymap.withFloatingRegion(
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
      expect(keymap.layers['default']!.sensorBindings, _bound);
      expect(keymap.layers['symbols']!.sensorBindings, isEmpty);
    });

    test('works on every built-in layer and keymap', () {
      final symbols = UsEnKeymap.defaultKeymap.withFloatingRegion(
        _between(['@', '#']),
        _stick,
        binding: const DirectionBinding.arrows(),
        layerName: 'symbols',
      );
      expect(symbols.validate, returnsNormally);
      expect(symbols.layers['symbols']!.sensorBindings, _bound);

      final programmer = ProgrammerKeymap.defaultKeymap.withFloatingRegion(
        _between(['g', 'h']),
        _stick,
        binding: const DirectionBinding.arrows(),
      );
      expect(programmer.validate, returnsNormally);
    });

    test('works on a layout tree, in every layer that shows it', () {
      for (final keys in [
        ['left', 'right'],
        ['a', 'b'],
      ]) {
        final keymap = _treeKeymap.withFloatingRegion(
          _between(keys),
          _stick,
          binding: const DirectionBinding.arrows(),
        );

        expect(keymap.validate, returnsNormally);
        expect(_slots(keymap, 'tree'), ['left', 'right']);
        expect(keymap.layers['base']!.sensorBindings, _bound);
        expect(keymap.layers['upper']!.sensorBindings, _bound);
        expect(keymap.layers['other']!.sensorBindings, isEmpty);
      }
    });

    test('rejects a missing key or layer and a taken id', () {
      expect(
        () => _treeKeymap.withFloatingRegion(
          _between(['a', 'z']),
          _stick,
          binding: const DirectionBinding.arrows(),
        ),
        throwsArgumentError,
      );
      expect(
        () => _treeKeymap.withFloatingRegion(
          _between(['a']),
          _stick,
          binding: const DirectionBinding.arrows(),
          layerName: 'none',
        ),
        throwsArgumentError,
      );
      final once = _treeKeymap.withFloatingRegion(
        _between(['a']),
        _stick,
        binding: const DirectionBinding.arrows(),
      );
      expect(
        () => once.withFloatingRegion(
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
          KeyBinding.char('a'),
          const KeyBinding(id: KeyId('space'), action: KeyboardAction.space()),
          KeyBinding.char('b'),
        ],
      ],
      floatingRegions: [
        _between(['auto:0:0', 'space', 'b']),
      ],
    );

    expect(layer.layout!.floatingRegions.single.between.map((id) => id.value), [
      'auto:0:0',
      'auto:0:1',
      'auto:0:2',
    ]);
  });
}
