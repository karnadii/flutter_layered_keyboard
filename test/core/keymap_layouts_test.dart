import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';

KeyboardKeymap _keymap(Map<String, KeyboardLayer> layers) => KeyboardKeymap(
  name: 'test',
  defaultLayerName: layers.keys.first,
  layers: layers,
);

void main() {
  test('two rows layouts with one id are rejected', () {
    final keymap = _keymap({
      'a': KeyboardLayer.rows('same', [
        [KeyBinding.char('a')],
      ]),
      'b': KeyboardLayer.rows('same', [
        [KeyBinding.char('b'), KeyBinding.char('c')],
      ]),
    });

    expect(keymap.validate, throwsArgumentError);
  });

  test('pointing a rows layer elsewhere drops its own layout', () {
    final base = KeyboardLayer.rows('base', [
      [KeyBinding.char('a'), KeyBinding.char('b')],
    ]);
    final wide = KeyboardLayer.rows('wide', [
      [KeyBinding.char('a')],
    ]);
    final keymap = _keymap({
      'wide': wide,
      'moved': base.copyWith(name: 'moved', layoutId: 'wide', bindings: {}),
    });

    expect(keymap.layoutFor('wide'), keymap.layoutFor(wide.layoutId));
    expect(keymap.layouts.keys, ['wide']);
    expect(keymap.layouts['wide']!.keyIds, hasLength(1));
    expect(keymap.validate, returnsNormally);
  });

  test('the changelog migration examples work', () {
    final rows = _keymap({
      'letters': KeyboardLayer.rows('letters', [
        [
          KeyBinding.char('q'),
          const RowGap(flex: 0.5),
          const RowSpan(KeyBinding.space(), 3),
        ],
      ]),
    });
    expect(rows.validate, returnsNormally);
  });
}
