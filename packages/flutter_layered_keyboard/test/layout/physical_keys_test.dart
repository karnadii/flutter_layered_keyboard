import 'package:flutter/services.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';

KeyboardLayout _layout({
  Map<String, PhysicalKeyboardKey> physicalKeys = const {},
}) => KeyboardLayout(
  'board',
  const RowNode([
    LayoutChild.flex(KeySlot('a'), 1),
    LayoutChild.flex(KeySlot('b'), 1),
    LayoutChild.flex(KeySlot('c'), 1),
  ]),
  physicalKeys: physicalKeys,
);

void main() {
  group('KeyboardLayout.physicalKeys', () {
    test('the reverse lookup is the map backwards', () {
      final layout = _layout(
        physicalKeys: {
          'a': PhysicalKeyboardKey.keyA,
          'b': PhysicalKeyboardKey.keyB,
        },
      );

      expect(layout.physicalKeyIds, {
        PhysicalKeyboardKey.keyA: 'a',
        PhysicalKeyboardKey.keyB: 'b',
      });
      expect(layout.physicalKeyIds, same(layout.physicalKeyIds));
    });

    test('validation rejects a slot the layout does not have', () {
      final layout = _layout(physicalKeys: {'z': PhysicalKeyboardKey.keyZ});

      expect(
        layout.validate,
        throwsA(
          isA<ArgumentError>().having(
            (error) => error.message,
            'message',
            contains('not a key of this layout'),
          ),
        ),
      );
    });

    test('validation rejects a sensor slot', () {
      const layout = KeyboardLayout(
        'board',
        RowNode([
          LayoutChild.flex(KeySlot('a'), 1),
          LayoutChild.flex(SensorSlot('pad'), 1),
        ]),
        physicalKeys: {'pad': PhysicalKeyboardKey.space},
      );

      expect(layout.validate, throwsArgumentError);
    });

    test('validation rejects one physical key on two slots', () {
      final layout = _layout(
        physicalKeys: {
          'a': PhysicalKeyboardKey.keyA,
          'b': PhysicalKeyboardKey.keyA,
        },
      );

      expect(
        layout.validate,
        throwsA(
          isA<ArgumentError>().having(
            (error) => error.message,
            'message',
            contains('two slots'),
          ),
        ),
      );
    });

    test('a pinned slot takes a physical key', () {
      const layout = KeyboardLayout(
        'board',
        RowNode([LayoutChild.flex(KeySlot('a'), 1)]),
        pinnedRoot: RowNode([LayoutChild.flex(KeySlot('pinned'), 1)]),
        physicalKeys: {'pinned': PhysicalKeyboardKey.space},
      );

      expect(layout.validate, returnsNormally);
      expect(layout.physicalKeyIds[PhysicalKeyboardKey.space], 'pinned');
    });

    test('the validated factory checks the map', () {
      expect(
        () => KeyboardLayout.validated(
          'board',
          const RowNode([LayoutChild.flex(KeySlot('a'), 1)]),
          physicalKeys: {'z': PhysicalKeyboardKey.keyZ},
        ),
        throwsArgumentError,
      );
    });

    test('equality and hash include the map', () {
      final one = _layout(physicalKeys: {'a': PhysicalKeyboardKey.keyA});
      final same = _layout(physicalKeys: {'a': PhysicalKeyboardKey.keyA});
      final other = _layout(physicalKeys: {'a': PhysicalKeyboardKey.keyB});

      expect(one, same);
      expect(one.hashCode, same.hashCode);
      expect(one, isNot(other));
      expect(one, isNot(_layout()));
    });

    test('copyWith keeps the map unless it is replaced', () {
      final layout = _layout(physicalKeys: {'a': PhysicalKeyboardKey.keyA});

      expect(layout.copyWith(id: 'other').physicalKeys, layout.physicalKeys);
      expect(layout.copyWith(physicalKeys: const {}).physicalKeys, isEmpty);
    });
  });
}
