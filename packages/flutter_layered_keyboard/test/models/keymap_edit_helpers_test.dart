import 'package:flutter/services.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';

Keymap _keymapWithSensor() => Keymap(
  name: 'edit',
  defaultLayerName: 'base',
  layouts: const [
    KeyboardLayout(
      'main',
      RowNode([
        LayoutChild.flex(KeySlot('a'), 1),
        LayoutChild.flex(KeySlot('b'), 1),
        LayoutChild.flex(SensorSlot('pad'), 1),
      ]),
    ),
  ],
  sensors: const {'pad': TouchpadSensor()},
  layers: [
    KeyboardLayer(
      name: 'base',
      layoutId: 'main',
      bindings: {
        'a': KeyBinding.character('a'),
        'b': KeyBinding.character('b'),
      },
      sensorBindings: const {'pad': TouchpadBinding()},
    ),
    KeyboardLayer(
      name: 'lower',
      layoutId: 'main',
      bindings: {
        'a': KeyBinding.character('1'),
        'b': KeyBinding.character('2'),
      },
    ),
  ],
);

void main() {
  group('keyIdsWhere', () {
    test('searches the default layer when none is named', () {
      final keymap = _keymapWithSensor();

      expect(keymap.keyIdsWhere((b) => b.action is CharacterAction), [
        'a',
        'b',
      ]);
      expect(keymap.keyIdsWhere((b) => b.label == '1'), isEmpty);
    });

    test('searches the named layer', () {
      final keymap = _keymapWithSensor();

      expect(keymap.keyIdsWhere((b) => b.action is CharacterAction), [
        'a',
        'b',
      ]);
      expect(keymap.keyIdsWhere((b) => b.label == '1', layerName: 'lower'), [
        'a',
      ]);
    });
  });

  group('keyIdForPhysical', () {
    test('a device key wins over a character key for the same key', () {
      final keymap = Keymap(
        name: 'test',
        defaultLayerName: 'base',
        layers: [
          KeyboardLayer.rows('base', [
            [
              KeyBinding.character('a'),
              const KeyBinding(
                action: KeyboardAction.deviceKey(PhysicalKeyboardKey.keyA),
                label: 'device',
              ),
            ],
          ]),
        ],
      );

      expect(keymap.keyIdForPhysical(PhysicalKeyboardKey.keyA), 'auto:0:1');
    });

    test('a chord matches its only non-modifier key, not a modifier', () {
      final keymap = Keymap(
        name: 'test',
        defaultLayerName: 'base',
        layers: [
          KeyboardLayer.rows('base', [
            [
              KeyBinding.character('c'),
              const KeyBinding(
                action: KeyboardAction.deviceKeyChord([
                  PhysicalKeyboardKey.controlLeft,
                  PhysicalKeyboardKey.keyC,
                ]),
                label: 'chord',
              ),
            ],
          ]),
        ],
      );

      expect(keymap.keyIdForPhysical(PhysicalKeyboardKey.keyC), 'auto:0:1');
      expect(keymap.keyIdForPhysical(PhysicalKeyboardKey.controlLeft), isNull);
    });

    test('a character matches its key, first in reading order on a tie', () {
      final keymap = Keymap(
        name: 'test',
        defaultLayerName: 'base',
        layers: [
          KeyboardLayer.rows('base', [
            [KeyBinding.character('x'), KeyBinding.character('a')],
            [KeyBinding.character('a')],
          ]),
        ],
      );

      expect(keymap.keyIdForPhysical(PhysicalKeyboardKey.keyA), 'auto:0:1');
    });

    test('a label matches when no character does', () {
      final keymap = Keymap(
        name: 'test',
        defaultLayerName: 'base',
        layers: [
          KeyboardLayer.rows('base', [
            [
              const KeyBinding(action: KeyboardAction.noop(), label: '-'),
              KeyBinding.character('-', label: 'minus'),
            ],
          ]),
        ],
      );

      expect(keymap.keyIdForPhysical(PhysicalKeyboardKey.minus), 'auto:0:0');
    });

    test('the shifted character of a key matches its physical key', () {
      final keymap = Keymap(
        name: 'test',
        defaultLayerName: 'base',
        layers: [
          KeyboardLayer.rows('base', [
            [KeyBinding.character('!', shifted: '1')],
          ]),
        ],
      );

      expect(keymap.keyIdForPhysical(PhysicalKeyboardKey.digit1), 'auto:0:0');
    });

    test('the built-in roles map to their keys', () {
      final keymap = Keymap(
        name: 'test',
        defaultLayerName: 'base',
        layers: [
          KeyboardLayer.rows('base', [
            [
              const KeyBinding.enter(),
              const KeyBinding.backspace(),
              const KeyBinding.space(),
              const KeyBinding.shift(),
              const KeyBinding(action: KeyboardAction.tab(), label: 'Tab'),
              const KeyBinding(
                action: KeyboardAction.capsLock(),
                label: 'Caps',
              ),
              const KeyBinding(
                action: KeyboardAction.dismissKeyboard(),
                label: 'Esc',
              ),
            ],
          ]),
        ],
      );

      expect(keymap.keyIdForPhysical(PhysicalKeyboardKey.enter), 'auto:0:0');
      expect(
        keymap.keyIdForPhysical(PhysicalKeyboardKey.backspace),
        'auto:0:1',
      );
      expect(keymap.keyIdForPhysical(PhysicalKeyboardKey.space), 'auto:0:2');
      expect(
        keymap.keyIdForPhysical(PhysicalKeyboardKey.shiftLeft),
        'auto:0:3',
      );
      expect(
        keymap.keyIdForPhysical(PhysicalKeyboardKey.shiftRight),
        'auto:0:3',
      );
      expect(keymap.keyIdForPhysical(PhysicalKeyboardKey.tab), 'auto:0:4');
      expect(keymap.keyIdForPhysical(PhysicalKeyboardKey.capsLock), 'auto:0:5');
      expect(keymap.keyIdForPhysical(PhysicalKeyboardKey.escape), 'auto:0:6');
    });

    test('a named layer is searched instead of the default', () {
      final keymap = _keymapWithSensor();

      expect(
        keymap.keyIdForPhysical(PhysicalKeyboardKey.digit1, layerName: 'lower'),
        'a',
      );
      expect(keymap.keyIdForPhysical(PhysicalKeyboardKey.digit1), isNull);
    });

    test('nothing matches an unbound key', () {
      final keymap = _keymapWithSensor();

      expect(keymap.keyIdForPhysical(PhysicalKeyboardKey.f1), isNull);
    });
  });

  group('layer edit helpers', () {
    test('withBinding sets, replaces and removes one slot', () {
      final layer = _keymapWithSensor().layer('base')!;

      final replaced = layer.withBinding('a', KeyBinding.character('z'));
      expect(replaced.bindings['a']?.label, 'z');
      expect(replaced.bindings['b']?.label, 'b');
      expect(layer.bindings['a']?.label, 'a');

      final removed = replaced.withBinding('a', null);
      expect(removed.bindings, isNot(contains('a')));
      expect(removed.bindings['b']?.label, 'b');
      expect(removed.name, 'base');
      expect(removed.layoutId, 'main');
    });

    test('withSensorBinding sets and removes one sensor', () {
      final layer = _keymapWithSensor().layer('base')!;

      final removed = layer.withSensorBinding('pad', null);
      expect(removed.sensorBindings, isEmpty);

      final replaced = layer.withSensorBinding('pad', const TouchpadBinding());
      expect(replaced.sensorBindings['pad'], isA<TouchpadBinding>());
      expect(replaced.bindings, layer.bindings);
    });
  });

  group('keymap edit helpers', () {
    test('replaceLayer puts an edited layer back', () {
      final keymap = _keymapWithSensor();
      final edited = keymap
          .layer('base')!
          .withBinding('a', KeyBinding.character('z'));
      final replaced = keymap.replaceLayer(edited);

      expect(replaced.layer('base')!.bindings['a']?.label, 'z');
      expect(replaced.layer('lower'), keymap.layer('lower'));
      expect(keymap.layer('base')!.bindings['a']?.label, 'a');
    });

    test('replaceLayer throws when the layer is not there', () {
      final keymap = _keymapWithSensor();

      expect(
        () => keymap.replaceLayer(
          const KeyboardLayer(name: 'missing', layoutId: 'main', bindings: {}),
        ),
        throwsArgumentError,
      );
    });

    test('replaceLayer validates the edited layer', () {
      final keymap = _keymapWithSensor();
      final edited = keymap
          .layer('base')!
          .withBinding('no-slot', KeyBinding.character('z'));

      expect(() => keymap.replaceLayer(edited), throwsArgumentError);
    });

    test('addLayer adds a validated layer', () {
      final keymap = _keymapWithSensor();
      final added = keymap.addLayer(
        KeyboardLayer(
          name: 'extra',
          layoutId: 'main',
          bindings: {'a': KeyBinding.character('9')},
        ),
      );

      expect(added.layerNames, ['base', 'lower', 'extra']);
      expect(added.layer('extra')!.bindings['a']?.label, '9');
    });

    test('addLayer throws on a duplicate name', () {
      final keymap = _keymapWithSensor();

      expect(
        () => keymap.addLayer(
          const KeyboardLayer(name: 'base', layoutId: 'main', bindings: {}),
        ),
        throwsArgumentError,
      );
    });

    test('addLayer validates the new layer', () {
      final keymap = _keymapWithSensor();

      expect(
        () => keymap.addLayer(
          KeyboardLayer(
            name: 'extra',
            layoutId: 'main',
            bindings: {'no-slot': KeyBinding.character('9')},
          ),
        ),
        throwsArgumentError,
      );
    });
  });
}
