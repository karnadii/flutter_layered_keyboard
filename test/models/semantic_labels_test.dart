import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

void main() {
  group('semantic labels', () {
    test('defaultSemanticLabel is human-readable for action keys', () {
      expect(const KeyboardAction.space().defaultSemanticLabel, 'Space');
      expect(
        const KeyboardAction.backspace().defaultSemanticLabel,
        'Backspace',
      );
      expect(
        const KeyboardAction.deleteWord().defaultSemanticLabel,
        'Delete word',
      );
      expect(const KeyboardAction.enter().defaultSemanticLabel, 'Enter');
      expect(const KeyboardAction.shift().defaultSemanticLabel, 'Shift');
      expect(const KeyboardAction.capsLock().defaultSemanticLabel, 'Caps Lock');
      expect(
        const KeyboardAction.arrowLeft().defaultSemanticLabel,
        'Left arrow',
      );
      expect(
        const KeyboardAction.modifier(ModifierType.ctrl).defaultSemanticLabel,
        'Control',
      );
      expect(const KeyboardAction.tab().defaultSemanticLabel, 'Tab');
      expect(
        const KeyboardAction.dismiss().defaultSemanticLabel,
        'Dismiss keyboard',
      );
    });

    test(
      'KeyDefinition resolves explicit label, shifted char, then action',
      () {
        const letter = KeyDefinition(
          action: KeyboardAction.character('a'),
          label: 'a',
        );
        expect(
          letter.resolveSemanticLabel(isShifted: false, isCapsLocked: false),
          'a',
        );
        expect(
          letter.resolveSemanticLabel(isShifted: true, isCapsLocked: false),
          'A',
        );
        expect(
          letter.resolveSemanticLabel(isShifted: false, isCapsLocked: true),
          'A',
        );

        const space = KeyDefinition(action: KeyboardAction.space(), label: '');
        expect(
          space.resolveSemanticLabel(isShifted: false, isCapsLocked: false),
          'Space',
        );

        const explicit = KeyDefinition(
          action: KeyboardAction.character('a'),
          label: 'a',
          semanticLabel: 'Alpha',
        );
        expect(
          explicit.resolveSemanticLabel(isShifted: true, isCapsLocked: false),
          'Alpha',
        );
      },
    );

    test(
      'semanticLabel participates in KeyDefinition equality and copyWith',
      () {
        const base = KeyDefinition(
          action: KeyboardAction.character('a'),
          label: 'a',
        );
        const labelled = KeyDefinition(
          action: KeyboardAction.character('a'),
          label: 'a',
          semanticLabel: 'Alpha',
        );

        expect(base, isNot(equals(labelled)));
        expect(base.hashCode, isNot(equals(labelled.hashCode)));
        expect(base.copyWith(semanticLabel: 'Alpha'), equals(labelled));
      },
    );

    test(
      'semanticLabel participates in KeyAlternate equality and hashCode',
      () {
        const base = KeyAlternate(
          action: KeyboardAction.character('e'),
          label: 'e',
        );
        const labelled = KeyAlternate(
          action: KeyboardAction.character('e'),
          label: 'e',
          semanticLabel: 'E acute',
        );

        expect(base, isNot(equals(labelled)));
        expect(base.hashCode, isNot(equals(labelled.hashCode)));
      },
    );
  });
}
