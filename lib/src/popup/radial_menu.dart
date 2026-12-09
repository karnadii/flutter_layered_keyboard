import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../models/radial_menu_item.dart';
import '../theme/keyboard_theme.dart';
import 'popup_types.dart';
import 'radial_menu_geometry.dart';

/// The arc of actions shown above the keys while a radial menu is open.
///
/// It lives in the app's overlay and ignores pointers: the finger keeps
/// driving the menu through the region below. The highlighted item is drawn
/// with the popup highlight, the rest with the region's surface colour.
@internal
class RadialMenuPopup extends StatelessWidget {
  /// Creates the arc of [items] at [geometry].
  const RadialMenuPopup({
    super.key,
    required this.geometry,
    required this.items,
    required this.highlightedIndex,
    required this.regionTheme,
    required this.popupTheme,
    required this.textColor,
    required this.scaleFactor,
    required this.origin,
  });

  /// Where the items go, in global coordinates.
  final RadialMenuGeometry geometry;

  /// The choices to draw.
  final List<RadialMenuItem> items;

  /// The item drawn highlighted, or -1.
  final int highlightedIndex;

  /// The region colours the arc is drawn with.
  final KeyboardRegionTheme regionTheme;

  /// The popup colours the arc is drawn with.
  final KeyboardPopupTheme popupTheme;

  /// The keyboard's text colour, the last fallback.
  final Color textColor;

  /// How much the keyboard is scaled.
  final double scaleFactor;

  /// The global offset of the overlay the arc is placed in.
  final Offset origin;

  @override
  Widget build(BuildContext context) {
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final textScaler = MediaQuery.textScalerOf(context);
    final duration = disableAnimations
        ? Duration.zero
        : const Duration(milliseconds: 150);
    final background = regionTheme.backgroundColor ?? const Color(0xFF000000);
    final highlight =
        popupTheme.highlightColor ?? regionTheme.pressedColor ?? textColor;
    final highlightText = popupTheme.highlightTextColor ?? textColor;
    final idleText = popupTheme.textColor ?? textColor;
    final centre = geometry.downPosition - origin;

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: duration,
      curve: Curves.easeOutCubic,
      builder: (context, t, _) {
        final scale = disableAnimations ? 1.0 : 0.85 + 0.15 * t;
        return Stack(
          children: [
            Positioned(
              left: centre.dx - 5 * scaleFactor,
              top: centre.dy - 5 * scaleFactor,
              width: 10 * scaleFactor,
              height: 10 * scaleFactor,
              child: Opacity(
                opacity: t,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: highlight.withValues(alpha: 0.5),
                    shape: BoxShape.circle,
                  ),
                ),
              ),
            ),
            for (var i = 0; i < items.length; i++)
              Positioned.fromRect(
                rect: geometry.rectOf(i).shift(-origin),
                child: Opacity(
                  opacity: t,
                  child: Transform.scale(
                    scale: scale,
                    child: _RadialMenuCell(
                      key: LayeredKeyboardWidgetKeys.radialMenuItem(i),
                      item: items[i],
                      isHighlighted: i == highlightedIndex,
                      background: background,
                      highlight: highlight,
                      idleText: idleText,
                      highlightText: highlightText,
                      scaleFactor: scaleFactor,
                      textScaler: textScaler,
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// One action of the arc.
class _RadialMenuCell extends StatelessWidget {
  const _RadialMenuCell({
    super.key,
    required this.item,
    required this.isHighlighted,
    required this.background,
    required this.highlight,
    required this.idleText,
    required this.highlightText,
    required this.scaleFactor,
    required this.textScaler,
  });

  final RadialMenuItem item;
  final bool isHighlighted;
  final Color background;
  final Color highlight;
  final Color idleText;
  final Color highlightText;
  final double scaleFactor;
  final TextScaler textScaler;

  @override
  Widget build(BuildContext context) {
    final color = isHighlighted ? highlightText : idleText;
    final icon = item.icon;
    final Widget content;
    if (icon != null) {
      content = Icon(icon, size: 20 * scaleFactor, color: color);
    } else {
      content = FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          item.displayLabel,
          maxLines: 1,
          // The size is already scaled from the ambient scaler, so the text
          // must not apply it a second time.
          textScaler: TextScaler.noScaling,
          style: TextStyle(
            color: color,
            fontSize: textScaler.scale(12 * scaleFactor),
            fontWeight: isHighlighted ? FontWeight.w600 : FontWeight.w500,
            height: 1,
            decoration: TextDecoration.none,
          ),
        ),
      );
    }
    return DecoratedBox(
      decoration: BoxDecoration(
        color: isHighlighted ? highlight : background.withValues(alpha: 0.92),
        shape: BoxShape.circle,
        border: Border.all(
          color: isHighlighted ? highlight : idleText.withValues(alpha: 0.35),
        ),
      ),
      child: Padding(
        padding: EdgeInsets.all(8 * scaleFactor),
        child: Center(child: content),
      ),
    );
  }
}
