import 'package:flutter/services.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  KeymapFieldKind kindOf(
    TextInputType type, {
    bool obscureText = false,
    List<String> hints = const [],
  }) => KeymapRequest(
    configuration: TextInputConfiguration(
      inputType: type,
      obscureText: obscureText,
      autofillConfiguration: hints.isEmpty
          ? AutofillConfiguration.disabled
          : AutofillConfiguration(
              uniqueIdentifier: 'field',
              autofillHints: hints,
              currentEditingValue: TextEditingValue.empty,
            ),
    ),
    language: KeyboardLanguage.usEnglish,
  ).kind;

  test('the kind follows the input type', () {
    expect(kindOf(TextInputType.text), KeymapFieldKind.text);
    expect(kindOf(TextInputType.multiline), KeymapFieldKind.text);
    expect(kindOf(TextInputType.name), KeymapFieldKind.text);
    expect(kindOf(TextInputType.streetAddress), KeymapFieldKind.text);
    expect(kindOf(TextInputType.emailAddress), KeymapFieldKind.email);
    expect(kindOf(TextInputType.twitter), KeymapFieldKind.email);
    expect(kindOf(TextInputType.url), KeymapFieldKind.url);
    expect(kindOf(TextInputType.webSearch), KeymapFieldKind.webSearch);
    expect(kindOf(TextInputType.phone), KeymapFieldKind.phone);
    expect(kindOf(TextInputType.datetime), KeymapFieldKind.dateTime);
    expect(kindOf(TextInputType.number), KeymapFieldKind.number);
    expect(
      kindOf(const TextInputType.numberWithOptions(signed: true)),
      KeymapFieldKind.signed,
    );
    expect(
      kindOf(
        const TextInputType.numberWithOptions(signed: true, decimal: true),
      ),
      KeymapFieldKind.decimal,
    );
  });

  test('passwords and codes win over the input type', () {
    expect(
      kindOf(TextInputType.text, obscureText: true),
      KeymapFieldKind.password,
    );
    expect(kindOf(TextInputType.visiblePassword), KeymapFieldKind.password);
    expect(
      kindOf(TextInputType.emailAddress, hints: [AutofillHints.newPassword]),
      KeymapFieldKind.password,
    );
    expect(
      kindOf(TextInputType.number, obscureText: true),
      KeymapFieldKind.code,
    );
    expect(
      kindOf(TextInputType.number, hints: [AutofillHints.oneTimeCode]),
      KeymapFieldKind.code,
    );
  });

  test('requests compare by value', () {
    final request = KeymapRequest(
      configuration: const TextInputConfiguration(),
      language: KeyboardLanguage.usEnglish,
    );
    expect(
      request,
      KeymapRequest(
        configuration: const TextInputConfiguration(),
        language: KeyboardLanguage.usEnglish,
      ),
    );
    expect(
      request,
      isNot(
        KeymapRequest(
          configuration: const TextInputConfiguration(),
          language: KeyboardLanguage.usEnglish,
          isFieldPrivate: true,
        ),
      ),
    );
    expect(request.toString(), contains('text'));
  });
}
