import 'package:flutter/widgets.dart';

import '../theme/keyboard_theme.dart';

/// What a [PressPopupBuilder] is told about the pressed key.
@immutable
final class PressPopupDetails {
  /// Creates the details of one press.
  const PressPopupDetails({
    required this.label,
    required this.theme,
    required this.keyRect,
    required this.scaleFactor,
    required this.isUpperCase,
  });

  /// The text on the pressed key.
  final String label;

  /// The theme of the pressed key.
  final KeyboardTheme theme;

  /// The visible keycap, in global coordinates.
  final Rect keyRect;

  /// The keyboard's current scale factor.
  final double scaleFactor;

  /// Whether Shift or Caps Lock is active.
  final bool isUpperCase;
}

/// Builds the preview shown above a pressed key.
///
/// The result is placed in the app's [Overlay], so it usually is a
/// [Positioned] near [PressPopupDetails.keyRect]. It never receives touches.
typedef PressPopupBuilder =
    Widget Function(BuildContext context, PressPopupDetails details);

/// Widget keys the keyboard puts on its popups, for tests and tooling.
abstract final class LayeredKeyboardWidgetKeys {
  /// The preview above a pressed key.
  static const pressPopup = ValueKey<String>('layered_keyboard.press_popup');

  /// The long-press alternates popup.
  static const alternatesPopup = ValueKey<String>(
    'layered_keyboard.alternates_popup',
  );

  /// The outlined copy of the pressed key, shown when
  /// `KeyboardPopupTheme.shouldHighlightSourceKey` is set.
  static const sourceKeyHighlight = ValueKey<String>(
    'layered_keyboard.source_key_highlight',
  );

  /// The arc of actions of an open radial menu.
  static const radialMenu = ValueKey<String>('layered_keyboard.radial_menu');

  /// The cell of item [index] in an open radial menu.
  static ValueKey<String> radialMenuItem(int index) =>
      ValueKey<String>('layered_keyboard.radial_menu.item.$index');

  /// The cell of the alternate at [index] in `KeyBinding.alternates`.
  static ValueKey<String> alternateCell(int index) =>
      ValueKey<String>('layered_keyboard.alternates_popup.cell.$index');
}
