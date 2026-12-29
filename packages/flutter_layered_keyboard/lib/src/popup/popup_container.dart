import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import 'popup_geometry.dart';

/// Shared container for popup overlays (press popup and alternate popup).
///
/// Solid with a drop shadow, or frosted glass when [backdropBlur] is above 0.
class PopupContainer extends StatelessWidget {
  /// Creates a [PopupContainer].
  const PopupContainer({
    super.key,
    required this.borderRadius,
    required this.backgroundColor,
    required this.scaleFactor,
    required this.child,
    this.backdropBlur = 0,
  });

  /// Border radius applied to the container and its clip region.
  final BorderRadiusGeometry borderRadius;

  /// Base background color. When glassmorphism is active, this color is
  /// rendered at 55% opacity behind the blur.
  final Color backgroundColor;

  /// Scale factor from the keyboard for responsive shadow sizing.
  final double scaleFactor;

  /// The content inside the popup (key label or alternate items).
  final Widget child;

  /// Sigma of the frosted glass effect; 0 draws a solid container.
  final double backdropBlur;

  @override
  Widget build(BuildContext context) {
    if (backdropBlur > 0) {
      return Container(
        decoration: BoxDecoration(
          borderRadius: borderRadius,
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF000000).withValues(alpha: 0.15),
              blurRadius: 18 * scaleFactor,
              spreadRadius: 1 * scaleFactor,
              offset: Offset(0, 8 * scaleFactor),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: borderRadius,
          child: BackdropFilter(
            filter: ui.ImageFilter.blur(
              sigmaX: backdropBlur,
              sigmaY: backdropBlur,
            ),
            child: Container(
              decoration: BoxDecoration(
                color: backgroundColor.withValues(alpha: 0.55),
                borderRadius: borderRadius,
              ),
              child: child,
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(0),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: borderRadius,
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF000000).withValues(alpha: 0.18),
            blurRadius: 18 * scaleFactor,
            spreadRadius: 1 * scaleFactor,
            offset: Offset(0, 8 * scaleFactor),
          ),
        ],
      ),
      child: child,
    );
  }
}

/// [style] with the font of the text around the keyboard, unless it names one.
///
/// A key takes that font by itself, and so its popup should too.
TextStyle withAmbientFont(BuildContext context, TextStyle style) {
  if (style.fontFamily != null) return style;
  final ambient = DefaultTextStyle.of(context).style;
  return style.copyWith(
    fontFamily: ambient.fontFamily,
    fontFamilyFallback: style.fontFamilyFallback ?? ambient.fontFamilyFallback,
  );
}

/// Shared animated, positioned shell used by both press and alternate popups.
///
/// Owns the [Positioned] geometry, the entrance animation, the [Opacity] and
/// [DefaultTextStyle] layers, and the [PopupContainer] together with its
/// [PopupGeometry.popupPadding] padding. Callers supply only the inner content
/// (a key label or the alternate items grid) plus the resolved styling and
/// their own animation [duration].
class AnimatedPopupShell extends StatelessWidget {
  /// Creates an [AnimatedPopupShell].
  const AnimatedPopupShell({
    super.key,
    required this.geometry,
    required this.duration,
    required this.textStyle,
    required this.borderRadius,
    required this.backgroundColor,
    required this.scaleFactor,
    required this.backdropBlur,
    required this.child,
    this.shouldIgnorePointer = false,
    this.growFrom,
  });

  /// Where the popup starts, relative to the popup host, or null to scale up
  /// in place.
  ///
  /// The popup stretches from it to its full size, uncovering [child], which
  /// never moves.
  final Rect? growFrom;

  /// Whether touches pass through to the keys under the popup.
  final bool shouldIgnorePointer;

  /// Geometry describing the popup's position and size.
  final PopupGeometry geometry;

  /// Duration of the entrance animation.
  final Duration duration;

  /// Text style applied through [DefaultTextStyle].
  final TextStyle textStyle;

  /// Border radius applied to the popup container.
  final BorderRadiusGeometry borderRadius;

  /// Background color of the popup container.
  final Color backgroundColor;

  /// Scale factor for responsive sizing.
  final double scaleFactor;

  /// Sigma of the frosted glass effect; 0 draws a solid popup.
  final double backdropBlur;

  /// The inner content of the popup (label or alternate items).
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final bounds = geometry.popupRect;
    final start = growFrom;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: duration,
      curve: Curves.easeOutCubic,
      child: SizedBox.fromSize(
        size: bounds.size,
        child: Padding(
          padding: EdgeInsets.all(geometry.popupPadding),
          child: child,
        ),
      ),
      builder: (context, value, child) {
        final rect = start == null ? bounds : Rect.lerp(start, bounds, value)!;
        final offset = bounds.topLeft - rect.topLeft;
        return Positioned.fromRect(
          rect: rect,
          child: IgnorePointer(
            ignoring: shouldIgnorePointer,
            child: Transform.scale(
              scale: start == null ? 0.9 + (value * 0.1) : 1.0,
              alignment: Alignment.bottomCenter,
              child: Opacity(
                // A growing popup takes over from the press preview, which is
                // already visible.
                opacity: start == null ? value.clamp(0.0, 1.0) : 1.0,
                child: DefaultTextStyle(
                  style: withAmbientFont(context, textStyle),
                  child: PopupContainer(
                    borderRadius: borderRadius,
                    backgroundColor: backgroundColor,
                    scaleFactor: scaleFactor,
                    backdropBlur: backdropBlur,
                    child: ClipRRect(
                      borderRadius: borderRadius,
                      clipBehavior: start == null || value == 1
                          ? Clip.none
                          : Clip.antiAlias,
                      child: OverflowBox(
                        alignment: Alignment.topLeft,
                        minWidth: bounds.width,
                        maxWidth: bounds.width,
                        minHeight: bounds.height,
                        maxHeight: bounds.height,
                        child: Transform.translate(
                          offset: offset,
                          child: child,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
