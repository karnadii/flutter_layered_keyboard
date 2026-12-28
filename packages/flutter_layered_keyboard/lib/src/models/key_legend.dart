import 'package:flutter/widgets.dart';

import 'key_label_builder.dart';

/// Where a legend sits on a keycap: KLE's twelve positions.
///
/// The positions are physical: they stay left to right in right-to-left apps,
/// as a keycap does.
///
/// Closed: a `switch` over every value needs no default case.
enum KeyLegendPosition {
  /// The top row, left corner.
  topLeft,

  /// The top row, centred.
  topCenter,

  /// The top row, right corner.
  topRight,

  /// The middle row, left edge.
  centerLeft,

  /// The middle, where a key's main content usually sits.
  center,

  /// The middle row, right edge.
  centerRight,

  /// The bottom row, left corner.
  bottomLeft,

  /// The bottom row, centred.
  bottomCenter,

  /// The bottom row, right corner.
  bottomRight,

  /// The front face of the key, left.
  frontLeft,

  /// The front face of the key, centred.
  frontCenter,

  /// The front face of the key, right.
  frontRight,
}

/// One legend of a keycap: text, an icon, or an icon followed by text.
///
/// An icon and text sit on one line, the icon first. A legend's [style] is
/// merged over the style the theme gives its position, and its [scale] is
/// relative to that position's size: a primary legend is larger than a
/// secondary one.
///
/// [builder] replaces the legend's content with a widget of the host's own,
/// at any position, for what text and icon can't draw.
///
/// ```dart
/// const KeyLegend('!', scale: 0.9);
/// const KeyLegend.icon(Symbols.shift, text: 'Shift');
/// ```
@immutable
final class KeyLegend {
  /// Creates a legend showing [text], and [icon] before it if given.
  ///
  /// [scale] must be finite and greater than zero.
  const KeyLegend(
    this.text, {
    this.icon,
    this.style,
    this.scale = 1,
    this.builder,
  }) : assert(
         scale > 0 && scale < double.infinity,
         'KeyLegend.scale must be finite and > 0',
       );

  /// Creates a legend showing [icon], and [text] after it if given.
  ///
  /// [scale] must be finite and greater than zero.
  const KeyLegend.icon(
    IconData this.icon, {
    this.text,
    this.style,
    this.scale = 1,
    this.builder,
  }) : assert(
         scale > 0 && scale < double.infinity,
         'KeyLegend.scale must be finite and > 0',
       );

  /// The text, or null for an icon alone.
  final String? text;

  /// The icon drawn before [text], or null for text alone.
  final IconData? icon;

  /// The font, weight and colour, merged over the style of the position.
  final TextStyle? style;

  /// The size relative to the theme's size for the position.
  ///
  /// It is finite and greater than zero.
  final double scale;

  /// Draws the legend's content in place of [text] and [icon].
  ///
  /// It gets the constraints of the position's surface and is not resized,
  /// except that a secondary legend is scaled down to fit like any other.
  final KeyLabelBuilder? builder;

  /// Whether this legend draws nothing.
  ///
  /// An empty legend at a position still suppresses the legend the keyboard
  /// would generate there.
  bool get isEmpty =>
      (text == null || text!.isEmpty) && icon == null && builder == null;

  /// A copy with the given fields replaced. Null arguments change nothing.
  KeyLegend copyWith({
    String? text,
    IconData? icon,
    TextStyle? style,
    double? scale,
    KeyLabelBuilder? builder,
  }) => KeyLegend(
    text ?? this.text,
    icon: icon ?? this.icon,
    style: style ?? this.style,
    scale: scale ?? this.scale,
    builder: builder ?? this.builder,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is KeyLegend &&
          other.text == text &&
          other.icon == icon &&
          other.style == style &&
          other.scale == scale &&
          other.builder == builder;

  @override
  int get hashCode => Object.hash(text, icon, style, scale, builder);

  @override
  String toString() =>
      'KeyLegend(text: $text, icon: $icon, scale: $scale, '
      'builder: ${builder != null})';
}
