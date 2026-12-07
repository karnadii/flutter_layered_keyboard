import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

void main() {
  group('LayeredKeyboardEvent', () {
    const key = KeyDefinition(
      action: KeyboardAction.character('a'),
      label: 'a',
    );

    LayeredKeyboardEvent event({
      Set<ModifierType> modifiers = const {},
      KeyAlternate? alternate,
    }) {
      return LayeredKeyboardEvent(
        type: LayeredKeyboardEventType.keyTap,
        key: key,
        layerName: 'default',
        modifiers: modifiers,
        alternate: alternate,
      );
    }

    test(
      'events with equal but separately allocated modifier sets are equal',
      () {
        final a = event(modifiers: const {ModifierType.ctrl, ModifierType.alt});
        final b = event(modifiers: const {ModifierType.alt, ModifierType.ctrl});

        expect(a, equals(b));
        expect(a.hashCode, equals(b.hashCode));
      },
    );

    test('different modifier sets are not equal', () {
      final a = event(modifiers: const {ModifierType.ctrl});
      final b = event(modifiers: const {ModifierType.alt});

      expect(a, isNot(equals(b)));
    });

    test('effectiveAction falls back to the primary key action', () {
      expect(
        event().effectiveAction,
        equals(const KeyboardAction.character('a')),
      );
    });

    test('effectiveAction prefers the selected alternate action', () {
      const alternate = KeyAlternate(
        action: KeyboardAction.tab(),
        label: 'Tab',
      );
      final e = event(alternate: alternate);

      expect(e.effectiveAction, equals(const KeyboardAction.tab()));
      expect(e.effectiveAction, isA<TabAction>());
    });

    test('a character alternate overrides the primary character action', () {
      const alternate = KeyAlternate(
        action: KeyboardAction.character('é'),
        label: 'é',
      );

      expect(
        event(alternate: alternate).effectiveAction,
        equals(const KeyboardAction.character('é')),
      );
    });
  });
}
