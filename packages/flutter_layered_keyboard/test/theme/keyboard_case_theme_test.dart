import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('KeyboardCaseTheme', () {
    const base = KeyboardCaseTheme(
      decoration: BoxDecoration(color: Color(0xFF111111)),
      padding: EdgeInsets.all(4),
      fit: KeyboardCaseFit.keys,
      plate: BoxDecoration(color: Color(0xFF222222)),
    );

    test('defaults to nothing around the keys', () {
      const empty = KeyboardCaseTheme();
      expect(empty.decoration, isNull);
      expect(empty.padding, EdgeInsets.zero);
      expect(empty.fit, isNull);
      expect(empty.plate, isNull);
    });

    test('copyWith replaces only the given fields', () {
      final copy = base.copyWith(padding: const EdgeInsets.all(9));
      expect(copy.decoration, base.decoration);
      expect(copy.padding, const EdgeInsets.all(9));
      expect(copy.fit, base.fit);
      expect(copy.plate, base.plate);
    });

    test('copyWith can clear its nullable fields', () {
      final cleared = base.copyWith(decoration: null, fit: null, plate: null);
      expect(cleared.decoration, isNull);
      expect(cleared.fit, isNull);
      expect(cleared.plate, isNull);
      expect(cleared.padding, base.padding);
      // Omitted arguments keep their value.
      expect(base.copyWith().decoration, base.decoration);
      expect(base.copyWith().fit, base.fit);
      expect(base.copyWith().plate, base.plate);
    });

    test('compares by value', () {
      expect(
        base,
        const KeyboardCaseTheme(
          decoration: BoxDecoration(color: Color(0xFF111111)),
          padding: EdgeInsets.all(4),
          fit: KeyboardCaseFit.keys,
          plate: BoxDecoration(color: Color(0xFF222222)),
        ),
      );
      expect(base, isNot(base.copyWith(fit: KeyboardCaseFit.width)));
      expect(
        base.hashCode,
        isNot(base.copyWith(fit: KeyboardCaseFit.width).hashCode),
      );
    });

    test('lerp blends the decorations and padding, and switches fit', () {
      const other = KeyboardCaseTheme(
        decoration: BoxDecoration(color: Color(0xFFAAAAAA)),
        padding: EdgeInsets.all(12),
        fit: KeyboardCaseFit.width,
        plate: BoxDecoration(color: Color(0xFFBBBBBB)),
      );
      final half = KeyboardCaseTheme.lerp(base, other, 0.5);
      expect(
        half.decoration,
        Decoration.lerp(base.decoration, other.decoration, 0.5),
      );
      expect(half.padding, EdgeInsets.lerp(base.padding, other.padding, 0.5));
      expect(half.fit, KeyboardCaseFit.width);
      expect(
        KeyboardCaseTheme.lerp(base, other, 0.49).fit,
        KeyboardCaseFit.keys,
      );
      expect(half.plate, Decoration.lerp(base.plate, other.plate, 0.5));
      expect(KeyboardCaseTheme.lerp(base, other, 0), base);
      expect(KeyboardCaseTheme.lerp(base, other, 1), other);
      expect(
        KeyboardCaseTheme.lerp(null, null, 0.5),
        const KeyboardCaseTheme(),
      );
    });

    test('physical has a body, a plate and padding', () {
      final light = KeyboardCaseTheme.physical();
      final dark = KeyboardCaseTheme.physical(brightness: Brightness.dark);
      expect(light.decoration, isA<BoxDecoration>());
      expect(light.plate, isA<BoxDecoration>());
      expect(light.padding, const EdgeInsets.all(14));
      expect(light.fit, isNull);
      expect(light, isNot(dark));
      expect(
        KeyboardCaseTheme.physical(color: const Color(0xFF884422)).decoration,
        isNotNull,
      );
    });
  });

  group('KeyboardBoardTheme', () {
    const base = KeyboardBoardTheme(backgroundColor: Color(0xFF101010));

    test('padding and case default to none', () {
      expect(base.outerBackgroundColor, isNull);
      expect(base.padding, EdgeInsets.zero);
      expect(base.caseTheme, const KeyboardCaseTheme());
    });

    test('copyWith replaces only the given fields', () {
      final copy = base.copyWith(
        backgroundColor: const Color(0xFF202020),
        padding: const EdgeInsets.all(3),
      );
      expect(copy.backgroundColor, const Color(0xFF202020));
      expect(copy.padding, const EdgeInsets.all(3));
      expect(copy.caseTheme, base.caseTheme);
      expect(copy.outerBackgroundColor, base.outerBackgroundColor);
    });

    test('copyWith can clear the outer background', () {
      const board = KeyboardBoardTheme(
        backgroundColor: Color(0xFF101010),
        outerBackgroundColor: Color(0xFF202020),
      );
      expect(
        board.copyWith(outerBackgroundColor: null).outerBackgroundColor,
        isNull,
      );
      expect(board.copyWith().outerBackgroundColor, const Color(0xFF202020));
    });

    test('compares by value', () {
      expect(
        base,
        const KeyboardBoardTheme(backgroundColor: Color(0xFF101010)),
      );
      expect(base, isNot(base.copyWith(padding: const EdgeInsets.all(1))));
      expect(
        base.copyWith(
          caseTheme: const KeyboardCaseTheme(fit: KeyboardCaseFit.keys),
        ),
        isNot(base),
      );
    });

    test('lerp blends colors, padding and the case', () {
      const other = KeyboardBoardTheme(
        backgroundColor: Color(0xFF303030),
        outerBackgroundColor: Color(0xFF404040),
        padding: EdgeInsets.all(10),
        caseTheme: KeyboardCaseTheme(fit: KeyboardCaseFit.width),
      );
      final half = KeyboardBoardTheme.lerp(base, other, 0.5);
      expect(
        half.backgroundColor,
        Color.lerp(base.backgroundColor, other.backgroundColor, 0.5),
      );
      expect(
        half.outerBackgroundColor,
        Color.lerp(base.outerBackgroundColor, other.outerBackgroundColor, 0.5),
      );
      expect(half.padding, EdgeInsets.lerp(base.padding, other.padding, 0.5));
      expect(
        half.caseTheme,
        KeyboardCaseTheme.lerp(base.caseTheme, other.caseTheme, 0.5),
      );
      expect(KeyboardBoardTheme.lerp(base, other, 0), base);
      expect(KeyboardBoardTheme.lerp(base, other, 1), other);
    });
  });

  group('KeyboardTheme board', () {
    const base = KeyboardTheme(
      board: KeyboardBoardTheme(backgroundColor: Color(0xFF101010)),
      keyColor: Color(0xFFE0E0E0),
      keyPressedColor: Color(0xFFC0C0C0),
      textColor: Color(0xFF000000),
    );

    test('the board takes part in equality and copyWith', () {
      final other = base.copyWith(
        board: base.board.copyWith(backgroundColor: const Color(0xFF202020)),
      );
      expect(other, isNot(base));
      expect(other.keyColor, base.keyColor);
      expect(base.copyWith(), base);
      expect(base.copyWith().hashCode, base.hashCode);
    });

    test('lerp carries the board', () {
      final other = base.copyWith(
        board: base.board.copyWith(
          backgroundColor: const Color(0xFF202020),
          caseTheme: const KeyboardCaseTheme(fit: KeyboardCaseFit.keys),
        ),
      );
      expect(KeyboardTheme.lerp(base, other, 0).board, base.board);
      expect(KeyboardTheme.lerp(base, other, 1).board, other.board);
      expect(
        KeyboardTheme.lerp(base, other, 0.5).board.backgroundColor,
        Color.lerp(
          base.board.backgroundColor,
          other.board.backgroundColor,
          0.5,
        ),
      );
    });
  });
}
