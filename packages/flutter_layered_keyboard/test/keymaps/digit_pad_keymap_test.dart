import 'dart:math' as math;

import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';

/// The slot of each digit key in reading order, the last row's middle last.
const List<String> digitSlots = [
  'auto:0:0',
  'auto:0:1',
  'auto:0:2',
  'auto:1:0',
  'auto:1:1',
  'auto:1:2',
  'auto:2:0',
  'auto:2:1',
  'auto:2:2',
  'auto:3:1',
];

KeyBinding keyAt(Keymap keymap, String slot) =>
    keymap.layer(keymap.defaultLayerName)!.bindings[slot]!;

String? characterOf(KeyBinding key) => switch (key.action) {
  CharacterAction(:final character) => character,
  _ => null,
};

/// The digits of [keymap] in reading order.
List<String> digitsOf(Keymap keymap) => [
  for (final slot in digitSlots) characterOf(keyAt(keymap, slot))!,
];

/// The key of [keymap] that types [digit].
KeyBinding digitKey(Keymap keymap, String digit) => keymap
    .layer(keymap.defaultLayerName)!
    .bindings
    .values
    .singleWhere((key) => characterOf(key) == digit);

const List<String> arabicIndic = [
  '٠',
  '١',
  '٢',
  '٣',
  '٤',
  '٥',
  '٦',
  '٧',
  '٨',
  '٩',
];

void main() {
  group('DigitPadKeymap.standard', () {
    test('counts 1 to 9, puts 0 with + last, and keeps the action keys', () {
      final keymap = DigitPadKeymap.standard;
      expect(keymap.name, 'Digit pad');
      expect(digitsOf(keymap), [
        '1',
        '2',
        '3',
        '4',
        '5',
        '6',
        '7',
        '8',
        '9',
        '0',
      ]);
      expect(keyAt(keymap, 'auto:3:0').action, isA<BackspaceAction>());
      expect(keyAt(keymap, 'auto:3:2').action, isA<EnterAction>());
      final zero = keyAt(keymap, 'auto:3:1');
      expect([for (final alternate in zero.alternates) alternate.label], ['+']);
      expect(
        [for (final alternate in zero.alternates) alternate.action],
        [const KeyboardAction.character('+')],
      );
      expect(keymap.validate, returnsNormally);
    });

    test('shows no press popup on its digits', () {
      for (final slot in digitSlots) {
        expect(
          keyAt(DigitPadKeymap.standard, slot).showPressPopup,
          isFalse,
          reason: slot,
        );
      }
    });
  });

  group('DigitPadKeymap.shuffled', () {
    test('is deterministic for a fixed seed', () {
      expect(
        digitsOf(DigitPadKeymap.shuffled(random: math.Random(42))),
        digitsOf(DigitPadKeymap.shuffled(random: math.Random(42))),
      );
    });

    test('places every digit once and keeps the action keys in place', () {
      final keymap = DigitPadKeymap.shuffled(random: math.Random(42));
      final digits = digitsOf(keymap);
      expect(keymap.name, 'Digit pad');
      expect(digits, hasLength(10));
      expect(digits.toSet(), {
        for (var digit = 0; digit < 10; digit++) '$digit',
      });
      expect(keyAt(keymap, 'auto:3:0').action, isA<BackspaceAction>());
      expect(keyAt(keymap, 'auto:3:2').action, isA<EnterAction>());
      expect(keymap.validate, returnsNormally);
    });

    test('has no + hint on 0 and no press popups by default', () {
      final keymap = DigitPadKeymap.shuffled(random: math.Random(42));
      expect(digitKey(keymap, '0').alternates, isEmpty);
      for (final slot in digitSlots) {
        expect(keyAt(keymap, slot).showPressPopup, isFalse, reason: slot);
      }
    });

    test('shows the + hint on 0 when asked', () {
      final keymap = DigitPadKeymap.shuffled(
        random: math.Random(42),
        showPlusOnZero: true,
      );
      final zero = digitKey(keymap, '0');
      expect(
        [for (final alternate in zero.alternates) alternate.action],
        [const KeyboardAction.character('+')],
      );
      for (final digit in ['1', '2', '3', '4', '5', '6', '7', '8', '9']) {
        expect(digitKey(keymap, digit).alternates, isEmpty, reason: digit);
      }
    });

    test('different seeds produce different orders', () {
      expect(
        digitsOf(DigitPadKeymap.shuffled(random: math.Random(1))),
        isNot(digitsOf(DigitPadKeymap.shuffled(random: math.Random(2)))),
      );
    });
  });

  group('DigitPadKeymap.withDigits', () {
    test('uses the given digits in reading order', () {
      final keymap = DigitPadKeymap.withDigits(
        arabicIndic,
        name: 'Arabic-Indic',
      );
      expect(keymap.name, 'Arabic-Indic');
      expect(digitsOf(keymap), arabicIndic);
      for (final digit in arabicIndic) {
        final key = digitKey(keymap, digit);
        expect(key.label, digit);
        expect(key.action, KeyboardAction.character(digit));
        expect(key.showPressPopup, isFalse);
        expect(key.alternates, isEmpty);
      }
      expect(keyAt(keymap, 'auto:3:0').action, isA<BackspaceAction>());
      expect(keyAt(keymap, 'auto:3:2').action, isA<EnterAction>());
      expect(keymap.validate, returnsNormally);
    });

    test('adds the + alternate to 0 only when asked', () {
      // The zero leads, so the hint follows the digit, not the slot.
      const custom = ['0', '9', '8', '7', '6', '5', '4', '3', '2', '1'];
      final plain = DigitPadKeymap.withDigits(custom);
      expect(digitKey(plain, '0').alternates, isEmpty);

      final hinted = DigitPadKeymap.withDigits(custom, showPlusOnZero: true);
      final zero = digitKey(hinted, '0');
      expect([for (final alternate in zero.alternates) alternate.label], ['+']);
      expect(
        [for (final alternate in zero.alternates) alternate.action],
        [const KeyboardAction.character('+')],
      );
      for (final digit in ['1', '2', '3', '4', '5', '6', '7', '8', '9']) {
        expect(digitKey(hinted, digit).alternates, isEmpty, reason: digit);
      }
    });

    test('rejects a list that is not ten digits long', () {
      expect(() => DigitPadKeymap.withDigits(const []), throwsArgumentError);
      expect(
        () => DigitPadKeymap.withDigits(const ['1', '2', '3']),
        throwsArgumentError,
      );
      expect(
        () => DigitPadKeymap.withDigits(const [
          '0',
          '1',
          '2',
          '3',
          '4',
          '5',
          '6',
          '7',
          '8',
          '9',
          '10',
        ]),
        throwsArgumentError,
      );
    });
  });
}
