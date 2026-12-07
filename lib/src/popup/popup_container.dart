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
                border: Border.all(
                  color: const Color(0xFFFFFFFF).withValues(alpha: 0.18),
                  width: 1.0,
                ),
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

/// Shared animated, positioned shell used by both press and alternate popups.
///
/// Owns the [Positioned] geometry (including the glassmorphism [borderExtra]
/// offset), the fade + scale [TweenAnimationBuilder], the [Opacity] and
/// [DefaultTextStyle] layers, and the [PopupContainer] together with its
/// [PopupGeometry.popupPadding] padding. Callers supply only the inner content
/// (a key label or the alternate items grid) plus the resolved styling and
/// their own animation [duration].
class AnimatedPopupShell extends StatelessWidget {
  /// Creates an [AnimatedPopupShell].
  const AnimatedPopupShell({
    super.key,
    required this.geometry,
    required this.borderExtra,
    required this.duration,
    required this.textStyle,
    required this.borderRadius,
    required this.backgroundColor,
    required this.scaleFactor,
    required this.backdropBlur,
    required this.child,
    this.ignorePointer = false,
  });

  /// Whether touches pass through to the keys under the popup.
  final bool ignorePointer;

  /// Geometry describing the popup's position and size.
  final PopupGeometry geometry;

  /// Extra border width added for the glassmorphism effect (0 otherwise).
  final double borderExtra;

  /// Duration of the fade + scale entrance animation.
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
    final Widget popupWidget = PopupContainer(
      borderRadius: borderRadius,
      backgroundColor: backgroundColor,
      scaleFactor: scaleFactor,
      backdropBlur: backdropBlur,
      child: Padding(
        padding: EdgeInsets.all(geometry.popupPadding),
        child: child,
      ),
    );

    return Positioned(
      left: geometry.leftPosition - (borderExtra / 2),
      top: geometry.topPosition - (borderExtra / 2),
      width: geometry.popupWidth + borderExtra,
      height: geometry.popupHeight + borderExtra,
      child: IgnorePointer(
        ignoring: ignorePointer,
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0.0, end: 1.0),
          duration: duration,
          curve: Curves.easeOutCubic,
          builder: (context, value, child) {
            return Transform.scale(
              scale: 0.9 + (value * 0.1),
              alignment: Alignment.bottomCenter,
              child: Opacity(
                opacity: value.clamp(0.0, 1.0),
                child: DefaultTextStyle(style: textStyle, child: popupWidget),
              ),
            );
          },
        ),
      ),
    );
  }
}
