import 'package:flutter/painting.dart';

import '../theme/keyboard_theme.dart';

/// The shadows below a keycap of [theme] at [scaleFactor].
List<BoxShadow> keycapShadows(
  KeyboardTheme theme, {
  required bool isPressed,
  required double scaleFactor,
}) {
  final elevation = theme.keyElevation;
  if (theme.keyShadowStyle == KeyShadowStyle.none || elevation <= 0) {
    return const [];
  }
  // The theme's shadow color at each style's own opacity; black
  // unless the theme tints it.
  final shadow = theme.keyShadowColor ?? const Color(0xFF000000);
  if (isPressed) {
    return [
      BoxShadow(
        color: shadow.withValues(alpha: 0.06),
        blurRadius: 1 * scaleFactor,
        offset: Offset(0, 0.5 * scaleFactor),
      ),
    ];
  }
  return switch (theme.keyShadowStyle) {
    KeyShadowStyle.keycapLip => [
      BoxShadow(
        color: shadow.withValues(alpha: 0.22),
        blurRadius: 0.5 * scaleFactor,
        offset: Offset(0, elevation * scaleFactor),
      ),
    ],
    KeyShadowStyle.soft => [
      BoxShadow(
        color: shadow.withValues(alpha: 0.12),
        blurRadius: elevation * 2.5 * scaleFactor,
        offset: Offset(0, elevation * scaleFactor),
      ),
    ],
    KeyShadowStyle.none => const [],
  };
}
