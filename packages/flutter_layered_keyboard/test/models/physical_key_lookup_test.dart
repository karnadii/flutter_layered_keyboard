import 'package:flutter/services.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';

const _physical = {
  'a': PhysicalKeyboardKey.keyA,
  'b': PhysicalKeyboardKey.keyB,
  'space': PhysicalKeyboardKey.space,
};

KeyboardLayout _layout({
  Map<String, PhysicalKeyboardKey> physicalKeys = _physical,
}) => KeyboardLayout(
  'board',
  const RowNode([
    LayoutChild.flex(KeySlot('a'), 1),
    LayoutChild.flex(KeySlot('b'), 1),
    LayoutChild.flex(KeySlot('space'), 1),
  ]),
  physicalKeys: physicalKeys,
);

Keymap _keymap({
  KeyboardLayout? layout,
  Map<String, KeyBinding>? bindings,
  List<KeyboardLayer>? layers,
}) => Keymap(
  name: 'board',
  defaultLayerName: 'base',
  layouts: [layout ?? _layout()],
  layers:
      layers ??
      [
        KeyboardLayer(
          name: 'base',
          layoutId: 'board',
          bindings:
              bindings ??
              {
                'a': KeyBinding.character('x'),
                'b': KeyBinding.character('a'),
                'space': const KeyBinding.space(),
              },
        ),
      ],
);

void main() {
  group('PhysicalKeyLookup', () {
    final keymap = _keymap();

    test('layoutOnly asks the layout and nothing else', () {
      expect(
        keymap.keyIdForPhysical(
          PhysicalKeyboardKey.keyA,
          lookup: PhysicalKeyLookup.layoutOnly,
        ),
        'a',
      );
      expect(
        keymap.keyIdForPhysical(
          PhysicalKeyboardKey.keyX,
          lookup: PhysicalKeyLookup.layoutOnly,
        ),
        isNull,
      );
      expect(
        keymap.keyIdForPhysical(
          PhysicalKeyboardKey.space,
          lookup: PhysicalKeyLookup.layoutOnly,
        ),
        'space',
      );
    });

    test('layoutThenBindings prefers the layout, then guesses', () {
      expect(keymap.keyIdForPhysical(PhysicalKeyboardKey.keyA), 'a');
      expect(keymap.keyIdForPhysical(PhysicalKeyboardKey.keyX), 'a');
      expect(
        keymap.keyIdForPhysical(
          PhysicalKeyboardKey.keyA,
          lookup: PhysicalKeyLookup.layoutThenBindings,
        ),
        'a',
      );
    });

    test('bindingsOnly ignores the layout', () {
      expect(
        keymap.keyIdForPhysical(
          PhysicalKeyboardKey.keyA,
          lookup: PhysicalKeyLookup.bindingsOnly,
        ),
        'b',
      );
      expect(
        keymap.keyIdForPhysical(
          PhysicalKeyboardKey.keyX,
          lookup: PhysicalKeyLookup.bindingsOnly,
        ),
        'a',
      );
    });

    test('a layout without physical keys keeps the binding guesses', () {
      final guessed = _keymap(layout: _layout(physicalKeys: const {}));

      expect(guessed.keyIdForPhysical(PhysicalKeyboardKey.keyA), 'b');
      expect(
        guessed.keyIdForPhysical(
          PhysicalKeyboardKey.keyA,
          lookup: PhysicalKeyLookup.layoutOnly,
        ),
        isNull,
      );
    });

    test('a named layer is searched', () {
      final layered = _keymap(
        layers: [
          KeyboardLayer(
            name: 'base',
            layoutId: 'board',
            bindings: {'a': KeyBinding.character('x')},
          ),
          KeyboardLayer(
            name: 'lower',
            layoutId: 'board',
            bindings: {'b': KeyBinding.character('y')},
          ),
        ],
      );

      expect(
        layered.keyIdForPhysical(
          PhysicalKeyboardKey.keyB,
          layerName: 'lower',
          lookup: PhysicalKeyLookup.layoutOnly,
        ),
        'b',
      );
      expect(
        layered.keyIdForPhysical(
          PhysicalKeyboardKey.keyB,
          lookup: PhysicalKeyLookup.layoutOnly,
        ),
        'b',
      );
    });

    test('editing bindings, layers or legends never changes a key', () {
      final keymap = _keymap();
      final before = Map.of(keymap.layout('board')!.physicalKeys);

      final rebound = keymap.replaceLayer(
        keymap.layer('base')!.withBinding('a', KeyBinding.character('q')),
      );
      expect(rebound.layout('board')!.physicalKeys, before);

      final withLayer = keymap.addLayer(
        KeyboardLayer(
          name: 'extra',
          layoutId: 'board',
          bindings: {'a': KeyBinding.character('1')},
        ),
      );
      expect(withLayer.layout('board')!.physicalKeys, before);

      final legend = keymap.replaceLayer(
        keymap
            .layer('base')!
            .withBinding(
              'a',
              KeyBinding.character(
                'x',
                legends: const {
                  KeyLegendPosition.topLeft: KeyLegend('Q'),
                  KeyLegendPosition.bottomRight: KeyLegend('!'),
                },
              ),
            ),
      );
      expect(legend.layout('board')!.physicalKeys, before);
      expect(
        legend.keyIdForPhysical(
          PhysicalKeyboardKey.keyA,
          lookup: PhysicalKeyLookup.layoutOnly,
        ),
        'a',
      );
    });

    test('the floating-sensor transform keeps the map', () {
      final changed = _keymap().withFloatingSensor(
        const FloatingSensor('stick', between: ['a', 'b']),
        const PointingStickSensor(),
        binding: const DirectionBinding.arrows(),
      );

      expect(changed.validate, returnsNormally);
      expect(changed.layout('board')!.physicalKeys, _physical);
      expect(
        changed.keyIdForPhysical(
          PhysicalKeyboardKey.keyA,
          lookup: PhysicalKeyLookup.layoutOnly,
        ),
        'a',
      );
    });
  });
}
