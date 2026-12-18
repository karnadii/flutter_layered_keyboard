import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('LetterKey', () {
    test('equality covers character, shifted and alternates', () {
      const key = LetterKey('a', shifted: 'A', alternates: ['á', 'à']);
      expect(key, const LetterKey('a', shifted: 'A', alternates: ['á', 'à']));
      expect(
        key.hashCode,
        const LetterKey('a', shifted: 'A', alternates: ['á', 'à']).hashCode,
      );
      expect(key, isNot(const LetterKey('a', shifted: 'A')));
      expect(key, isNot(const LetterKey('b', shifted: 'A')));
      expect(
        const LetterKey('a', alternates: ['á']),
        isNot(const LetterKey('a', alternates: ['à'])),
      );
    });
  });

  group('LetterKeymap.fromStrings', () {
    test('splits each row by grapheme cluster', () {
      final keymap = LetterKeymap.fromStrings(
        name: 'Test',
        rows: ['e\u0301x', '👨‍👩‍👧y'],
      );
      expect(keymap.rows[0].map((key) => key.character), ['e\u0301', 'x']);
      expect(keymap.rows[1].map((key) => key.character), ['👨‍👩‍👧', 'y']);
    });

    test('a multi-codepoint LetterKey stays whole', () {
      const key = LetterKey('لا', alternates: ['لأ']);
      const keymap = LetterKeymap(
        name: 'Test',
        rows: [
          [key],
        ],
        hasShiftKey: false,
      );
      final binding = keymap.build().layer('default')!.bindings['auto:0:0']!;
      expect((binding.action as CharacterAction).character, 'لا');
      expect(binding.alternates.map((a) => a.label), contains('لأ'));
    });

    test('lam-alef splits into two graphemes, as UAX #29 says', () {
      final keymap = LetterKeymap.fromStrings(name: 'Test', rows: ['لا']);
      expect(keymap.rows.single.map((key) => key.character), ['ل', 'ا']);
    });

    test('looks alternates and shifted text up by character', () {
      final keymap = LetterKeymap.fromStrings(
        name: 'Test',
        rows: ['ai', 'ß'],
        alternates: {
          'a': ['á', 'à'],
          'i': ['î'],
        },
        shifted: {'i': 'İ', 'ß': 'ẞ'},
      );
      expect(keymap.rows[0][0].alternates, ['á', 'à']);
      expect(keymap.rows[0][1].alternates, ['î']);
      expect(keymap.rows[0][1].shifted, 'İ');
      expect(keymap.rows[1][0].shifted, 'ẞ');
    });

    test('carries the options through', () {
      final keymap = LetterKeymap.fromStrings(
        name: 'Test',
        rows: ['ab'],
        hasShiftKey: false,
        showDigitHints: false,
      );
      expect(keymap.hasShiftKey, isFalse);
      expect(keymap.showDigitHints, isFalse);
    });
  });

  group('LetterKeymap.buildRows', () {
    final usRows = LetterKeymap.fromStrings(
      name: 'US',
      rows: const ['qwertyuiop', 'asdfghjkl', 'zxcvbnm'],
    );

    test(
      'US rows keep the US shape: ten keys, inset home, Shift/Backspace',
      () {
        final rows = usRows.buildRows();
        expect(rows, hasLength(4));
        expect(rows[0], hasLength(10));
        expect(rows[1].first, const RowGap(flex: 0.5));
        expect(rows[1].last, const RowGap(flex: 0.5));
        expect(rows[2].first, isA<RowSpan>());
        expect((rows[2].first as RowSpan).binding.action, isA<ShiftAction>());
        expect(rows[2].last, isA<RowSpan>());
        expect(
          (rows[2].last as RowSpan).binding.action,
          isA<BackspaceAction>(),
        );
      },
    );

    test('the bottom action row is the US one', () {
      final row = usRows.buildRows().last;
      expect(row[0], same(UsEnKeymap.symbolsKey));
      expect(row[1], same(UsEnKeymap.commaKey));
      expect(row[2], isA<RowSpan>());
      expect((row[2] as RowSpan).binding.action, isA<SpaceAction>());
      expect((row[2] as RowSpan).flex, 5);
      expect(row[3], same(UsEnKeymap.periodKey));
      expect(row[4], isA<RowSpan>());
      expect((row[4] as RowSpan).binding.action, isA<EnterAction>());
    });

    test('an emoji key takes a unit from the spacebar', () {
      final row = usRows.buildRows(hasEmojiKey: true).last;
      expect(row[2], same(UsEnKeymap.emojiKey));
      expect((row[3] as RowSpan).flex, 4);
    });

    test('a number row goes on top and the letter hints stay', () {
      final rows = usRows.buildRows(hasNumberRow: true);
      expect(rows, hasLength(5));
      expect(rows[0], hasLength(10));
      expect(
        (rows[0][0] as KeyBinding).action,
        const KeyboardAction.character('1'),
      );
      // The US layout keeps the top row's digit alternates with a number row.
      final q = rows[1][0] as KeyBinding;
      expect(q.alternates.first.label, '1');
    });

    test('arbitrary row counts: gaps between, Shift/Backspace last', () {
      final rows = LetterKeymap.fromStrings(
        name: 'Four',
        rows: const ['12345', 'qwer', 'asdf', 'zxcv'],
      ).buildRows();
      expect(rows, hasLength(5));
      expect(rows[0], hasLength(5));
      expect(rows[1].first, const RowGap(flex: 0.5));
      expect(rows[1].last, const RowGap(flex: 0.5));
      expect(rows[2].first, const RowGap(flex: 0.5));
      expect(rows[2].last, const RowGap(flex: 0.5));
      expect((rows[3].first as RowSpan).binding.action, isA<ShiftAction>());
      expect((rows[3].last as RowSpan).binding.action, isA<BackspaceAction>());
      expect(rows[4], hasLength(5));
    });

    test('a narrower middle row keeps the half-key insets', () {
      final rows = LetterKeymap.fromStrings(
        name: 'Ten nine seven',
        rows: const ['qwertyuiop', 'asdfghjkl', 'zxcvbnm'],
      ).buildRows();
      expect(rows[1].first, const RowGap(flex: 0.5));
      expect(rows[1].last, const RowGap(flex: 0.5));
    });

    test('a middle row as wide as the widest row gets no side gaps', () {
      final rows = LetterKeymap.fromStrings(
        name: 'Ten ten seven',
        rows: const ['qwertyuiop', 'asdfghjkl;', 'zxcvbnm'],
      ).buildRows();
      expect(rows[0], hasLength(10));
      expect(rows[1], hasLength(10));
      expect(rows[1].first, isA<KeyBinding>());
      expect(rows[1].last, isA<KeyBinding>());
      expect((rows[2].first as RowSpan).binding.action, isA<ShiftAction>());
    });

    test('no Shift key where there is no case, Backspace stays', () {
      final rows = LetterKeymap.fromStrings(
        name: 'No case',
        rows: const ['abc', 'def', 'ghi'],
        hasShiftKey: false,
      ).buildRows();
      expect(rows[2].first, isA<KeyBinding>());
      expect(rows[2].whereType<RowSpan>().map((span) => span.binding.action), [
        isA<BackspaceAction>(),
      ]);
    });

    test('digit hints follow showDigitHints', () {
      KeyBinding top(LetterKeymap keymap) =>
          keymap.buildRows()[0][0] as KeyBinding;
      expect(top(usRows).alternates.first.label, '1');
      final noHints = LetterKeymap.fromStrings(
        name: 'No hints',
        rows: const ['qwertyuiop', 'asdf', 'zxcv'],
        showDigitHints: false,
      );
      expect(top(noHints).alternates, isEmpty);
    });

    test('an eleventh top-row key gets no digit hint', () {
      final rows = LetterKeymap.fromStrings(
        name: 'Eleven',
        rows: const ['qwertyuiopü', 'asdf', 'zxcv'],
      ).buildRows();
      final extra = rows[0][10] as KeyBinding;
      expect(extra.alternates, isEmpty);
    });

    test('custom comma and period keys take their slots', () {
      final comma = KeyBinding.character('،', label: '،');
      final period = KeyBinding.character('۔', label: '۔');
      final row = LetterKeymap.fromStrings(
        name: 'Custom',
        rows: const ['qwertyuiop'],
        comma: comma,
        period: period,
      ).buildRows().last;
      expect(row[1], same(comma));
      expect(row[3], same(period));
    });
  });

  group('LetterKeymap.build', () {
    final keymap = LetterKeymap.fromStrings(
      name: 'Test',
      rows: const ['abcdef', 'ghij', 'kl'],
    );

    test('is named, has the US layers and validates', () {
      final built = keymap.build();
      expect(built.name, 'Test');
      expect(built.defaultLayerName, 'default');
      expect(built.layerNames, ['default', 'symbols', 'symbolsAlt', 'numbers']);
      expect(built.layer('symbols'), UsEnKeymap.standard.layer('symbols'));
      expect(built.validate, returnsNormally);
    });

    test('custom symbols layers replace the US ones', () {
      final symbols = KeyboardLayer.rows('symbols', [
        [KeyBinding.character('x')],
      ]);
      final symbolsAlt = KeyboardLayer.rows('symbolsAlt', [
        [KeyBinding.character('y')],
      ]);
      final built = LetterKeymap(
        name: 'Custom',
        rows: const [
          [LetterKey('a')],
        ],
        symbols: symbols,
        symbolsAlt: symbolsAlt,
      ).build();
      expect(built.layer('symbols'), same(symbols));
      expect(built.layer('symbolsAlt'), same(symbolsAlt));
      expect(built.validate, returnsNormally);
    });

    test('the emoji and number row options validate', () {
      for (final built in [
        keymap.build(hasEmojiKey: true),
        keymap.build(hasNumberRow: true),
        keymap.build(hasEmojiKey: true, hasNumberRow: true),
      ]) {
        expect(built.validate, returnsNormally);
      }
    });

    test('value equality covers the rows and options', () {
      final a = LetterKeymap.fromStrings(
        name: 'T',
        rows: const ['ab'],
        alternates: {
          'a': ['á'],
        },
      );
      final b = LetterKeymap.fromStrings(
        name: 'T',
        rows: const ['ab'],
        alternates: {
          'a': ['á'],
        },
      );
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(
        a,
        isNot(
          LetterKeymap.fromStrings(
            name: 'T',
            rows: const ['ab'],
            alternates: {
              'a': ['à'],
            },
          ),
        ),
      );
      expect(a, isNot(LetterKeymap.fromStrings(name: 'T', rows: const ['ac'])));
      expect(a, isNot(LetterKeymap.fromStrings(name: 'U', rows: const ['ab'])));
      expect(
        a,
        isNot(
          LetterKeymap.fromStrings(
            name: 'T',
            rows: const ['ab'],
            hasShiftKey: false,
          ),
        ),
      );
    });
  });
}
