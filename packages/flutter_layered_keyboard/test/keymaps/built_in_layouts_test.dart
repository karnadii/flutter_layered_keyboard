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

  group('default layout policy', () {
    test('ordinary types use the letters keymap', () {
      for (final type in [
        TextInputType.text,
        TextInputType.multiline,
        TextInputType.name,
        TextInputType.streetAddress,
        TextInputType.none,
      ]) {
        expect(
          resolver(configuration(inputType: type)),
          UsEnKeymap.defaultKeymap,
        );
      }
    });

    test('a resolver slot can give ordinary fields a number row', () {
      final withNumberRow = UsEnKeymap.withNumberRow();
      final resolver = DefaultKeymapResolver(text: withNumberRow);

      expect(resolver(configuration()), same(withNumberRow));
      // Other field kinds keep their built-in keymaps.
      expect(
        resolver(configuration(inputType: TextInputType.emailAddress)),
        EmailKeymap.defaultKeymap,
      );
    });

    test('email, social and web fields get field-aware keymaps', () {
      expect(
        resolver(configuration(inputType: TextInputType.emailAddress)),
        EmailKeymap.defaultKeymap,
      );
      expect(
        resolver(configuration(inputType: TextInputType.twitter)),
        EmailKeymap.defaultKeymap,
      );
      for (final type in [TextInputType.url, TextInputType.webSearch]) {
        expect(
          resolver(configuration(inputType: type)),
          UrlKeymap.defaultKeymap,
        );
      }
    });

    test('number flags choose the pad, decimal or signed layout', () {
      // A plain unsigned number gets the full number pad, as AOSP and
      // Gboard show; the digit pad is for codes and numeric passwords.
      expect(
        resolver(configuration(inputType: TextInputType.number)),
        NumericKeymap.decimalKeymap,
      );
      expect(
        resolver(
          configuration(
            inputType: const TextInputType.numberWithOptions(
              signed: true,
              decimal: true,
            ),
          ),
        ),
        NumericKeymap.decimalKeymap,
      );
      expect(
        resolver(
          configuration(
            inputType: const TextInputType.numberWithOptions(decimal: true),
          ),
        ),
        NumericKeymap.decimalKeymap,
      );
      expect(
        resolver(
          configuration(
            inputType: const TextInputType.numberWithOptions(signed: true),
          ),
        ),
        NumericKeymap.signedKeymap,
      );
    });

    test('phone and datetime get their own pads', () {
      expect(
        resolver(configuration(inputType: TextInputType.phone)),
        PhoneKeymap.defaultKeymap,
      );
      expect(
        resolver(configuration(inputType: TextInputType.datetime)),
        DateTimeKeymap.defaultKeymap,
      );
    });

    test('password signals keep a stable keymap', () {
      expect(
        resolver(configuration(obscureText: true)),
        PasswordKeymap.defaultKeymap,
      );
      expect(
        resolver(configuration(inputType: TextInputType.visiblePassword)),
        PasswordKeymap.defaultKeymap,
      );
      expect(
        resolver(configuration(hints: [AutofillHints.password])),
        PasswordKeymap.defaultKeymap,
      );
      expect(
        resolver(configuration(hints: [AutofillHints.newPassword])),
        PasswordKeymap.defaultKeymap,
      );
      expect(
        resolver(
          configuration(inputType: TextInputType.number, obscureText: true),
        ),
        DigitPadKeymap.defaultKeymap,
      );
    });

    test('one-time-code hints only affect numeric fields', () {
      expect(
        resolver(
          configuration(
            inputType: TextInputType.number,
            hints: [AutofillHints.oneTimeCode],
          ),
        ),
        DigitPadKeymap.defaultKeymap,
      );
      expect(
        resolver(
          configuration(
            inputType: TextInputType.text,
            hints: [AutofillHints.oneTimeCode],
          ),
        ),
        UsEnKeymap.defaultKeymap,
      );
      expect(
        resolver(
          configuration(
            inputType: TextInputType.text,
            // Literal on purpose: AutofillHints.emailOTPCode needs
            // Flutter 3.50; hints arrive as this string everywhere.
            hints: ['emailOTPCode'],
          ),
        ),
        UsEnKeymap.defaultKeymap,
      );
    });

    test('a repeated resolve returns the same instance', () {
      final config = configuration(inputType: TextInputType.emailAddress);
      expect(identical(resolver(config), resolver(config)), isTrue);
    });

    test('slots can be replaced', () {
      final replaced = DefaultKeymapResolver(text: PhoneKeymap.defaultKeymap);
      expect(
        replaced(configuration(inputType: TextInputType.text)),
        PhoneKeymap.defaultKeymap,
      );
      // A set digit-pad slot still wins for plain unsigned numbers.
      final plainNumeric = DefaultKeymapResolver(
        digitPad: PhoneKeymap.defaultKeymap,
      );
      expect(
        plainNumeric(configuration(inputType: TextInputType.number)),
        PhoneKeymap.defaultKeymap,
      );
    });
  });

  group('built-in keymaps', () {
    final keymaps = <String, KeyboardKeymap>{
      'letters': UsEnKeymap.defaultKeymap,
      'email': EmailKeymap.defaultKeymap,
      'url': UrlKeymap.defaultKeymap,
      'password': PasswordKeymap.defaultKeymap,
      'digit pad': DigitPadKeymap.defaultKeymap,
      'phone': PhoneKeymap.defaultKeymap,
      'date time': DateTimeKeymap.defaultKeymap,
      'decimal': NumericKeymap.decimalKeymap,
      'signed': NumericKeymap.signedKeymap,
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
          for (final layer in keymap.layers.values) {
            final keys = layer.bindings.values.toList();
            for (final key in keys) {
              final action = key.action;
              if (action is LayerToAction) {
                expect(
                  keymap.layers.containsKey(action.layerName),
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
        for (final layer in entry.value.layers.values) {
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
      final numbers = UsEnKeymap.defaultKeymap.layers['numbers']!;
      KeyBinding byId(String id) => numbers.bindings[KeyId(id)]!;
      // Strip punctuation is action-toned, like the operator strip.
      expect(byId('numbers.bottom:=').effectiveRole, KeyRole.action);
      expect(byId('numbers.bottom:.').effectiveRole, KeyRole.action);
      expect(byId('numbers.comma').effectiveRole, KeyRole.action);
      // The big digit stays character-toned; the main layer key is a
      // pill, the secondary one action-toned and square.
      expect(byId('numbers.0').effectiveRole, KeyRole.character);
      expect(byId('numbers.symbols').effectiveRole, KeyRole.action);
      expect(byId('numbers.abc').effectiveRole, KeyRole.layer);
    });

    test('email and URL offer the same domain endings', () {
      List<String> domainsOf(KeyboardKeymap keymap) {
        final period = keymap.layers['default']!.bindings.values.singleWhere(
          (key) => key.label == '.',
        );
        return [
          for (final alternate in period.alternates)
            (alternate.action as CharacterAction).value,
        ];
      }

      final emailDomains = domainsOf(EmailKeymap.defaultKeymap);
      expect(domainsOf(UrlKeymap.defaultKeymap), emailDomains);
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
      final emailAt = EmailKeymap
          .defaultKeymap
          .layers['default']!
          .bindings
          .values
          .singleWhere((key) => key.label == '@');
      expect([
        for (final a in emailAt.alternates) (a.action as CharacterAction).value,
      ], contains('#'));

      final urlSlash = UrlKeymap
          .defaultKeymap
          .layers['default']!
          .bindings
          .values
          .singleWhere((key) => key.label == '/');
      expect([
        for (final a in urlSlash.alternates)
          (a.action as CharacterAction).value,
      ], contains(','));
    });

    test('derived layers keep the letter frame', () {
      for (final keymap in [
        EmailKeymap.defaultKeymap,
        UrlKeymap.defaultKeymap,
        PasswordKeymap.defaultKeymap,
      ]) {
        final layer = keymap.layers[keymap.defaultLayerName]!;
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
