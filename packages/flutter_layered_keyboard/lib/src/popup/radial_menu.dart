import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../models/radial_menu_item.dart';
import '../theme/keyboard_theme.dart';
import 'popup_types.dart';
import 'radial_menu_geometry.dart';

/// The arc of actions shown above the keys while a radial menu is open.
///
/// It lives in the app's overlay and ignores pointers: the finger keeps
/// driving the menu through the region below. The highlighted item grows and
/// takes the region's accent colour, the rest the popup's surface colour.
@internal
class RadialMenuPopup extends StatelessWidget {
  /// Creates the arc of [items] at [geometry].
  const RadialMenuPopup({
    super.key,
    required this.geometry,
    required this.items,
    required this.highlightedIndex,
    required this.sensorTheme,
    required this.popupTheme,
    required this.textColor,
    required this.labelStyle,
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
  final KeyboardSensorTheme sensorTheme;

  /// The popup colours the arc is drawn with.
  final KeyboardPopupTheme popupTheme;

  /// The keyboard's text colour, the last fallback.
  final Color textColor;

  /// The style of the labels, without a colour or size.
  final TextStyle labelStyle;

  /// How much the keyboard is scaled.
  final double scaleFactor;

  /// The global offset of the overlay the arc is placed in.
  final Offset origin;

  @override
  Widget build(BuildContext context) {
    final hasReducedMotion = MediaQuery.disableAnimationsOf(context);
    final textScaler = MediaQuery.textScalerOf(context);
    final background =
        popupTheme.backgroundColor ??
        sensorTheme.backgroundColor ??
        const Color(0xFF000000);
    final highlight =
        sensorTheme.accentColor ?? popupTheme.highlightColor ?? textColor;
    final highlightText =
        sensorTheme.onAccentColor ?? popupTheme.highlightTextColor ?? textColor;
    final idleText = popupTheme.textColor ?? textColor;
    final centre = geometry.downPosition - origin;
    final hubRadius = 9 * scaleFactor;

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: hasReducedMotion ? 1 : 0, end: 1),
      duration: hasReducedMotion
          ? Duration.zero
          : const Duration(milliseconds: 200),
      builder: (context, t, _) => Stack(
        children: [
          Positioned.fromRect(
            rect: Rect.fromCircle(center: centre, radius: hubRadius),
            child: Opacity(
              opacity: t,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: highlight.withValues(alpha: 0.35),
                  shape: BoxShape.circle,
                  border: Border.all(color: highlight, width: 2 * scaleFactor),
                ),
              ),
            ),
          ),
          // The highlighted item is built last so it paints in front:
          // on a crowded arc its neighbours would otherwise cover it,
          // exactly where the finger is dragging.
          for (var i = 0; i < items.length; i++)
            if (i != highlightedIndex)
              _item(
                i,
                t,
                centre,
                background,
                highlight,
                idleText,
                highlightText,
                scaleFactor,
                labelStyle,
                textScaler,
                hasReducedMotion,
              ),
          if (highlightedIndex >= 0 && highlightedIndex < items.length)
            _item(
              highlightedIndex,
              t,
              centre,
              background,
              highlight,
              idleText,
              highlightText,
              scaleFactor,
              labelStyle,
              textScaler,
              hasReducedMotion,
            ),
        ],
      ),
    );
  }

  Widget _item(
    int index,
    double t,
    Offset centre,
    Color background,
    Color highlight,
    Color idleText,
    Color highlightText,
    double scaleFactor,
    TextStyle labelStyle,
    TextScaler textScaler,
    bool hasReducedMotion,
  ) => _buildItem(
    index,
    t,
    centre,
    _RadialMenuCell(
      key: LayeredKeyboardWidgetKeys.radialMenuItem(index),
      item: items[index],
      isHighlighted: index == highlightedIndex,
      background: background,
      highlight: highlight,
      idleText: idleText,
      highlightText: highlightText,
      scaleFactor: scaleFactor,
      labelStyle: labelStyle,
      textScaler: textScaler,
      hasReducedMotion: hasReducedMotion,
    ),
  );

  /// Places [cell] on its way from the finger to its spot on the arc.
  ///
  /// Each item leaves a moment after the one before, so the arc fans open.
  Widget _buildItem(int index, double t, Offset centre, Widget cell) {
    final delay = items.length < 2 ? 0.0 : 0.35 * index / (items.length - 1);
    final own = ((t - delay) / (1 - 0.35)).clamp(0.0, 1.0);
    final travelled = Curves.easeOutBack.transform(own);
    final rect = geometry.rectOf(index).shift(-origin);
    return Positioned.fromRect(
      rect: rect,
      child: Opacity(
        opacity: Curves.easeOut.transform(own),
        child: Transform.translate(
          offset: (centre - rect.center) * 0.6 * (1 - travelled),
          child: Transform.scale(scale: 0.5 + 0.5 * travelled, child: cell),
        ),
      ),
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
    required this.labelStyle,
    required this.scaleFactor,
    required this.textScaler,
    required this.hasReducedMotion,
  });

  final RadialMenuItem item;
  final bool isHighlighted;
  final Color background;
  final Color highlight;
  final Color idleText;
  final Color highlightText;
  final TextStyle labelStyle;
  final double scaleFactor;
  final TextScaler textScaler;
  final bool hasReducedMotion;

  @override
  Widget build(BuildContext context) {
    final duration = hasReducedMotion
        ? Duration.zero
        : const Duration(milliseconds: 110);
    final color = isHighlighted ? highlightText : idleText;
    final icon = item.icon;
    final Widget content;
    if (icon != null) {
      content = Icon(icon, size: 22 * scaleFactor, color: color);
    } else {
      content = FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          item.displayLabel,
          maxLines: 1,
          // The size is already scaled from the ambient scaler, so the text
          // must not apply it a second time.
          textScaler: TextScaler.noScaling,
          style: labelStyle.copyWith(
            color: color,
            fontSize: textScaler.scale(12 * scaleFactor),
          ),
        ),
      );
    }
    return AnimatedScale(
      scale: isHighlighted ? 1.16 : 1,
      duration: duration,
      curve: Curves.easeOutBack,
      child: AnimatedContainer(
        duration: duration,
        padding: EdgeInsets.all(8 * scaleFactor),
        decoration: BoxDecoration(
          color: isHighlighted ? highlight : background.withValues(alpha: 1),
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: const Color(0x42000000),
              blurRadius: (isHighlighted ? 10 : 6) * scaleFactor,
              offset: Offset(0, 2 * scaleFactor),
            ),
          ],
        ),
        child: Center(child: content),
      ),
    );
  }
}
