import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../models/keymap.dart';
import '../models/keyboard_language.dart';
import 'date_time_keymap.dart';
import 'digit_pad_keymap.dart';
import 'email_keymap.dart';
import 'numeric_keymap.dart';
import 'password_keymap.dart';
import 'phone_keymap.dart';
import 'url_keymap.dart';
import 'us_en_keymap.dart';

/// Chooses a keymap for a field's [TextInputConfiguration] in a
/// [KeyboardLanguage].
///
/// Each layout kind has a slot that wins over the language's own keymap,
/// which wins over the built-in one. An app with its own letters layout, for
/// example, can keep that layout for ordinary fields while still getting the
/// built-in email, URL and password layouts.
@immutable
final class DefaultKeymapResolver {
  /// Creates a resolver; null slots use the language's keymaps, then the
  /// built-in ones.
  const DefaultKeymapResolver({
    this.text,
    this.email,
    this.url,
    this.password,
    this.digitPad,
    this.numeric,
    this.signed,
    this.phone,
    this.dateTime,
  });

  /// Ordinary text, names, addresses and multiline fields.
  final Keymap? text;

  /// Email addresses and social handles.
  final Keymap? email;

  /// URLs and web search fields.
  ///
  /// A web search in a language whose alphabet has no Latin letters uses that
  /// language's text layout instead, since the URL layout is Latin; this slot
  /// or the language's own URL keymap still wins.
  final Keymap? url;

  /// Obscured and visible password fields that are not numeric.
  final Keymap? password;

  /// Numeric passwords and one-time codes.
  ///
  /// A plain unsigned number uses this pad only when this slot or the
  /// language's digit pad is set; otherwise it uses the [numeric] pad, as
  /// AOSP and Gboard show the full number pad for ordinary numeric fields.
  final Keymap? digitPad;

  /// Decimal numbers, signed decimals (see [call]) and plain unsigned
  /// numbers.
  final Keymap? numeric;

  /// Signed numbers.
  final Keymap? signed;

  /// Phone numbers.
  final Keymap? phone;

  /// Dates and times.
  final Keymap? dateTime;

  Keymap _textFor(KeyboardLanguage language) =>
      text ?? language.resolvedTextKeymap ?? UsEnKeymap.standard;
  Keymap _emailFor(KeyboardLanguage language) =>
      email ?? language.emailKeymap ?? EmailKeymap.standard;
  Keymap _urlFor(KeyboardLanguage language) =>
      url ?? language.urlKeymap ?? UrlKeymap.standard;
  Keymap _passwordFor(KeyboardLanguage language) =>
      password ?? language.passwordKeymap ?? PasswordKeymap.standard;
  Keymap _digitPadFor(KeyboardLanguage language) =>
      digitPad ?? language.digitPadKeymap ?? DigitPadKeymap.standard;
  Keymap _numericFor(KeyboardLanguage language) =>
      numeric ?? language.numericKeymap ?? NumericKeymap.decimal;
  Keymap _signedFor(KeyboardLanguage language) =>
      signed ?? language.signedKeymap ?? NumericKeymap.signed;
  Keymap _phoneFor(KeyboardLanguage language) =>
      phone ?? language.phoneKeymap ?? PhoneKeymap.standard;
  Keymap _dateTimeFor(KeyboardLanguage language) =>
      dateTime ?? language.dateTimeKeymap ?? DateTimeKeymap.standard;

  /// The keymap for [configuration] in [language].
  ///
  /// `TextInputType.none` is handled by `LayeredKeyboardInput`, not here, so
  /// this always returns a keymap. Password state is expected to be latched by
  /// the caller for the lifetime of an input connection.
  Keymap call(TextInputConfiguration configuration, KeyboardLanguage language) {
    final type = configuration.inputType;
    final index = type.index;
    final hints = configuration.autofillConfiguration.autofillHints;

    if (configuration.obscureText ||
        type.index == TextInputType.visiblePassword.index ||
        hints.contains(AutofillHints.password) ||
        hints.contains(AutofillHints.newPassword)) {
      return index == TextInputType.number.index
          ? _digitPadFor(language)
          : _passwordFor(language);
    }

    if (index == TextInputType.number.index) {
      // Signed decimals land here too: the decimal pad carries + held
      // on -, so no sign is lost.
      if (type.decimal == true) return _numericFor(language);
      if (type.signed == true) return _signedFor(language);
      // A code keeps the compact digit pad; an ordinary unsigned number
      // gets the full number pad, whose `-` also carries `+` held. The
      // email code hint is matched as its literal string because
      // `AutofillHints.emailOTPCode` needs Flutter 3.50, and hints arrive
      // as that string on every version.
      if (hints.contains(AutofillHints.oneTimeCode) ||
          hints.contains('emailOTPCode')) {
        return _digitPadFor(language);
      }
      return (digitPad ?? language.digitPadKeymap) != null
          ? _digitPadFor(language)
          : _numericFor(language);
    }
    if (index == TextInputType.phone.index) return _phoneFor(language);
    if (index == TextInputType.datetime.index) return _dateTimeFor(language);
    if (index == TextInputType.emailAddress.index ||
        index == TextInputType.twitter.index) {
      return _emailFor(language);
    }
    if (index == TextInputType.url.index) return _urlFor(language);
    if (index == TextInputType.webSearch.index) {
      // A web search is typing too: a language that cannot type Latin
      // letters has nothing to offer on the URL layout, so its own text
      // layout serves. A host or language URL keymap still wins, and a
      // language that declares no alphabet keeps the URL layout.
      if (url != null) return url!;
      if (language.urlKeymap != null) return language.urlKeymap!;
      final isNonLatin = language.alphabet.isNotEmpty && !_typesLatin(language);
      return isNonLatin ? _textFor(language) : UrlKeymap.standard;
    }
    return _textFor(language);
  }

  /// Whether [language]'s alphabet has a Latin letter.
  static bool _typesLatin(KeyboardLanguage language) =>
      RegExp('[a-z]', caseSensitive: false).hasMatch(language.alphabet);
}
