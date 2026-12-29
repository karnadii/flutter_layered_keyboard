import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../copy_with.dart';
import 'key_label_builder.dart';
import 'keyboard_action.dart';
import 'spoken_names.dart';
import 'text_case.dart';

/// Whether [action] inserts a single character whose label should be
/// uppercased when uppercase mode is active.
///
/// Non-character actions (macros, Tab, Enter, ...) keep their real output
/// labels in every mode.
@internal
bool isUppercaseableAlternate(KeyboardAction action) =>
    action is CharacterAction && action.character.characters.length == 1;

/// Resolves the visible label of [alternate].
///
/// Only single-character [CharacterAction] labels are uppercased in uppercase
/// mode; every other alternate keeps its real output label.
@internal
String resolveAlternateDisplayLabel(
  KeyAlternate alternate, {
  required bool isUpperCase,
}) {
  final raw = alternate.label ?? alternate.action.defaultLabel;
  if (isUpperCase && isUppercaseableAlternate(alternate.action)) {
    return upperCaseSingleGrapheme(raw);
  }
  return raw;
}

/// Resolves the spoken label of [alternate].
///
/// An explicit [KeyAlternate.semanticLabel] is authoritative and is never
/// altered. Otherwise the fallback label is uppercased only under the same
/// single-character rule as [resolveAlternateDisplayLabel].
@internal
String resolveAlternateSemanticLabel(
  KeyAlternate alternate, {
  required bool isUpperCase,
  SpokenNames names = SpokenNames.english,
}) {
  final explicit = alternate.semanticLabel;
  if (explicit != null) return explicit;
  final raw = alternate.label ?? names.of(alternate.action);
  if (isUpperCase && isUppercaseableAlternate(alternate.action)) {
    return upperCaseSingleGrapheme(raw);
  }
  return raw;
}

/// How a long-press alternates popup arranges its choices.
///
/// Closed: a `switch` over every value needs no default case.
enum AlternatePopupOrientation {
  /// One row above the key, wrapping into more rows when the screen is
  /// narrow.
  horizontal,

  /// One column above the key, or below it when there is no room above.
  ///
  /// The choice nearest the key is the first alternate unless the popup is
  /// given another pivot.
  vertical,
}

/// One choice offered by a long press on a key.
///
/// ```dart
/// KeyBinding.character(
///   'u',
///   alternates: [
///     KeyAlternate.character('7'),
///     KeyAlternate.character('ü'),
///   ],
/// )
/// ```
@immutable
final class KeyAlternate {
  /// Creates a choice that runs [action].
  const KeyAlternate({
    required this.action,
    this.label,
    this.icon,
    this.semanticLabel,
    this.labelBuilder,
  });

  /// Creates a choice that types a character.
  KeyAlternate.character(
    String value, {
    String? label,
    this.semanticLabel,
    this.labelBuilder,
  }) : action = KeyboardAction.character(value),
       label = label ?? value,
       icon = null;

  /// What choosing it does.
  final KeyboardAction action;

  /// The text in the popup. Null derives it from [action].
  final String? label;

  /// An icon shown instead of [label].
  final IconData? icon;

  /// What screen readers say. Null uses [label] or the name of [action].
  final String? semanticLabel;

  /// Draws this alternate's content in place of [icon] and [label].
  final KeyLabelBuilder? labelBuilder;

  /// A copy with the given fields replaced.
  ///
  /// A field left out keeps its value, and null clears one that may be null.
  KeyAlternate Function({
    KeyboardAction action,
    String? label,
    IconData? icon,
    String? semanticLabel,
    KeyLabelBuilder? labelBuilder,
  })
  get copyWith => _copyWith;

  KeyAlternate _copyWith({
    Object? action = unset,
    Object? label = unset,
    Object? icon = unset,
    Object? semanticLabel = unset,
    Object? labelBuilder = unset,
  }) {
    return KeyAlternate(
      action: given(action, this.action),
      label: given(label, this.label),
      icon: given(icon, this.icon),
      semanticLabel: given(semanticLabel, this.semanticLabel),
      labelBuilder: given(labelBuilder, this.labelBuilder),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is KeyAlternate &&
          other.action == action &&
          other.label == label &&
          other.icon == icon &&
          other.semanticLabel == semanticLabel &&
          other.labelBuilder == labelBuilder;

  @override
  int get hashCode =>
      Object.hash(action, label, icon, semanticLabel, labelBuilder);
}
