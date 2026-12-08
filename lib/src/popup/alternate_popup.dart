import 'package:flutter/widgets.dart';

import '../models/key_alternate.dart';
import '../models/key_label_builder.dart';
import '../theme/keyboard_theme.dart';
import '../widgets/custom_key_label.dart';
import 'popup_container.dart';
import 'popup_geometry.dart';
import 'popup_host_space.dart';
import 'popup_types.dart';

/// Displays alternate key options above a pressed key.
///
/// Shown when a key with [KeyAlternate]s is long-pressed. The options form a
/// row grid by default, or a single column with [orientation]. The user can
/// slide their finger to highlight and select an alternate. When an
/// [onAlternateSelected] callback is supplied, each option is also exposed as
/// a tappable button for pointer and assistive-technology users.
class AlternatePopup extends StatelessWidget {
  /// Creates an [AlternatePopup].
  const AlternatePopup({
    super.key,
    required this.alternates,
    required this.highlightedIndex,
    required this.theme,
    required this.keyGlobalOffset,
    required this.keySize,
    this.pivotIndex = 0,
    this.scaleFactor = 1.0,
    this.isUpperCase = false,
    this.enableFocusNavigation = false,
    this.onAlternateSelected,
    this.orientation = AlternatePopupOrientation.horizontal,
  });

  /// The list of alternate key options to display.
  final List<KeyAlternate> alternates;

  /// The index of the currently highlighted alternate (-1 if none).
  final int highlightedIndex;

  /// The index that should be centered over the key.
  final int pivotIndex;

  /// The theme to use for styling.
  final KeyboardTheme theme;

  /// The global offset of the key that triggered this popup.
  final Offset keyGlobalOffset;

  /// The size of the key that triggered this popup.
  final Size keySize;

  /// Scale factor from the keyboard for responsive sizing.
  final double scaleFactor;

  /// Whether the uppercase mode is active (shift or caps lock).
  final bool isUpperCase;

  /// Whether this popup was opened on a keyboard with focus navigation
  /// enabled (by pointer or by semantics).
  ///
  /// When true, [KeyboardFocusTheme.highlightColor] takes precedence over
  /// [KeyboardPopupTheme.highlightColor] for the highlighted alternate; otherwise the
  /// popup highlight color takes precedence. Both fall back to
  /// [KeyboardTheme.keyPressedColor]. Defaults to false.
  final bool enableFocusNavigation;

  /// Optional callback invoked when an alternate item is tapped.
  ///
  /// When provided, every item exposes a tappable button semantics node whose
  /// label is resolved from [KeyAlternate.semanticLabel], [KeyAlternate.label]
  /// and the action's default semantic label (in that order). A tap calls
  /// this callback with the selected alternate's index in [alternates],
  /// letting pointer and assistive-technology users choose an option without
  /// performing a continuous drag gesture.
  ///
  /// When null (the default), items still carry button semantics for
  /// discoverability, but no tap action is exposed and selection continues to
  /// be driven exclusively by the existing drag gesture on the pressed key.
  final ValueChanged<int>? onAlternateSelected;

  /// Whether the options form a row grid or a single column.
  final AlternatePopupOrientation orientation;

  @override
  Widget build(BuildContext context) {
    final host = resolvePopupHost(context);
    final geometry = PopupGeometry(
      keySize: keySize,
      // [keyGlobalOffset] is global; the popup's [Positioned] is overlay-local.
      keyGlobalOffset: keyGlobalOffset - host.origin,
      screenWidth: host.size.width,
      screenHeight: host.size.height,
      itemCount: alternates.length,
      scaleFactor: scaleFactor,
      pivotIndex: pivotIndex,
      topInset: host.topInset,
      gapAboveKey: theme.popup?.gapAboveKey ?? PopupGeometry.defaultGap,
      orientation: orientation,
    );

    final popupTheme = theme.effectivePopup;
    final usingFocusHighlight =
        enableFocusNavigation && theme.focus?.highlightColor != null;
    // Focus popups prefer the focus highlight; regular popups prefer the
    // popup highlight. Neither changes any of the other popup colors.
    final highlightColor = enableFocusNavigation
        ? (theme.focus?.highlightColor ??
              theme.popup?.highlightColor ??
              theme.keyPressedColor)
        : (theme.popup?.highlightColor ??
              theme.focus?.highlightColor ??
              theme.keyPressedColor);
    final highlightedTextColor = usingFocusHighlight
        ? null
        : popupTheme.highlightTextColor;

    final selectionRadius =
        ((geometry.itemSize - 8.0 * scaleFactor) / 2) * 1.15;
    final borderRadius =
        theme.popup?.borderRadius ??
        BorderRadius.circular(selectionRadius + geometry.popupPadding);

    // [KeyboardPopupTheme.textStyle] is the base style; size and weight are merged in
    // for the highlighted state while every other attribute (family, spacing,
    // decoration, ...) is preserved.
    final baseStyle = popupTheme.textStyle ?? const TextStyle();
    final resolvedColor =
        baseStyle.color ?? popupTheme.textColor ?? theme.textColor;
    final baseFontSize = baseStyle.fontSize;
    final fontSize = baseFontSize ?? 16 * scaleFactor;
    final highlightedFontSize = baseFontSize != null
        ? baseFontSize * (20.0 / 16.0)
        : 20 * scaleFactor;

    final itemOrder = geometry.itemOrder;

    // Honor the platform "reduce motion" setting by collapsing the
    // entrance animation to zero duration instead of disabling the shell.
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 180);

    final blur = popupTheme.backdropBlur ?? 0;
    final effectiveBg = popupTheme.backgroundColor ?? theme.keyColor;

    final double borderExtra = blur > 0 ? 2.0 : 0.0;

    final itemsWidget = _buildItems(
      geometry: geometry,
      itemOrder: itemOrder,
      highlightColor: highlightColor,
      highlightedTextColor: highlightedTextColor,
      fontSize: fontSize,
      highlightedFontSize: highlightedFontSize,
      popupTheme: popupTheme,
      baseStyle: baseStyle,
      resolvedColor: resolvedColor,
    );

    return AnimatedPopupShell(
      key: LayeredKeyboardWidgetKeys.alternatesPopup,
      geometry: geometry,
      borderExtra: borderExtra,
      duration: duration,
      textStyle: baseStyle.copyWith(
        color: resolvedColor,
        fontSize: baseStyle.fontSize ?? fontSize,
        fontWeight: baseStyle.fontWeight ?? FontWeight.w500,
      ),
      borderRadius: borderRadius,
      backgroundColor: effectiveBg,
      scaleFactor: scaleFactor,
      backdropBlur: blur,
      child: itemsWidget,
    );
  }

  Widget _buildItems({
    required PopupGeometry geometry,
    required List<int> itemOrder,
    required Color highlightColor,
    required Color? highlightedTextColor,
    required double fontSize,
    required double highlightedFontSize,
    required KeyboardPopupTheme popupTheme,
    required TextStyle baseStyle,
    required Color resolvedColor,
  }) {
    return Column(
      children: List.generate(geometry.rowCount, (r) {
        final startIdx = r * geometry.itemsPerRow;

        return Row(
          // [PopupGeometry] maps display cells from physical left to right.
          // The popup is built in the app Overlay and would otherwise inherit
          // an RTL direction from the host, mirroring the grid against drag
          // hit-testing. Only this physical grid is LTR; labels and semantics
          // keep the ambient direction.
          textDirection: TextDirection.ltr,
          children: List.generate(geometry.itemsPerRow, (c) {
            // itemOrder always has exactly rows*cols entries, so every
            // display cell maps in bounds. -1 marks padding cells in
            // partially filled grids.
            final index = itemOrder[startIdx + c];

            if (index < 0 || index >= alternates.length) {
              return SizedBox(
                width: geometry.itemSize,
                height: geometry.itemSize,
              );
            }

            final alternate = alternates[index];
            final isHighlighted = index == highlightedIndex;
            final displayLabel = resolveAlternateDisplayLabel(
              alternate,
              isUpperCase: isUpperCase,
            );
            final semanticLabel = resolveAlternateSemanticLabel(
              alternate,
              isUpperCase: isUpperCase,
            );

            final itemFontSize = isHighlighted ? highlightedFontSize : fontSize;
            final itemColor = isHighlighted
                ? (highlightedTextColor ?? resolvedColor)
                : resolvedColor;

            // A builder replaces the cell's label; otherwise prefer an icon,
            // and scale text down so long labels never overflow their cell.
            final builder = alternate.labelBuilder;
            final Widget content = builder != null
                ? CustomKeyLabel(
                    builder: builder,
                    info: KeyLabelInfo(
                      color: itemColor,
                      scaleFactor: scaleFactor,
                      isUpperCase: isUpperCase,
                      surface: KeyLabelSurface.alternate,
                    ),
                  )
                : alternate.icon != null
                ? Icon(alternate.icon, color: itemColor, size: itemFontSize)
                : FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      displayLabel,
                      style: baseStyle.copyWith(
                        color: itemColor,
                        fontSize: itemFontSize,
                        fontWeight: isHighlighted
                            ? FontWeight.bold
                            : (baseStyle.fontWeight ?? FontWeight.w500),
                      ),
                    ),
                  );

            final cell = GestureDetector(
              key: Key('alternate_$index'),
              behavior: HitTestBehavior.opaque,
              onTap: onAlternateSelected != null
                  ? () => onAlternateSelected!(index)
                  : null,
              child: Semantics(
                container: true,
                // The item's resolved label is authoritative: the visible
                // glyph/icon must not contribute a second, redundant label.
                excludeSemantics: true,
                button: true,
                label: semanticLabel,
                onTap: onAlternateSelected != null
                    ? () => onAlternateSelected!(index)
                    : null,
                child: SizedBox(
                  width: geometry.itemSize,
                  height: geometry.itemSize,
                  child: Padding(
                    padding: EdgeInsets.all(4.0 * scaleFactor),
                    child: Transform.scale(
                      scale: isHighlighted ? 1.15 : 1.0,
                      child: Container(
                        decoration: BoxDecoration(
                          color: isHighlighted
                              ? highlightColor
                              : const Color(0x00000000),
                          shape: BoxShape.circle,
                        ),
                        child: Center(
                          child: Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: 4.0 * scaleFactor,
                            ),
                            child: content,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
            return KeyedSubtree(
              key: LayeredKeyboardWidgetKeys.alternateCell(index),
              child: cell,
            );
          }),
        );
      }),
    );
  }
}
