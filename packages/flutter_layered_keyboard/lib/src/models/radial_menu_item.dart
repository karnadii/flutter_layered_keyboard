import 'package:flutter/widgets.dart';

import 'keyboard_action.dart';

/// One choice of a radial menu sensor.
///
/// Lifting the finger on an item runs its [action] through the controller like
/// a key tap, so character, layer, panel and custom actions all work without
/// host code.
@immutable
final class RadialMenuItem {
  /// Creates an item that runs [action].
  ///
  /// [label] is the text drawn in the item, and [icon] an icon drawn instead of
  /// it. [semanticLabel] is what screen readers say; without it they say
  /// [label], then the action's own name.
  const RadialMenuItem({
    required this.action,
    this.label,
    this.icon,
    this.semanticLabel,
  });

  /// What lifting on the item does.
  final KeyboardAction action;

  /// The text drawn in the item, unless [icon] is given.
  final String? label;

  /// An icon drawn in place of [label].
  final IconData? icon;

  /// What screen readers say for the item.
  ///
  /// Null falls back to [label], then to the action's default name.
  final String? semanticLabel;

  /// The text drawn in the item: [label], or the action's default label.
  String get displayLabel => label ?? action.defaultLabel;

  /// The spoken name of the item: [semanticLabel], [label], or the action's
  /// default semantic label.
  String get effectiveSemanticLabel =>
      semanticLabel ?? label ?? action.defaultSemanticLabel;

  /// The icon drawn in the item: [icon], or the custom action's own icon.
  IconData? get effectiveIcon =>
      icon ?? (action is CustomAction ? (action as CustomAction).icon : null);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is RadialMenuItem &&
          other.action == action &&
          other.label == label &&
          other.icon == icon &&
          other.semanticLabel == semanticLabel;

  @override
  int get hashCode => Object.hash(action, label, icon, semanticLabel);

  @override
  String toString() =>
      'RadialMenuItem(action: $action'
      '${label == null ? '' : ', label: $label'}'
      '${icon == null ? '' : ', icon: $icon'}'
      '${semanticLabel == null ? '' : ', semanticLabel: $semanticLabel'})';
}
