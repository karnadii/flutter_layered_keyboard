import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show WidgetsBinding;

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

/// Chooses a built-in keymap from a field's [TextInputConfiguration].
///
/// Each slot can be replaced. An app with its own letters layout, for example,
/// can keep that layout for ordinary fields while still getting the built-in
/// email, URL and password layouts.
@immutable
class DefaultKeymapResolver {
  /// Creates a resolver; null slots use the built-in keymaps.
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
    this.language,
    this.languages,
    this.useSystemLanguage = false,
    this.fallbackLanguageId,
  });

  /// The language ordinary text fields are typed in, when the host
  /// offers more than one.
  ///
  /// Its letters keymap ([KeyboardLanguage.textKeymap]) is used for
  /// ordinary text fields when [text] is not set. Email, URL,
  /// password and numeric fields keep their own layouts either way:
  /// addresses and passwords are typed in Latin on every keyboard.
  final KeyboardLanguage? language;

  /// The languages automatic selection picks from, when
  /// [useSystemLanguage] is on. Ignored otherwise.
  final KeyboardLanguageRegistry? languages;

  /// Whether ordinary fields follow the system locale's language
  /// (from [languages]) until the host picks one itself.
  ///
  /// The locale is read when a field connects, so a system language
  /// change applies to the next field. An explicit [language] always
  /// wins over the system language.
  final bool useSystemLanguage;

  /// Language id system selection falls back to when the system
  /// locale has no registered match, ahead of `'en'`.
  final String? fallbackLanguageId;

  /// The language slots consult: the explicit [language], else the
  /// system locale's match in [languages] when
  /// [useSystemLanguage] is on.
  KeyboardLanguage? get _resolvedLanguage {
    if (language != null) return language;
    if (!useSystemLanguage) return null;
    final registry = languages;
    if (registry == null) return null;
    final locale = WidgetsBinding.instance.platformDispatcher.locale;
    final fallbackId = fallbackLanguageId;
    if (fallbackId == null) return registry.resolve([locale]);
    return registry.match([locale]) ??
        registry.byId(fallbackId) ??
        registry.fallback;
  }

  /// Ordinary text, names, addresses and multiline fields.
  final Keymap? text;

  /// Email addresses and social handles.
  final Keymap? email;

  /// URLs and web search fields.
  final Keymap? url;

  /// Obscured and visible password fields that are not numeric.
  final Keymap? password;

  /// Numeric passwords and one-time codes.
  ///
  /// A plain unsigned number uses this pad only when this slot is set;
  /// otherwise it uses the [numeric] pad, as AOSP and Gboard show the
  /// full number pad for ordinary numeric fields.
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

  Keymap get _text =>
      text ?? _resolvedLanguage?.textKeymap ?? UsEnKeymap.standard;
  Keymap get _email =>
      email ?? _resolvedLanguage?.emailKeymap ?? EmailKeymap.standard;
  Keymap get _url => url ?? _resolvedLanguage?.urlKeymap ?? UrlKeymap.standard;
  Keymap get _password =>
      password ?? _resolvedLanguage?.passwordKeymap ?? PasswordKeymap.standard;
  Keymap get _digitPad =>
      digitPad ?? _resolvedLanguage?.digitPadKeymap ?? DigitPadKeymap.standard;
  Keymap get _numeric =>
      numeric ?? _resolvedLanguage?.numericKeymap ?? NumericKeymap.decimal;
  Keymap get _signed =>
      signed ?? _resolvedLanguage?.signedKeymap ?? NumericKeymap.signed;
  Keymap get _phone =>
      phone ?? _resolvedLanguage?.phoneKeymap ?? PhoneKeymap.standard;
  Keymap get _dateTime => dateTime ?? DateTimeKeymap.standard;

  /// The keymap for [configuration].
  ///
  /// `TextInputType.none` is handled by `LayeredKeyboardInput`, not here, so
  /// this always returns a keymap. Password state is expected to be latched by
  /// the caller for the lifetime of an input connection.
  Keymap call(TextInputConfiguration configuration) {
    final type = configuration.inputType;
    final index = type.index;
    final hints = configuration.autofillConfiguration.autofillHints;

    if (configuration.obscureText ||
        type.index == TextInputType.visiblePassword.index ||
        hints.contains(AutofillHints.password) ||
        hints.contains(AutofillHints.newPassword)) {
      return index == TextInputType.number.index ? _digitPad : _password;
    }

    if (index == TextInputType.number.index) {
      // Signed decimals land here too: the decimal pad carries + held
      // on -, so no sign is lost.
      if (type.decimal == true) return _numeric;
      if (type.signed == true) return _signed;
      // A code keeps the compact digit pad; an ordinary unsigned number
      // gets the full number pad, whose `-` also carries `+` held. The
      // email code hint is matched as its literal string because
      // `AutofillHints.emailOTPCode` needs Flutter 3.50, and hints arrive
      // as that string on every version.
      if (hints.contains(AutofillHints.oneTimeCode) ||
          hints.contains('emailOTPCode')) {
        return _digitPad;
      }
      return (digitPad ?? _resolvedLanguage?.digitPadKeymap) != null
          ? _digitPad
          : _numeric;
    }
    if (index == TextInputType.phone.index) return _phone;
    if (index == TextInputType.datetime.index) return _dateTime;
    if (index == TextInputType.emailAddress.index ||
        index == TextInputType.twitter.index) {
      return _email;
    }
    if (index == TextInputType.url.index ||
        index == TextInputType.webSearch.index) {
      return _url;
    }
    return _text;
  }
}
