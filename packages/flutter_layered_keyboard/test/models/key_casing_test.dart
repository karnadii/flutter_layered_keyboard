import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/src/models/key_alternate.dart';
import 'package:flutter_layered_keyboard/src/models/text_case.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('KeyBinding casing', () {
    test('a decomposed letter is upper-cased as one grapheme', () {
      const key = KeyBinding(
        action: KeyboardAction.character('e\u0301'),
        label: 'e\u0301',
      );

      expect(key.resolveLabel(isShifted: true, isCapsLocked: false), 'E\u0301');
      expect(key.resolveLabel(isShifted: false, isCapsLocked: true), 'E\u0301');
      expect(
        key.resolveSemanticLabel(isShifted: true, isCapsLocked: false),
        'E\u0301',
      );
    });

    test('explicit shifted text stays verbatim', () {
      const key = KeyBinding(
        action: KeyboardAction.character('a'),
        label: 'a',
        shiftedAction: KeyboardAction.character('x'),
        shiftedLabel: 'x',
      );

      expect(key.resolveLabel(isShifted: true, isCapsLocked: false), 'x');
      expect(
        key.resolveSemanticLabel(isShifted: true, isCapsLocked: false),
        'x',
      );
    });

    test('text of several graphemes keeps its casing', () {
      const key = KeyBinding(
        action: KeyboardAction.character('.com'),
        label: '.com',
      );

      expect(key.resolveLabel(isShifted: true, isCapsLocked: false), '.com');
      expect(
        key.resolveSemanticLabel(isShifted: true, isCapsLocked: false),
        isNot('.COM'),
      );
    });
  });

  group('KeyAlternate casing', () {
    test('a decomposed letter is upper-cased as one grapheme', () {
      final alternate = KeyAlternate.character('e\u0301');

      expect(
        resolveAlternateDisplayLabel(alternate, isUpperCase: true),
        'E\u0301',
      );
      expect(
        resolveAlternateSemanticLabel(alternate, isUpperCase: true),
        'E\u0301',
      );
    });

    test('text of several graphemes keeps its casing', () {
      final alternate = KeyAlternate.character('.com');

      expect(
        resolveAlternateDisplayLabel(alternate, isUpperCase: true),
        '.com',
      );
    });
  });

  test('a letter becomes one letter, on the web too', () {
    expect(upperCaseSingleGrapheme('ß'), 'ẞ');
    expect(upperCaseSingleGrapheme('ΐ'), 'ΐ');
    expect(upperCaseSingleGrapheme('é'), 'É');
    expect(upperCaseSingleGrapheme('e\u0301'), 'E\u0301');
    expect(upperCaseSingleGrapheme('.com'), '.com');
  });
}
