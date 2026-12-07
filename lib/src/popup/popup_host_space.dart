import 'dart:math' show max;

import 'package:flutter/widgets.dart';

/// The coordinate space a popup is positioned in.
///
/// A popup shown through an [OverlayEntry] is placed with `Positioned`, whose
/// offsets are relative to the hosting overlay — not the root window. `origin`
/// is the global offset of that overlay's top-left corner, `size` is its size,
/// and `topInset` is the safe-area inset expressed in overlay-local pixels.
typedef PopupHostSpace = ({Offset origin, Size size, double topInset});

/// Resolves the overlay coordinate space for a popup built with [context].
///
/// Falls back to the [MediaQuery] size with a zero origin when there is no
/// sized overlay render box (for example when a popup is built directly in a
/// widget test). This keeps the existing direct-constructor behavior intact.
PopupHostSpace resolvePopupHost(BuildContext context) {
  final mediaQuery = MediaQuery.maybeOf(context);
  final size = mediaQuery?.size ?? Size.zero;
  final topPadding = mediaQuery?.padding.top ?? 0.0;

  final renderObject = Overlay.maybeOf(context)?.context.findRenderObject();
  if (renderObject is RenderBox && renderObject.hasSize) {
    final origin = renderObject.localToGlobal(Offset.zero);
    return (
      origin: origin,
      size: renderObject.size,
      // Safe-area padding is measured from the root of the view; a nested
      // overlay that already starts below that line must not apply it twice.
      topInset: max(0.0, topPadding - origin.dy),
    );
  }

  return (origin: Offset.zero, size: size, topInset: max(0.0, topPadding));
}
