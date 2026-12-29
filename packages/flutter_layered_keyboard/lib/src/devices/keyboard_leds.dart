import 'package:flutter/foundation.dart';
import 'package:meta/meta.dart' show experimental;

/// The LED state a host reports for a keyboard.
///
/// A host sends it in response to output reports, so it describes the host's
/// view of Num Lock, Caps Lock and the other lock keys, not the keyboard's own.
@experimental
@immutable
final class KeyboardLeds {
  /// Creates an LED state. Every LED is off by default.
  const KeyboardLeds({
    this.isNumLock = false,
    this.isCapsLock = false,
    this.isScrollLock = false,
    this.isCompose = false,
    this.isKana = false,
  });

  /// Whether Num Lock is on.
  final bool isNumLock;

  /// Whether Caps Lock is on.
  final bool isCapsLock;

  /// Whether Scroll Lock is on.
  final bool isScrollLock;

  /// Whether Compose is on.
  final bool isCompose;

  /// Whether Kana is on.
  final bool isKana;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is KeyboardLeds &&
          other.isNumLock == isNumLock &&
          other.isCapsLock == isCapsLock &&
          other.isScrollLock == isScrollLock &&
          other.isCompose == isCompose &&
          other.isKana == isKana;

  @override
  int get hashCode =>
      Object.hash(isNumLock, isCapsLock, isScrollLock, isCompose, isKana);

  @override
  String toString() =>
      'KeyboardLeds(num: $isNumLock, caps: $isCapsLock, '
      'scroll: $isScrollLock, compose: $isCompose, kana: $isKana)';
}
