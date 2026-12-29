import 'package:flutter/services.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const layout = TargetKeyboardLayout.us;

  TargetKeyStroke? stroke(String character) =>
      layout.strokesFor(character)?.single;

  test('types letters in either case with the right Shift', () {
    expect(stroke('a'), const TargetKeyStroke(PhysicalKeyboardKey.keyA));
    expect(
      stroke('A'),
      const TargetKeyStroke(PhysicalKeyboardKey.keyA, isShifted: true),
    );
    expect(stroke('z'), const TargetKeyStroke(PhysicalKeyboardKey.keyZ));
    expect(stroke('Z')!.isShifted, isTrue);
  });

  test('types digits unshifted and their symbols with Shift', () {
    expect(stroke('1'), const TargetKeyStroke(PhysicalKeyboardKey.digit1));
    expect(
      stroke('!'),
      const TargetKeyStroke(PhysicalKeyboardKey.digit1, isShifted: true),
    );
    expect(stroke('0'), const TargetKeyStroke(PhysicalKeyboardKey.digit0));
    expect(
      stroke(')'),
      const TargetKeyStroke(PhysicalKeyboardKey.digit0, isShifted: true),
    );
  });

  test('types the punctuation keys with their shift pairs', () {
    expect(stroke(';'), const TargetKeyStroke(PhysicalKeyboardKey.semicolon));
    expect(
      stroke(':'),
      const TargetKeyStroke(PhysicalKeyboardKey.semicolon, isShifted: true),
    );
    expect(stroke(','), const TargetKeyStroke(PhysicalKeyboardKey.comma));
    expect(
      stroke('<'),
      const TargetKeyStroke(PhysicalKeyboardKey.comma, isShifted: true),
    );
    expect(stroke('`'), const TargetKeyStroke(PhysicalKeyboardKey.backquote));
    expect(
      stroke('~'),
      const TargetKeyStroke(PhysicalKeyboardKey.backquote, isShifted: true),
    );
    expect(stroke('\\'), const TargetKeyStroke(PhysicalKeyboardKey.backslash));
    expect(
      stroke('|'),
      const TargetKeyStroke(PhysicalKeyboardKey.backslash, isShifted: true),
    );
  });

  test('types the whitespace keys', () {
    expect(stroke(' '), const TargetKeyStroke(PhysicalKeyboardKey.space));
    expect(stroke('\n'), const TargetKeyStroke(PhysicalKeyboardKey.enter));
    expect(stroke('\t'), const TargetKeyStroke(PhysicalKeyboardKey.tab));
  });

  test('has no key for a character it cannot type', () {
    expect(stroke('é'), isNull);
    expect(stroke('€'), isNull);
    expect(stroke('😀'), isNull);
    expect(stroke(''), isNull);
    expect(stroke('ab'), isNull);
  });
}
