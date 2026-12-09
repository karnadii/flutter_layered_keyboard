import 'package:flutter/services.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const layout = HostKeyboardLayout.us;

  HostKeyStroke? stroke(String character) => layout.strokeFor(character);

  test('types letters in either case with the right Shift', () {
    expect(stroke('a'), const HostKeyStroke(PhysicalKeyboardKey.keyA));
    expect(
      stroke('A'),
      const HostKeyStroke(PhysicalKeyboardKey.keyA, isShifted: true),
    );
    expect(stroke('z'), const HostKeyStroke(PhysicalKeyboardKey.keyZ));
    expect(stroke('Z')!.isShifted, isTrue);
  });

  test('types digits unshifted and their symbols with Shift', () {
    expect(stroke('1'), const HostKeyStroke(PhysicalKeyboardKey.digit1));
    expect(
      stroke('!'),
      const HostKeyStroke(PhysicalKeyboardKey.digit1, isShifted: true),
    );
    expect(stroke('0'), const HostKeyStroke(PhysicalKeyboardKey.digit0));
    expect(
      stroke(')'),
      const HostKeyStroke(PhysicalKeyboardKey.digit0, isShifted: true),
    );
  });

  test('types the punctuation keys with their shift pairs', () {
    expect(stroke(';'), const HostKeyStroke(PhysicalKeyboardKey.semicolon));
    expect(
      stroke(':'),
      const HostKeyStroke(PhysicalKeyboardKey.semicolon, isShifted: true),
    );
    expect(stroke(','), const HostKeyStroke(PhysicalKeyboardKey.comma));
    expect(
      stroke('<'),
      const HostKeyStroke(PhysicalKeyboardKey.comma, isShifted: true),
    );
    expect(stroke('`'), const HostKeyStroke(PhysicalKeyboardKey.backquote));
    expect(
      stroke('~'),
      const HostKeyStroke(PhysicalKeyboardKey.backquote, isShifted: true),
    );
    expect(stroke('\\'), const HostKeyStroke(PhysicalKeyboardKey.backslash));
    expect(
      stroke('|'),
      const HostKeyStroke(PhysicalKeyboardKey.backslash, isShifted: true),
    );
  });

  test('types the whitespace keys', () {
    expect(stroke(' '), const HostKeyStroke(PhysicalKeyboardKey.space));
    expect(stroke('\n'), const HostKeyStroke(PhysicalKeyboardKey.enter));
    expect(stroke('\t'), const HostKeyStroke(PhysicalKeyboardKey.tab));
  });

  test('has no key for a character it cannot type', () {
    expect(stroke('é'), isNull);
    expect(stroke('€'), isNull);
    expect(stroke('😀'), isNull);
    expect(stroke(''), isNull);
    expect(stroke('ab'), isNull);
  });
}
