import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';

KeyBinding keyAt(Keymap keymap, String slot) =>
    keymap.layer(keymap.defaultLayerName)!.bindings[slot]!;

List<String?> alternateLabels(KeyBinding key) => [
  for (final alternate in key.alternates) alternate.label,
];

/// A three-row letters keymap with the given punctuation in the bottom
/// action row.
Keymap lettersWith({required KeyBinding comma, required KeyBinding period}) =>
    LetterKeymap.fromStrings(
      name: 'Custom',
      rows: const ['qwertyuiop', 'asdfghjkl', 'zxcvbnm'],
      comma: comma,
      period: period,
    ).build();

/// An AZERTY letters keymap: a language with its own letters but the US
/// punctuation slots beside the spacebar.
final Keymap azerty = LetterKeymap.fromStrings(
  name: 'French (AZERTY)',
  rows: const ['azertyuiop', 'qsdfghjklm', "wxcvbn'"],
).build();

void main() {
  group('EmailKeymap', () {
    test('standard is the US keymap with @ and domain endings', () {
      expect(EmailKeymap.standard.name, 'Email (US)');
      expect(
        (keyAt(EmailKeymap.standard, 'auto:3:1').action as CharacterAction)
            .character,
        '@',
      );
      expect(
        alternateLabels(keyAt(EmailKeymap.standard, 'auto:3:3')),
        contains('.com'),
      );
      expect(EmailKeymap.standard.validate, returnsNormally);
    });

    test('from matches the AZERTY punctuation slots', () {
      final french = EmailKeymap.from(azerty);
      final comma = keyAt(french, 'auto:3:1');
      final period = keyAt(french, 'auto:3:3');
      expect((comma.action as CharacterAction).character, '@');
      expect(alternateLabels(comma), contains('#'));
      expect(alternateLabels(period), containsAll(['.com', '.org', '.co.uk']));
      expect(
        (period.action as CharacterAction).character,
        '.',
        reason: 'the period itself still types a dot',
      );
      // The letters are untouched.
      expect(
        (keyAt(french, 'auto:0:0').action as CharacterAction).character,
        'a',
      );
    });

    test('from matches custom punctuation by slot, not by character', () {
      final base = lettersWith(
        comma: KeyBinding.character('،', label: '،'),
        period: KeyBinding.character('۔', label: '۔'),
      );
      final email = EmailKeymap.from(base);
      expect(
        (keyAt(email, 'auto:3:1').action as CharacterAction).character,
        '@',
      );
      expect(alternateLabels(keyAt(email, 'auto:3:3')), contains('.com'));
      expect(
        email
            .layer('default')!
            .bindings
            .values
            .any(
              (key) =>
                  key.action is CharacterAction &&
                  (key.action as CharacterAction).character == '،',
            ),
        isFalse,
      );
    });

    test('only the default layer changes', () {
      final base = azerty;
      final email = EmailKeymap.from(base);
      for (final layer in base.layers) {
        if (layer.name == base.defaultLayerName) continue;
        expect(email.layer(layer.name)!.bindings, layer.bindings);
      }
    });

    test('falls back to literal punctuation without a spacebar', () {
      final base = Keymap(
        name: 'No space',
        defaultLayerName: 'default',
        layers: [
          KeyboardLayer.rows('default', [
            [KeyBinding.character(','), KeyBinding.character('.')],
          ]),
        ],
      );
      final email = EmailKeymap.from(base);
      expect(
        (keyAt(email, 'auto:0:0').action as CharacterAction).character,
        '@',
      );
      expect(alternateLabels(keyAt(email, 'auto:0:1')), contains('.com'));
    });
  });

  group('UrlKeymap', () {
    test('standard is the US keymap with / and domain endings', () {
      expect(UrlKeymap.standard.name, 'URL (US)');
      expect(
        (keyAt(UrlKeymap.standard, 'auto:3:1').action as CharacterAction)
            .character,
        '/',
      );
      expect(
        alternateLabels(keyAt(UrlKeymap.standard, 'auto:3:3')),
        contains('.com'),
      );
      expect(UrlKeymap.standard.validate, returnsNormally);
    });

    test('from matches the AZERTY punctuation slots', () {
      final url = UrlKeymap.from(azerty);
      expect((keyAt(url, 'auto:3:1').action as CharacterAction).character, '/');
      expect(alternateLabels(keyAt(url, 'auto:3:1')), contains(','));
      expect(alternateLabels(keyAt(url, 'auto:3:3')), contains('.com'));
    });

    test('from matches custom punctuation by slot', () {
      final base = lettersWith(
        comma: KeyBinding.character('،', label: '،'),
        period: KeyBinding.character('۔', label: '۔'),
      );
      final url = UrlKeymap.from(base);
      expect((keyAt(url, 'auto:3:1').action as CharacterAction).character, '/');
      expect(alternateLabels(keyAt(url, 'auto:3:3')), contains('.com'));
    });
  });

  group('PasswordKeymap', () {
    test('standard keeps the number row and the < > shifted punctuation', () {
      expect(PasswordKeymap.standard.name, 'Password (US)');
      final rows =
          PasswordKeymap.standard
                  .layoutFor(PasswordKeymap.standard.defaultLayerName)!
                  .root
              as ColumnNode;
      expect(rows.children, hasLength(5));
      expect(PasswordKeymap.standard.validate, returnsNormally);
    });

    test('from adds the number row to a keymap without one', () {
      final password = PasswordKeymap.from(azerty);
      final rows =
          (password.layoutFor(password.defaultLayerName)!.root as ColumnNode)
              .children;
      expect(rows, hasLength(5));
      final first = keyAt(password, 'password.number:0');
      expect(first.action, const KeyboardAction.character('1'));
      expect(first.shiftedAction, const KeyboardAction.character('!'));
      expect(password.validate, returnsNormally);
    });

    test('from keeps a number row the base already has', () {
      final password = PasswordKeymap.from(PasswordKeymap.standard);
      final rows =
          (password.layoutFor(password.defaultLayerName)!.root as ColumnNode)
              .children;
      expect(rows, hasLength(5));
    });

    test('from matches the AZERTY punctuation slots', () {
      final password = PasswordKeymap.from(azerty);
      final comma = keyAt(password, 'auto:3:1');
      final period = keyAt(password, 'auto:3:3');
      expect(comma.shiftedAction, const KeyboardAction.character('<'));
      expect(period.shiftedAction, const KeyboardAction.character('>'));
      expect(alternateLabels(comma).first, '<');
      expect(alternateLabels(period), containsAll(['>', '…']));
      // The language's own punctuation still types unshifted.
      expect(
        comma.action,
        azerty.layer('default')!.bindings['auto:3:1']!.action,
      );
    });

    test('from keeps custom punctuation and adds the US shifted symbols', () {
      final base = lettersWith(
        comma: KeyBinding.character('،', label: '،'),
        period: KeyBinding.character('۔', label: '۔'),
      );
      final password = PasswordKeymap.from(base);
      final comma = keyAt(password, 'auto:3:1');
      expect(comma.action, const KeyboardAction.character('،'));
      expect(comma.shiftedAction, const KeyboardAction.character('<'));
      expect(
        keyAt(password, 'auto:3:3').shiftedAction,
        const KeyboardAction.character('>'),
      );
    });

    test('the US punctuation matches the standard keymap', () {
      final derived = PasswordKeymap.from(UsEnKeymap.standard);
      final standard = PasswordKeymap.standard;
      KeyBinding shifted(String keymapName, Keymap keymap, String character) =>
          keymap
              .layer(keymap.defaultLayerName)!
              .bindings
              .values
              .firstWhere(
                (key) =>
                    key.shiftedAction == KeyboardAction.character(character),
                orElse: () => throw StateError(
                  '$keymapName has no key shifted to $character',
                ),
              );
      expect(
        shifted('derived', derived, '<'),
        shifted('standard', standard, '<'),
      );
      expect(
        shifted('derived', derived, '>'),
        shifted('standard', standard, '>'),
      );
    });
  });
}
