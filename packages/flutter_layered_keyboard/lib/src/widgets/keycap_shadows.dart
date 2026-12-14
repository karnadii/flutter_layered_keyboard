import 'package:flutter/painting.dart';

import '../theme/keycap_style.dart';

/// The shadows below a flat keycap at [scaleFactor].
///
/// An explicit `KeyStyle.shadow` list replaces these; a sculpted cap draws
/// none of its own.
List<BoxShadow> keycapShadows(
  FlatKeycap keycap, {
  required bool isPressed,
  required double scaleFactor,
}) {
  final elevation = keycap.elevation;
  if (keycap.shadow == KeyShadowStyle.none || elevation <= 0) {
    return const [];
  }
  // The cap's shadow color at each style's own opacity; black unless the
  // cap tints it.
  final shadow = keycap.shadowColor ?? const Color(0xFF000000);
  if (isPressed) {
    return [
      BoxShadow(
        color: shadow.withValues(alpha: 0.06),
        blurRadius: 1 * scaleFactor,
        offset: Offset(0, 0.5 * scaleFactor),
      ),
    ];
  }
  return switch (keycap.shadow) {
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
