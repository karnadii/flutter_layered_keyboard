import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../models/keyboard_language.dart';

/// Which keyboard a field asks for, read from its [TextInputConfiguration].
///
/// A minor release may add values: end a `switch` with a default case.
enum KeymapFieldKind {
  /// Ordinary text, names, addresses and multiline fields.
  text,

  /// An email address or a social handle.
  email,

  /// A URL.
  url,

  /// A web search, which may be words or an address.
  webSearch,

  /// A password that is not numeric, hidden or shown.
  password,

  /// A numeric password or a one-time code: digits only.
  code,

  /// A plain unsigned number.
  number,

  /// A number with a decimal separator, signed or not.
  decimal,

  /// A signed whole number.
  signed,

  /// A phone number.
  phone,

  /// A date, a time or both.
  dateTime,
}

/// What a `KeymapResolver` chooses a field's keymap from.
///
/// A resolver usually looks at [kind] and leaves the other kinds to
/// `LayeredKeyboardInput.standard`:
///
/// ```dart
/// LayeredKeyboardInput(
///   resolveKeymap: (request) => request.kind == KeymapFieldKind.text
///       ? myLetters
///       : LayeredKeyboardInput.standard(request),
///   child: child,
/// )
/// ```
@immutable
final class KeymapRequest {
  /// Asks for the keymap of a field with [configuration] in [language].
  const KeymapRequest({
    required this.configuration,
    required this.language,
    this.isFieldPrivate = false,
  });

  /// The input type, action, autofill hints and so on of the field.
  ///
  /// A password field keeps [TextInputConfiguration.obscureText] true while
  /// its text is shown, so its keymap doesn't change then.
  final TextInputConfiguration configuration;

  /// The effective typing language of the field: its options' language, else
  /// the input's, else the device locale's match, else
  /// [KeyboardLanguage.usEnglish].
  final KeyboardLanguage language;

  /// Whether the field is private: its options say so, or it hides its text
  /// or forbids learning from it.
  ///
  /// It is `LayeredKeyboardController.isFieldPrivate`, so the user's own
  /// private mode is not counted.
  final bool isFieldPrivate;

  /// Which keyboard the field asks for.
  KeymapFieldKind get kind {
    final type = configuration.inputType;
    final index = type.index;
    final hints = configuration.autofillConfiguration.autofillHints;
    final isNumber = index == TextInputType.number.index;

    if (configuration.obscureText ||
        index == TextInputType.visiblePassword.index ||
        hints.contains(AutofillHints.password) ||
        hints.contains(AutofillHints.newPassword)) {
      return isNumber ? KeymapFieldKind.code : KeymapFieldKind.password;
    }
    if (isNumber) {
      if (type.decimal == true) return KeymapFieldKind.decimal;
      if (type.signed == true) return KeymapFieldKind.signed;
      // The email code hint is matched as its literal string because
      // `AutofillHints.emailOTPCode` needs Flutter 3.50, and hints arrive as
      // that string on every version.
      return hints.contains(AutofillHints.oneTimeCode) ||
              hints.contains('emailOTPCode')
          ? KeymapFieldKind.code
          : KeymapFieldKind.number;
    }
    if (index == TextInputType.phone.index) return KeymapFieldKind.phone;
    if (index == TextInputType.datetime.index) return KeymapFieldKind.dateTime;
    if (index == TextInputType.emailAddress.index ||
        index == TextInputType.twitter.index) {
      return KeymapFieldKind.email;
    }
    if (index == TextInputType.url.index) return KeymapFieldKind.url;
    if (index == TextInputType.webSearch.index) {
      return KeymapFieldKind.webSearch;
    }
    return KeymapFieldKind.text;
  }

  @override
  bool operator ==(Object other) =>
      other is KeymapRequest &&
      other.configuration == configuration &&
      other.language == language &&
      other.isFieldPrivate == isFieldPrivate;

  @override
  int get hashCode => Object.hash(configuration, language, isFieldPrivate);

  @override
  String toString() =>
      'KeymapRequest(kind: ${kind.name}, language: ${language.id}, '
      'isFieldPrivate: $isFieldPrivate)';
}
