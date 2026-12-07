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
    );

    final selectionRadius =
        ((geometry.itemSize - 8.0 * scaleFactor) / 2) * 1.15;
    final borderRadius =
        theme.popup?.borderRadius ??
        BorderRadius.circular(selectionRadius + geometry.popupPadding);

    final fontSize = 22 * scaleFactor;
    final popupTheme = theme.effectivePopup;

    final baseStyle = popupTheme.textStyle ?? const TextStyle();
    final resolvedTextStyle = baseStyle.copyWith(
      color: baseStyle.color ?? popupTheme.textColor ?? theme.textColor,
      fontSize: baseStyle.fontSize ?? fontSize,
      fontWeight: baseStyle.fontWeight ?? FontWeight.w600,
    );

    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 45);

    final blur = popupTheme.backdropBlur ?? 0;
    final effectiveBg = popupTheme.backgroundColor ?? theme.keyColor;

    final double borderExtra = blur > 0 ? 2.0 : 0.0;

    final builder = labelBuilder;
    return AnimatedPopupShell(
      key: LayeredKeyboardWidgetKeys.pressPopup,
      ignorePointer: true,
      geometry: geometry,
      borderExtra: borderExtra,
      duration: duration,
      textStyle: resolvedTextStyle,
      borderRadius: borderRadius,
      backgroundColor: effectiveBg,
      scaleFactor: scaleFactor,
      backdropBlur: blur,
      child: SizedBox(
        width: geometry.itemSize,
        height: geometry.itemSize,
        child: Center(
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
