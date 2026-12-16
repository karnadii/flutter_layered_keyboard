import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';

Keymap _keymap(List<KeyboardLayer> layers) =>
    Keymap(name: 'test', layers: layers);

void main() {
  test('two layers with one name are rejected', () {
    final keymap = _keymap([
      KeyboardLayer.rows('same', [
        [KeyBinding.character('a')],
      ]),
      KeyboardLayer.rows('same', [
        [KeyBinding.character('b'), KeyBinding.character('c')],
      ]),
    ]);

    expect(keymap.validate, throwsArgumentError);
  });

  test('pointing a rows layer elsewhere drops its own layout', () {
    final base = KeyboardLayer.rows('base', [
      [KeyBinding.character('a'), KeyBinding.character('b')],
    ]);
    final wide = KeyboardLayer.rows('wide', [
      [KeyBinding.character('a')],
    ]);
    final keymap = _keymap([
      wide,
      base.copyWith(name: 'moved', layoutId: 'wide', bindings: {}),
    ]);

    expect(keymap.layoutFor('wide'), keymap.layoutFor(wide.layoutId));
    expect(keymap.layouts.map((layout) => layout.id), ['wide']);
    expect(keymap.layout('wide')!.keyIds, hasLength(1));
    expect(keymap.validate, returnsNormally);
  });

  test('the changelog migration examples work', () {
    final rows = _keymap([
      KeyboardLayer.rows('letters', [
        [
          KeyBinding.character('q'),
          const RowGap(flex: 0.5),
          const RowSpan(KeyBinding.space(), 3),
        ],
      ]),
    ]);
    expect(rows.validate, returnsNormally);
  });

  test('duplicate layer names and layout ids are rejected', () {
    final duplicateLayers = Keymap(
      name: 'test',
      layers: [
        KeyboardLayer.rows('same', [
          [KeyBinding.character('a')],
        ]),
        KeyboardLayer.rows('same', [
          [KeyBinding.character('b')],
        ]),
      ],
    );
    expect(duplicateLayers.validate, throwsArgumentError);

    final duplicateLayouts = Keymap(
      name: 'test',
      layouts: [
        KeyboardLayout.validated('grid', const KeySlot('a')),
        KeyboardLayout.validated('grid', const KeySlot('b')),
      ],
      layers: [
        KeyboardLayer.rows('default', [
          [KeyBinding.character('a')],
        ]),
      ],
    );
    expect(duplicateLayouts.validate, throwsArgumentError);
  });

  test('the default layer is the first layer unless named', () {
    final keymap = Keymap(
      name: 'test',
      layers: [
        KeyboardLayer.rows('first', [
          [KeyBinding.character('a')],
        ]),
        KeyboardLayer.rows('second', [
          [KeyBinding.character('b')],
        ]),
      ],
    );
    expect(keymap.defaultLayerName, 'first');
    expect(keymap.layerNames, ['first', 'second']);
    expect(keymap.layer('second')!.name, 'second');
    expect(keymap.layer('missing'), isNull);
    expect(keymap.layout('missing'), isNull);

    final named = keymap.copyWith(defaultLayerName: 'second');
    expect(named.defaultLayerName, 'second');
    expect(named.defaultLayer.name, 'second');
  });
}
