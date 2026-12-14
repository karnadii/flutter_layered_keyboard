import 'package:flutter/services.dart';
import 'package:flutter_layered_keyboard_ergo/flutter_layered_keyboard_ergo.dart';
import 'package:flutter_test/flutter_test.dart';

ErgoResult _result() => const ErgoConfig(
  zones: [
    ErgoZone(
      'matrix',
      columns: [ErgoColumn('pinky'), ErgoColumn('ring')],
      rows: [ErgoRow('home')],
    ),
  ],
).resolve();

void main() {
  test('a map by point name is attached to the layout', () {
    final layout = _result().toLayout(
      physicalKeys: {
        'matrix_pinky_home': PhysicalKeyboardKey.keyA,
        'matrix_ring_home': PhysicalKeyboardKey.keyB,
      },
    );

    expect(layout.physicalKeys, {
      'matrix_pinky_home': PhysicalKeyboardKey.keyA,
      'matrix_ring_home': PhysicalKeyboardKey.keyB,
    });
    expect(
      layout.physicalKeyIds[PhysicalKeyboardKey.keyA],
      'matrix_pinky_home',
    );
    layout.validate();
  });

  test('an unknown point name is rejected', () {
    expect(
      () =>
          _result().toLayout(physicalKeys: {'nope': PhysicalKeyboardKey.keyA}),
      throwsA(
        isA<ArgumentError>().having(
          (error) => error.message,
          'message',
          contains('Unknown point name'),
        ),
      ),
    );
  });

  test('without a map the layout has none', () {
    expect(_result().toLayout().physicalKeys, isEmpty);
  });
}
