import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

/// Colors and styles for one key, merged over the theme's values for the
/// key's role.
///
/// Every field is nullable: a null field takes the theme's value for the
/// role the key plays (character, action, primary and so on). Set only what
/// this key does differently, such as an accent color for Enter:
///
/// ```dart
/// const KeyBinding(
///   action: KeyboardAction.enter(),
///   style: KeyStyle(color: Color(0xFF1A73E8), textColor: Color(0xFFFFFFFF)),
/// )
/// ```
@immutable
class KeyStyle {
  /// Creates a key style; null fields take the theme's values.
  const KeyStyle({
    this.color,
    this.pressedColor,
    this.textColor,
    this.iconColor,
    this.border,
    this.textStyle,
    this.hintTextStyle,
    this.borderRadius,
    this.shadow,
  });

  /// The keycap color at rest. Wins over the role's resting color.
  final Color? color;

  /// The keycap color while pressed. Null takes the role's pressed color.
  final Color? pressedColor;

  /// The color of the label text. Null takes the role's text color.
  final Color? textColor;

  /// The color of an icon on the key. Null takes the theme's icon color
  /// for the role.
  final Color? iconColor;

  /// The outline around the keycap. Null takes the theme's key border.
  final BorderSide? border;

  /// The label's text style, merged over the theme's key text style.
  final TextStyle? textStyle;

  /// The corner hint's text style, merged over the theme's hint style.
  final TextStyle? hintTextStyle;

  /// The keycap's corner radius. Null takes the role's radius from the theme.
  final BorderRadiusGeometry? borderRadius;

  /// The shadows below the keycap. Null takes the theme's keycap shadows.
  final List<BoxShadow>? shadow;

  /// This style merged over [base]: each field set here wins, each
  /// field left unset takes [base]'s, and text styles merge.
  ///
  /// A key mark's own style merges over its kind's theme style this
  /// way.
  KeyStyle over(KeyStyle? base) {
    if (base == null) return this;
    return KeyStyle(
      color: color ?? base.color,
      pressedColor: pressedColor ?? base.pressedColor,
      textColor: textColor ?? base.textColor,
      iconColor: iconColor ?? base.iconColor,
      border: border ?? base.border,
      textStyle: base.textStyle?.merge(textStyle) ?? textStyle,
      hintTextStyle: base.hintTextStyle?.merge(hintTextStyle) ?? hintTextStyle,
      borderRadius: borderRadius ?? base.borderRadius,
      shadow: shadow ?? base.shadow,
    );
  }

  /// A copy with the given fields replaced. Null arguments change nothing.
  KeyStyle copyWith({
    Color? color,
    Color? pressedColor,
    Color? textColor,
    Color? iconColor,
    BorderSide? border,
    TextStyle? textStyle,
    TextStyle? hintTextStyle,
    BorderRadiusGeometry? borderRadius,
    List<BoxShadow>? shadow,
  }) {
    return KeyStyle(
      color: color ?? this.color,
      pressedColor: pressedColor ?? this.pressedColor,
      textColor: textColor ?? this.textColor,
      iconColor: iconColor ?? this.iconColor,
      border: border ?? this.border,
      textStyle: textStyle ?? this.textStyle,
      hintTextStyle: hintTextStyle ?? this.hintTextStyle,
      borderRadius: borderRadius ?? this.borderRadius,
      shadow: shadow ?? this.shadow,
    );
  }

  /// Interpolates between [a] and [b], for a theme animation.
  static KeyStyle lerp(KeyStyle? a, KeyStyle? b, double t) {
    if (identical(a, b)) return a ?? b ?? const KeyStyle();
    final from = a ?? const KeyStyle();
    final to = b ?? const KeyStyle();
    return KeyStyle(
      color: Color.lerp(from.color, to.color, t),
      pressedColor: Color.lerp(from.pressedColor, to.pressedColor, t),
      textColor: Color.lerp(from.textColor, to.textColor, t),
      iconColor: Color.lerp(from.iconColor, to.iconColor, t),
      border: BorderSide.lerp(
        from.border ?? BorderSide.none,
        to.border ?? BorderSide.none,
        t,
      ),
      textStyle: TextStyle.lerp(from.textStyle, to.textStyle, t),
      hintTextStyle: TextStyle.lerp(from.hintTextStyle, to.hintTextStyle, t),
      borderRadius: BorderRadiusGeometry.lerp(
        from.borderRadius,
        to.borderRadius,
        t,
      ),
      shadow: BoxShadow.lerpList(from.shadow, to.shadow, t),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is KeyStyle &&
          other.color == color &&
          other.pressedColor == pressedColor &&
          other.textColor == textColor &&
          other.iconColor == iconColor &&
          other.border == border &&
          other.textStyle == textStyle &&
          other.hintTextStyle == hintTextStyle &&
          other.borderRadius == borderRadius &&
          listEquals(other.shadow, shadow);

  @override
  int get hashCode => Object.hash(
    color,
    pressedColor,
    textColor,
    iconColor,
    border,
    textStyle,
    hintTextStyle,
    borderRadius,
    shadow == null ? null : Object.hashAll(shadow!),
  );
}
