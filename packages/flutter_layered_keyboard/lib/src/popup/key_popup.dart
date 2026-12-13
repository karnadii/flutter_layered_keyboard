import 'package:flutter/widgets.dart';

import '../models/key_label_builder.dart';
import '../theme/keyboard_theme.dart';
import '../widgets/custom_key_label.dart';
import 'popup_container.dart';
import 'popup_geometry.dart';
import 'popup_host_space.dart';
import 'popup_types.dart';

/// The preview bubble above a pressed key.
class KeyPopup extends StatelessWidget {
  /// Creates a [KeyPopup].
  const KeyPopup({
    super.key,
    required this.label,
    required this.theme,
    required this.keyGlobalOffset,
    required this.keySize,
    this.scaleFactor = 1.0,
    this.labelBuilder,
    this.isUpperCase = false,
    this.isAlternate = false,
  });

  /// The text to display in the popup.
  final String label;

  /// The theme used for styling the popup.
  final KeyboardTheme theme;

  /// The global offset of the key that triggered this popup.
  final Offset keyGlobalOffset;

  /// The size of the key that triggered this popup.
  final Size keySize;

  /// Scale factor from the keyboard for responsive sizing.
  final double scaleFactor;

  /// Draws custom content in place of [label].
  final KeyLabelBuilder? labelBuilder;

  /// Whether Shift or Caps Lock is active, passed to [labelBuilder].
  final bool isUpperCase;

  /// Whether this previews the alternate that a slide down types.
  final bool isAlternate;

  @override
  Widget build(BuildContext context) {
    final host = resolvePopupHost(context);
    final geometry = PopupGeometry(
      keySize: keySize,
      keyGlobalOffset: keyGlobalOffset - host.origin,
      screenWidth: host.size.width,
      screenHeight: host.size.height,
      itemCount: 1,
      scaleFactor: scaleFactor,
      topInset: host.topInset,
      itemScale: theme.popup?.itemScale ?? PopupGeometry.defaultItemScale,
      minItemSize: theme.popup?.minItemSize ?? PopupGeometry.defaultMinItemSize,
      padding: theme.popup?.padding ?? PopupGeometry.defaultPadding,
      screenMargin:
          theme.popup?.screenMargin ?? PopupGeometry.defaultScreenMargin,
    );

    final borderRadius =
        theme.popup?.borderRadius ??
        BorderRadius.circular(geometry.cornerRadius);

    final fontSize = 22 * scaleFactor;
    final popupTheme = theme.effectivePopup;

    // The popup previews the key's own label, so it is lettered in
    // the key font unless the popup style sets a family of its own.
    final baseStyle = (popupTheme.textStyle ?? const TextStyle()).copyWith(
      fontFamily:
          popupTheme.textStyle?.fontFamily ?? theme.keyTextStyle?.fontFamily,
      fontFamilyFallback:
          popupTheme.textStyle?.fontFamilyFallback ??
          theme.keyTextStyle?.fontFamilyFallback,
    );
    final resolvedTextStyle = baseStyle.copyWith(
      color: baseStyle.color ?? popupTheme.textColor ?? theme.textColor,
      fontSize: baseStyle.fontSize ?? fontSize,
      fontWeight: baseStyle.fontWeight ?? FontWeight.w600,
    );

    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : theme.effectiveMotion.popupShowDuration ??
              const Duration(milliseconds: 45);

    final blur = popupTheme.backdropBlur ?? 0;
    final effectiveBg = popupTheme.backgroundColor ?? theme.keyColor;

    final builder = labelBuilder;
    return AnimatedPopupShell(
      key: LayeredKeyboardWidgetKeys.pressPopup,
      shouldIgnorePointer: true,
      geometry: geometry,
      duration: duration,
      textStyle: resolvedTextStyle,
      borderRadius: borderRadius,
      backgroundColor: effectiveBg,
      scaleFactor: scaleFactor,
      backdropBlur: blur,
      child: SizedBox(
        width: geometry.itemSize,
        height: geometry.itemSize,
        child: _RollingLabel(
          // Another key's preview appears at once.
          key: ValueKey(keyGlobalOffset),
          isAlternate: isAlternate,
          child: builder == null
              ? FittedBox(fit: BoxFit.scaleDown, child: Text(label))
              : ExcludeSemantics(
                  child: CustomKeyLabel(
                    builder: builder,
                    info: KeyLabelInfo(
                      color: resolvedTextStyle.color!,
                      scaleFactor: scaleFactor,
                      isUpperCase: isUpperCase,
                      surface: KeyLabelSurface.pressPopup,
                    ),
                  ),
                ),
        ),
      ),
    );
  }
}

/// Rolls the alternate in from above as the key's label leaves below, and back
/// again.
class _RollingLabel extends StatelessWidget {
  const _RollingLabel({
    super.key,
    required this.isAlternate,
    required this.child,
  });

  final bool isAlternate;
  final Widget child;

  @override
  Widget build(BuildContext context) => ClipRect(
    child: AnimatedSwitcher(
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 130),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      transitionBuilder: (child, animation) => SlideTransition(
        position: Tween<Offset>(
          begin: Offset(0, child.key == const ValueKey(true) ? -0.7 : 0.7),
          end: Offset.zero,
        ).animate(animation),
        child: FadeTransition(opacity: animation, child: child),
      ),
      child: Center(key: ValueKey(isAlternate), child: child),
    ),
  );
}
