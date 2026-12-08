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
      expect(
        resolver(configuration(inputType: TextInputType.number)),
        DigitPadKeymap.defaultKeymap,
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
      expect(
        resolver(
          configuration(
            inputType: const TextInputType.numberWithOptions(password: true),
          ),
        ),
        DigitPadKeymap.defaultKeymap,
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
            hints: [AutofillHints.emailOTPCode],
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
