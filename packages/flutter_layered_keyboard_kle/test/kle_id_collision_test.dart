import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_layered_keyboard_kle/flutter_layered_keyboard_kle.dart';

void main() {
  test('duplicate emitted IDs report the second key', () {
    for (final rows in [
      [Kle.key('A', id: 'same'), Kle.key('B', id: 'same')],
      [Kle.key('A', id: 'kle:1'), Kle.key('B')],
      [Kle.key('A'), Kle.key('B', id: 'kle:0')],
    ]) {
      expect(
        () => KleDocument(rows: [rows]).resolve(),
        throwsA(
          isA<KleFormatException>()
              .having((e) => e.row, 'row', 0)
              .having((e) => e.key, 'key', 1),
        ),
      );
    }
  });

  test('custom IDs are not serialized', () {
    final document = KleDocument(
      rows: [
        [Kle.key('A', id: 'custom')],
      ],
    );
    expect(document.resolve().keys.single.id, 'custom');
    expect(KleLayout.parse(document.toSource()).keys.single.id, 'kle:0');
  });
  test('direct layouts reject duplicate IDs on conversion', () {
    final key = KleKey(
      id: 'a',
      x: 0,
      y: 0,
      width: 1,
      height: 1,
      labels: [
        null,
        null,
        null,
        null,
        null,
        null,
        null,
        null,
        null,
        null,
        null,
        null,
      ],
    );
    final layout = KleLayout(keys: [key, key]);
    expect(() => layout.toLayout(), throwsArgumentError);
    expect(() => layout.toLayer('base'), throwsArgumentError);
  });
}
