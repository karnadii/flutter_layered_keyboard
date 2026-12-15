import 'package:flutter/services.dart' show PhysicalKeyboardKey;
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart'
    show KeyLegendPosition;
import 'package:flutter_layered_keyboard_kle/flutter_layered_keyboard_kle.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures/tester_layouts.dart';

KlePhysicalKeyMapping infer(String source) =>
    KleLayout.parse(source).inferPhysicalKeys();

KleLayout layoutWithLegends(Map<KeyLegendPosition, String> legends) =>
    KleDocument.rows([
      [Kle.props(a: 0), Kle.key(null, legends: legends)],
    ]).resolve();

void expectAllMapped(String source) {
  final mapping = infer(source);
  expect(mapping.ambiguous, isEmpty, reason: '${mapping.ambiguous}');
  expect(mapping.conflicting, isEmpty, reason: '${mapping.conflicting}');
  expect(mapping.unmapped, isEmpty, reason: '${mapping.unmapped}');
}

void main() {
  group('the Tester boards', () {
    for (final fixture in [ansiTesterLayout, isoTesterLayout]) {
      test('${fixture.name} is inferred exactly', () {
        final kle = KleLayout.parse(fixture.source);
        expect(kle.keys, hasLength(fixture.physicalKeys.length));
        final mapping = kle.inferPhysicalKeys();
        expect(mapping.ambiguous, isEmpty, reason: '${mapping.ambiguous}');
        expect(mapping.conflicting, isEmpty, reason: '${mapping.conflicting}');
        expect(mapping.unmapped, isEmpty, reason: '${mapping.unmapped}');
        for (var i = 0; i < kle.keys.length; i++) {
          expect(
            mapping.keys[kle.keys[i].id],
            fixture.physicalKeys[i],
            reason: 'key $i: ${kle.keys[i]}',
          );
        }
      });
    }
  });

  group('common boards', () {
    test('a 60% block maps every key', () {
      expectAllMapped(sixtyPercentSource);
      final mapping = infer(sixtyPercentSource);
      expect(mapping.keys.values, contains(PhysicalKeyboardKey.keyQ));
      expect(mapping.keys.values, contains(PhysicalKeyboardKey.backslash));
      expect(mapping.keys.values, contains(PhysicalKeyboardKey.controlLeft));
      expect(mapping.keys.values, contains(PhysicalKeyboardKey.controlRight));
      expect(mapping.keys.values, contains(PhysicalKeyboardKey.space));
    });

    test('a TKL maps its navigation cluster and arrows', () {
      expectAllMapped(tklSource);
      final mapping = infer(tklSource);
      final values = mapping.keys.values;
      for (final key in [
        PhysicalKeyboardKey.escape,
        PhysicalKeyboardKey.f12,
        PhysicalKeyboardKey.printScreen,
        PhysicalKeyboardKey.insert,
        PhysicalKeyboardKey.home,
        PhysicalKeyboardKey.pageUp,
        PhysicalKeyboardKey.delete,
        PhysicalKeyboardKey.end,
        PhysicalKeyboardKey.pageDown,
        PhysicalKeyboardKey.arrowUp,
        PhysicalKeyboardKey.arrowLeft,
        PhysicalKeyboardKey.arrowDown,
        PhysicalKeyboardKey.arrowRight,
      ]) {
        expect(values, contains(key), reason: '$key');
      }
    });

    test('an Alice board maps its rotated halves', () {
      expectAllMapped(aliceSource);
      final mapping = infer(aliceSource);
      final values = mapping.keys.values;
      for (final key in [
        PhysicalKeyboardKey.keyQ,
        PhysicalKeyboardKey.keyP,
        PhysicalKeyboardKey.keyA,
        PhysicalKeyboardKey.semicolon,
        PhysicalKeyboardKey.keyZ,
        PhysicalKeyboardKey.slash,
        PhysicalKeyboardKey.controlLeft,
        PhysicalKeyboardKey.controlRight,
        PhysicalKeyboardKey.altLeft,
        PhysicalKeyboardKey.altRight,
      ]) {
        expect(values, contains(key), reason: '$key');
      }
    });

    test('a standalone number pad maps every key', () {
      final mapping = infer(numpadSource);
      expect(mapping.keys.values, [
        PhysicalKeyboardKey.numLock,
        PhysicalKeyboardKey.numpadDivide,
        PhysicalKeyboardKey.numpadMultiply,
        PhysicalKeyboardKey.numpadSubtract,
        PhysicalKeyboardKey.numpad7,
        PhysicalKeyboardKey.numpad8,
        PhysicalKeyboardKey.numpad9,
        PhysicalKeyboardKey.numpadAdd,
        PhysicalKeyboardKey.numpad4,
        PhysicalKeyboardKey.numpad5,
        PhysicalKeyboardKey.numpad6,
        PhysicalKeyboardKey.numpad1,
        PhysicalKeyboardKey.numpad2,
        PhysicalKeyboardKey.numpad3,
        PhysicalKeyboardKey.numpadEnter,
        PhysicalKeyboardKey.numpad0,
        PhysicalKeyboardKey.numpadDecimal,
      ]);
      expect(mapping.unmapped, isEmpty);
      expect(mapping.ambiguous, isEmpty);
      expect(mapping.conflicting, isEmpty);
    });

    test('a number pad on the left still maps to the pad', () {
      final mapping = infer(leftHandPadSource);
      expect(mapping.keys.values, contains(PhysicalKeyboardKey.numpad7));
      expect(mapping.keys.values, contains(PhysicalKeyboardKey.numpadEnter));
      expect(mapping.keys.values, contains(PhysicalKeyboardKey.keyQ));
      expect(mapping.keys.values, contains(PhysicalKeyboardKey.keyB));
      expect(mapping.ambiguous, isEmpty, reason: '${mapping.ambiguous}');
      expect(mapping.conflicting, isEmpty, reason: '${mapping.conflicting}');
    });
  });

  group('diagnosis', () {
    test('a key with two different legends is ambiguous', () {
      final mapping = infer('[["1\\nQ"]]');

      expect(mapping.keys, isEmpty);
      expect(mapping.ambiguous, hasLength(1));
      expect(mapping.unmapped, mapping.ambiguous);
      expect(mapping.conflicting, isEmpty);
    });

    test('a modifier without a spacebar is ambiguous', () {
      final mapping = infer('[["Shift"]]');

      expect(mapping.keys, isEmpty);
      expect(mapping.ambiguous, hasLength(1));
    });

    test('two keys that infer the same physical key conflict', () {
      final kle = KleLayout.parse('[["A","A"]]');
      final mapping = kle.inferPhysicalKeys();

      expect(mapping.keys, {kle.keys.first.id: PhysicalKeyboardKey.keyA});
      expect(mapping.conflicting.map((key) => key.id), [kle.keys.last.id]);
      expect(mapping.unmapped.map((key) => key.id), [kle.keys.last.id]);
    });

    test('an unknown legend is unmapped, not wrong', () {
      final mapping = infer('[["hello"]]');

      expect(mapping.keys, isEmpty);
      expect(mapping.unmapped, hasLength(1));
      expect(mapping.ambiguous, isEmpty);
    });
  });

  group('legend priority', () {
    test('front legends do not win over the main legends', () {
      final digit = layoutWithLegends({
        KeyLegendPosition.topLeft: '!',
        KeyLegendPosition.bottomLeft: '1',
        KeyLegendPosition.frontLeft: 'F1',
      }).inferPhysicalKeys();
      expect(digit.keys.values, [PhysicalKeyboardKey.digit1]);

      final letter = layoutWithLegends({
        KeyLegendPosition.topLeft: 'W',
        KeyLegendPosition.frontLeft: '↑',
      }).inferPhysicalKeys();
      expect(letter.keys.values, [PhysicalKeyboardKey.keyW]);
    });

    test('front legends decide when the main ones match nothing', () {
      final mapping = layoutWithLegends({
        KeyLegendPosition.frontLeft: 'F1',
      }).inferPhysicalKeys();
      expect(mapping.keys.values, [PhysicalKeyboardKey.f1]);
    });

    test('a wide key with only a front legend is not a spacebar', () {
      final wide = KleDocument.rows([
        [
          Kle.key(null, w: 6.25, legends: {KeyLegendPosition.frontLeft: 'Fn'}),
        ],
      ]).resolve().inferPhysicalKeys();
      expect(wide.keys, isEmpty);
      expect(wide.unmapped, hasLength(1));

      final blank = KleLayout.parse('[[{"w":6.25},""]]').inferPhysicalKeys();
      expect(blank.keys.values, [PhysicalKeyboardKey.space]);
    });
  });

  group('non-US legends', () {
    test('UK legends are reported ambiguous, not guessed', () {
      for (final legends in [
        {KeyLegendPosition.topLeft: '"', KeyLegendPosition.bottomLeft: '2'},
        {KeyLegendPosition.topLeft: '@', KeyLegendPosition.bottomLeft: "'"},
      ]) {
        final mapping = layoutWithLegends(legends).inferPhysicalKeys();
        expect(mapping.keys, isEmpty, reason: '$legends');
        expect(mapping.ambiguous, hasLength(1), reason: '$legends');
        expect(mapping.unmapped, mapping.ambiguous, reason: '$legends');
      }
    });
  });

  group('overrides', () {
    test('replace an inference or clear it on purpose', () {
      final kle = KleLayout.parse('[["A","B"]]');
      final mapping = kle.inferPhysicalKeys(
        overrides: (key, inferred) => switch (key.primaryLabel) {
          'A' => PhysicalKeyboardKey.keyZ,
          'B' => null,
          _ => inferred,
        },
      );

      expect(mapping.keys, {kle.keys.first.id: PhysicalKeyboardKey.keyZ});
      expect(mapping.unmapped.map((key) => key.id), [kle.keys.last.id]);
    });

    test('can settle an ambiguous key', () {
      final kle = KleLayout.parse('[["1\\nQ"]]');
      final mapping = kle.inferPhysicalKeys(
        overrides: (key, inferred) => PhysicalKeyboardKey.keyQ,
      );

      expect(mapping.keys, {kle.keys.single.id: PhysicalKeyboardKey.keyQ});
      expect(mapping.ambiguous, hasLength(1));
      expect(mapping.unmapped, isEmpty);
    });

    test('can break a conflict', () {
      final kle = KleLayout.parse('[["A","A"]]');
      final mapping = kle.inferPhysicalKeys(
        overrides: (key, inferred) =>
            key.id == kle.keys.last.id ? PhysicalKeyboardKey.keyB : inferred,
      );

      expect(mapping.keys.values, [
        PhysicalKeyboardKey.keyA,
        PhysicalKeyboardKey.keyB,
      ]);
      expect(mapping.conflicting, isEmpty);
    });
  });

  group('toLayout', () {
    test('takes the mapping by slot id', () {
      final kle = KleLayout.parse(ansiTesterLayout.source);
      final mapping = kle.inferPhysicalKeys();
      final layout = kle.toLayout(physicalKeys: mapping.keys);

      expect(layout.physicalKeys, mapping.keys);
      expect(
        layout.physicalKeyIds[PhysicalKeyboardKey.keyA],
        kle.keys.firstWhere((key) => key.primaryLabel == 'A').id,
      );
      layout.validate();
    });

    test('rejects a slot the layout does not have', () {
      final layout = KleLayout.parse(
        '[["A"]]',
      ).toLayout(physicalKeys: {'nope': PhysicalKeyboardKey.keyA});

      expect(layout.validate, throwsArgumentError);
    });
  });
}
