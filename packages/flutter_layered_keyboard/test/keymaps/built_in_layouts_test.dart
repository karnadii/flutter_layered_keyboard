import 'package:flutter/services.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';

TextInputConfiguration configuration({
  TextInputType inputType = TextInputType.text,
  bool obscureText = false,
  List<String> hints = const [],
}) => TextInputConfiguration(
  inputType: inputType,
  obscureText: obscureText,
  autofillConfiguration: AutofillConfiguration(
    uniqueIdentifier: 'field',
    autofillHints: hints,
    currentEditingValue: TextEditingValue.empty,
  ),
);

void main() {
  const resolver = DefaultKeymapResolver();
  // A language with no keymaps of its own, so the built-ins show through.
  const language = KeyboardLanguage(id: 'test', name: 'Test');

  Keymap resolve(TextInputConfiguration configuration) =>
      resolver(KeymapRequest(configuration: configuration, language: language));

  group('default layout policy', () {
    test('ordinary types use the letters keymap', () {
      for (final type in [
        TextInputType.text,
        TextInputType.multiline,
        TextInputType.name,
        TextInputType.streetAddress,
        TextInputType.none,
      ]) {
        expect(resolve(configuration(inputType: type)), UsEnKeymap.standard);
      }
    });

    test('a resolver slot can give ordinary fields a number row', () {
      final withNumberRow = UsEnKeymap.build(hasNumberRow: true);
      final slotted = DefaultKeymapResolver(text: withNumberRow);

      expect(
        slotted(
          KeymapRequest(
            configuration: configuration(),
            language: KeyboardLanguage.usEnglish,
          ),
        ),
        same(withNumberRow),
      );
      // Other field kinds keep their built-in keymaps.
      expect(
        slotted(
          KeymapRequest(
            configuration: configuration(inputType: TextInputType.emailAddress),
            language: KeyboardLanguage.usEnglish,
          ),
        ),
        EmailKeymap.standard,
      );
    });

    test('email, social and web fields get field-aware keymaps', () {
      expect(
        resolve(configuration(inputType: TextInputType.emailAddress)),
        EmailKeymap.standard,
      );
      expect(
        resolve(configuration(inputType: TextInputType.twitter)),
        EmailKeymap.standard,
      );
      for (final type in [TextInputType.url, TextInputType.webSearch]) {
        expect(resolve(configuration(inputType: type)), UrlKeymap.standard);
      }
    });

    test('number flags choose the pad, decimal or signed layout', () {
      // A plain unsigned number gets the full number pad, as AOSP and
      // Gboard show; the digit pad is for codes and numeric passwords.
      expect(
        resolve(configuration(inputType: TextInputType.number)),
        NumericKeymap.decimal,
      );
      expect(
        resolve(
          configuration(
            inputType: const TextInputType.numberWithOptions(
              signed: true,
              decimal: true,
            ),
          ),
        ),
        NumericKeymap.decimal,
      );
      expect(
        resolve(
          configuration(
            inputType: const TextInputType.numberWithOptions(decimal: true),
          ),
        ),
        NumericKeymap.decimal,
      );
      expect(
        resolve(
          configuration(
            inputType: const TextInputType.numberWithOptions(signed: true),
          ),
        ),
        NumericKeymap.signed,
      );
    });

    test('phone and datetime get their own pads', () {
      expect(
        resolve(configuration(inputType: TextInputType.phone)),
        PhoneKeymap.standard,
      );
      expect(
        resolve(configuration(inputType: TextInputType.datetime)),
        DateTimeKeymap.standard,
      );
    });

    test('password signals keep a stable keymap', () {
      expect(
        resolve(configuration(obscureText: true)),
        PasswordKeymap.standard,
      );
      expect(
        resolve(configuration(inputType: TextInputType.visiblePassword)),
        PasswordKeymap.standard,
      );
      expect(
        resolve(configuration(hints: [AutofillHints.password])),
        PasswordKeymap.standard,
      );
      expect(
        resolve(configuration(hints: [AutofillHints.newPassword])),
        PasswordKeymap.standard,
      );
      expect(
        resolve(
          configuration(inputType: TextInputType.number, obscureText: true),
        ),
        DigitPadKeymap.standard,
      );
    });

    test('one-time-code hints only affect numeric fields', () {
      expect(
        resolve(
          configuration(
            inputType: TextInputType.number,
            hints: [AutofillHints.oneTimeCode],
          ),
        ),
        DigitPadKeymap.standard,
      );
      expect(
        resolve(
          configuration(
            inputType: TextInputType.text,
            hints: [AutofillHints.oneTimeCode],
          ),
        ),
        UsEnKeymap.standard,
      );
      expect(
        resolve(
          configuration(
            inputType: TextInputType.text,
            // Literal on purpose: AutofillHints.emailOTPCode needs
            // Flutter 3.50; hints arrive as this string everywhere.
            hints: ['emailOTPCode'],
          ),
        ),
        UsEnKeymap.standard,
      );
    });

    test('a repeated resolve returns the same instance', () {
      final config = configuration(inputType: TextInputType.emailAddress);
      expect(identical(resolve(config), resolve(config)), isTrue);
    });

    test('slots can be replaced', () {
      final replaced = DefaultKeymapResolver(text: PhoneKeymap.standard);
      expect(
        replaced(
          KeymapRequest(
            configuration: configuration(inputType: TextInputType.text),
            language: KeyboardLanguage.usEnglish,
          ),
        ),
        PhoneKeymap.standard,
      );
      // A set digit-pad slot still wins for plain unsigned numbers.
      final plainNumeric = DefaultKeymapResolver(
        digitPad: PhoneKeymap.standard,
      );
      expect(
        plainNumeric(
          KeymapRequest(
            configuration: configuration(inputType: TextInputType.number),
            language: KeyboardLanguage.usEnglish,
          ),
        ),
        PhoneKeymap.standard,
      );
    });
  });

  group('built-in keymaps', () {
    final keymaps = <String, Keymap>{
      'letters': UsEnKeymap.standard,
      'email': EmailKeymap.standard,
      'url': UrlKeymap.standard,
      'password': PasswordKeymap.standard,
      'digit pad': DigitPadKeymap.standard,
      'phone': PhoneKeymap.standard,
      'date time': DateTimeKeymap.standard,
      'decimal': NumericKeymap.decimal,
      'signed': NumericKeymap.signed,
    };

    test('names are unique', () {
      expect(
        keymaps.values.map((k) => k.name).toSet(),
        hasLength(keymaps.length),
      );
    });

    test(
      'every layer switch points to a layer of the same keymap and can go back',
      () {
        for (final entry in keymaps.entries) {
          final keymap = entry.value;
          for (final layer in keymap.layers) {
            final keys = layer.bindings.values.toList();
            for (final key in keys) {
              final action = key.action;
              if (action is LayerToAction) {
                expect(
                  keymap.layer(action.layerName) != null,
                  isTrue,
                  reason: '${entry.key}: ${layer.name} -> ${action.layerName}',
                );
              }
            }
            final canReturn = keys.any(
              (key) =>
                  key.action is LayerToAction &&
                  (key.action as LayerToAction).layerName ==
                      keymap.defaultLayerName,
            );
            if (layer.name != keymap.defaultLayerName && keys.isNotEmpty) {
              expect(
                canReturn,
                isTrue,
                reason: '${entry.key}: ${layer.name} has no way back',
              );
            }
          }
        }
      },
    );

    test('layer keys are action-toned and Enter carries primary', () {
      for (final entry in keymaps.entries) {
        for (final layer in entry.value.layers) {
          for (final key in layer.bindings.values) {
            if (key.action is LayerToAction) {
              // Main layer keys are layer-toned; secondary ones are
              // action-toned and square. Both take the action color.
              expect(
                key.effectiveRole,
                isIn([KeyRole.layer, KeyRole.action]),
                reason: '${entry.key}.${layer.name} "${key.label}"',
              );
            }
            if (key.action is EnterAction) {
              expect(
                key.effectiveRole,
                KeyRole.primary,
                reason: '${entry.key}.${layer.name} "${key.label}"',
              );
            }
          }
        }
      }
    });

    test('the numbers bottom strip shares one tone per category', () {
      final numbers = UsEnKeymap.standard.layer('numbers')!;
      KeyBinding byId(String id) => numbers.bindings[id]!;
      // Strip punctuation is action-toned, like the operator strip.
      expect(byId('numbers.bottom:=').effectiveRole, KeyRole.action);
      expect(byId('numbers.bottom:.').effectiveRole, KeyRole.action);
      expect(byId('numbers.comma').effectiveRole, KeyRole.action);
      // The big digit stays character-toned; the main layer key is a layer
      // key, the secondary one action-toned.
      expect(byId('numbers.0').effectiveRole, KeyRole.character);
      expect(byId('numbers.symbols').effectiveRole, KeyRole.action);
      expect(byId('numbers.abc').effectiveRole, KeyRole.layer);
    });

    test('email and URL offer the same domain endings', () {
      List<String> domainsOf(Keymap keymap) {
        final period = keymap
            .layer('default')!
            .bindings
            .values
            .singleWhere((key) => key.label == '.');
        return [
          for (final alternate in period.alternates)
            (alternate.action as CharacterAction).character,
        ];
      }

      final emailDomains = domainsOf(EmailKeymap.standard);
      expect(domainsOf(UrlKeymap.standard), emailDomains);
      expect(
        emailDomains,
        containsAll([
          '.com',
          '.org',
          '.net',
          '.io',
          '.gov',
          '.edu',
          '.co',
          '.co.uk',
        ]),
      );
    });

    test('field punctuation is held on the replaced keys', () {
      final emailAt = EmailKeymap.standard
          .layer('default')!
          .bindings
          .values
          .singleWhere((key) => key.label == '@');
      expect([
        for (final a in emailAt.alternates)
          (a.action as CharacterAction).character,
      ], contains('#'));

      final urlSlash = UrlKeymap.standard
          .layer('default')!
          .bindings
          .values
          .singleWhere((key) => key.label == '/');
      expect([
        for (final a in urlSlash.alternates)
          (a.action as CharacterAction).character,
      ], contains(','));
    });

    test('derived layers keep the letter frame', () {
      for (final keymap in [
        EmailKeymap.standard,
        UrlKeymap.standard,
        PasswordKeymap.standard,
      ]) {
        final layer = keymap.layer(keymap.defaultLayerName)!;
        final rows = keymap.layoutFor(layer.layoutId)!.root as ColumnNode;
        final lastRow = (rows.children.last.node as RowNode).children;
        expect(lastRow.length, 5);
        final keys = layer.bindings.values.toList();
        expect(
          keys.any((key) => key.action is ShiftAction),
          isTrue,
          reason: '${keymap.name} has no Shift',
        );
        expect(
          keys.any((key) => key.action is EnterAction),
          isTrue,
          reason: '${keymap.name} has no Enter',
        );
      }
    });
  });
}
