// These instances are deliberately not const, so that equality is not satisfied
// by canonicalization.
// ignore_for_file: prefer_const_constructors

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

/// A host's own device-free custom action, as a host would write one.
final class _ToggleTorchAction extends CustomAction {
  const _ToggleTorchAction();

  @override
  String get semanticLabel => 'Torch';
}

void main() {
  group('KeyboardAction', () {
    test('dismiss factory produces a DismissKeyboardAction', () {
      final action = const KeyboardAction.dismissKeyboard();

      expect(action, isA<DismissKeyboardAction>());
      expect(action.defaultLabel, 'Dismiss');
    });

    /// Each entry constructs a fresh (non-`const`) stateless singleton so the
    /// test exercises the inherited value equality instead of Dart's `const`
    /// canonicalization.
    final statelessFactories = <String, KeyboardAction Function()>{
      'ShiftAction': () => KeyboardAction.shift(),
      'CapsLockAction': () => KeyboardAction.capsLock(),
      'BackspaceAction': () => KeyboardAction.backspace(),
      'DeleteWordAction': () => KeyboardAction.deleteWord(),
      'EnterAction': () => KeyboardAction.enter(),
      'SpaceAction': () => KeyboardAction.space(),
      'NoopAction': () => KeyboardAction.noop(),
      'ArrowLeftAction': () => KeyboardAction.arrowLeft(),
      'ArrowRightAction': () => KeyboardAction.arrowRight(),
      'ArrowUpAction': () => KeyboardAction.arrowUp(),
      'ArrowDownAction': () => KeyboardAction.arrowDown(),
      'HomeAction': () => KeyboardAction.home(),
      'EndAction': () => KeyboardAction.end(),
      'PageUpAction': () => KeyboardAction.pageUp(),
      'PageDownAction': () => KeyboardAction.pageDown(),
      'TabAction': () => KeyboardAction.tab(),
      'SelectAllAction': () => KeyboardAction.selectAll(),
      'CutAction': () => KeyboardAction.cut(),
      'CopyAction': () => KeyboardAction.copy(),
      'PasteAction': () => KeyboardAction.paste(),
      'ClearAction': () => KeyboardAction.clear(),
      'DismissKeyboardAction': () => KeyboardAction.dismissKeyboard(),
    };

    group('stateless singleton equality', () {
      for (final entry in statelessFactories.entries) {
        test('${entry.key}: non-const instances compare and hash equal', () {
          final a = entry.value();
          final b = entry.value();

          // Guard against accidentally reintroducing const canonicalization.
          expect(
            identical(a, b),
            isFalse,
            reason: 'instances must be non-const',
          );
          expect(a, equals(b));
          expect(b, equals(a));
          expect(a.hashCode, equals(b.hashCode));
        });
      }

      test('different stateless action types are unequal', () {
        final values = statelessFactories.values.map((f) => f()).toList();
        final names = statelessFactories.keys.toList();

        for (var i = 0; i < values.length; i++) {
          for (var j = i + 1; j < values.length; j++) {
            expect(
              values[i] == values[j],
              isFalse,
              reason: '${names[i]} must not equal ${names[j]}',
            );
          }
        }
      });
    });

    group('field-bearing action equality is preserved', () {
      test('CharacterAction compares by value', () {
        expect(
          KeyboardAction.character('a'),
          equals(KeyboardAction.character('a')),
        );
        expect(
          KeyboardAction.character('a').hashCode,
          equals(KeyboardAction.character('a').hashCode),
        );
        expect(
          KeyboardAction.character('a'),
          isNot(equals(KeyboardAction.character('b'))),
        );
      });

      test('LayerToAction and LayerMomentaryAction compare by layer name', () {
        expect(
          KeyboardAction.layerTo('x'),
          equals(KeyboardAction.layerTo('x')),
        );
        expect(
          KeyboardAction.layerTo('x').hashCode,
          equals(KeyboardAction.layerTo('x').hashCode),
        );
        expect(
          KeyboardAction.layerTo('x'),
          isNot(equals(KeyboardAction.layerTo('y'))),
        );
        expect(
          KeyboardAction.layerTo('x'),
          isNot(equals(KeyboardAction.layerMomentary('x'))),
        );

        expect(
          KeyboardAction.layerMomentary('x'),
          equals(KeyboardAction.layerMomentary('x')),
        );
        expect(
          KeyboardAction.layerMomentary('x'),
          isNot(equals(KeyboardAction.layerMomentary('y'))),
        );
      });

      test('ModifierAction compares by modifier type', () {
        expect(
          KeyboardAction.modifier(ModifierType.ctrl),
          equals(KeyboardAction.modifier(ModifierType.ctrl)),
        );
        expect(
          KeyboardAction.modifier(ModifierType.ctrl).hashCode,
          equals(KeyboardAction.modifier(ModifierType.ctrl).hashCode),
        );
        expect(
          KeyboardAction.modifier(ModifierType.ctrl),
          isNot(equals(KeyboardAction.modifier(ModifierType.alt))),
        );
      });

      test('NamedCustomAction keeps its deep data equality', () {
        expect(
          KeyboardAction.custom('copy'),
          isA<NamedCustomAction>().having((a) => a.id, 'id', 'copy'),
        );
        expect(KeyboardAction.custom('copy'), isA<CustomAction>());
        final a = KeyboardAction.custom(
          'copy',
          data: {
            'k': 1,
            'nested': [1, 2],
          },
        );
        final b = KeyboardAction.custom(
          'copy',
          data: {
            'k': 1,
            'nested': [1, 2],
          },
        );
        final c = KeyboardAction.custom(
          'copy',
          data: {
            'k': 2,
            'nested': [1, 2],
          },
        );

        expect(a, equals(b));
        expect(a.hashCode, equals(b.hashCode));
        expect(a, isNot(equals(c)));
        expect(KeyboardAction.custom('copy'), isNot(equals(a)));
      });

      test('a CustomAction subclass carries its own presentation', () {
        const action = _ToggleTorchAction();
        expect(action, isA<CustomAction>());
        expect(action.semanticLabel, 'Torch');
        expect(action.label, isNull);
        expect(action.defaultLabel, 'Torch');
        expect(action.defaultSemanticLabel, 'Torch');
        expect(action.isRepeatable, isFalse);
        expect(action.isDeviceAction, isFalse);
        expect(action.icon, isNull);
        expect(action, equals(const _ToggleTorchAction()));
      });

      test('a NamedCustomAction presents its id', () {
        const action = KeyboardAction.custom('copy');
        expect(action.defaultLabel, 'copy');
        expect(action.defaultSemanticLabel, 'copy');
        expect((action as NamedCustomAction).label, 'copy');
        expect(action.semanticLabel, 'copy');
      });

      test('MacroAction compares by value', () {
        expect(KeyboardAction.macro('ab'), equals(KeyboardAction.macro('ab')));
        expect(
          KeyboardAction.macro('ab').hashCode,
          equals(KeyboardAction.macro('ab').hashCode),
        );
        expect(
          KeyboardAction.macro('ab'),
          isNot(equals(KeyboardAction.macro('cd'))),
        );
      });

      test('stateless actions are unequal to field-bearing actions', () {
        expect(
          KeyboardAction.shift(),
          isNot(equals(KeyboardAction.character('⇧'))),
        );
      });
    });
  });
}
