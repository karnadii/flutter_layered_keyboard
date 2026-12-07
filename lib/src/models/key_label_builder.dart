import 'package:flutter/widgets.dart';

/// Builds custom content for a key, such as a typeset formula or an image.
///
/// The widget replaces the text or icon label. It gets the constraints of the
/// surface it draws on and is not resized, so wrap content that may be too
/// large in a [FittedBox]. Only a corner hint is scaled down for you.
///
/// Screen readers skip the widget, so set the key's or alternate's
/// `semanticLabel`.
///
/// A keymap compares builders by identity. Build keymaps once (for example in
/// a `final` field) or pass top-level functions, rather than creating them in
/// every `build`.
///
/// ```dart
/// KeyDefinition(
///   action: const KeyboardAction.custom('sqrt'),
///   semanticLabel: 'Square root',
///   labelBuilder: (context, info) =>
///       Math(r'\sqrt{x}', color: info.color, fontSize: 18 * info.scaleFactor),
/// )
/// ```
typedef KeyLabelBuilder = Widget Function(
  BuildContext context,
  KeyLabelInfo info,
);

/// Where a [KeyLabelBuilder] is drawing.
enum KeyLabelSurface {
  /// On the keycap.
  key,

  /// In the top-right corner hint.
  hint,

  /// In the preview shown above a pressed key.
  pressPopup,

  /// In a cell of the long-press alternates popup.
  alternate,

  /// On the copy of the source key drawn while its alternates are open.
  sourceHighlight,
}

/// How a [KeyLabelBuilder] should draw.
///
/// The ambient [DefaultTextStyle] and [IconTheme] already carry [color], so
/// plain text and icons need no styling of their own.
@immutable
class KeyLabelInfo {
  /// Creates the information passed to a key label builder.
  const KeyLabelInfo({
    required this.color,
    required this.scaleFactor,
    required this.isUpperCase,
    this.surface = KeyLabelSurface.key,
  });

  /// The text color resolved from the theme for this surface.
  final Color color;

  /// The keyboard's current scale factor.
  final double scaleFactor;

  /// Whether Shift or Caps Lock is active.
  final bool isUpperCase;

  /// The place being drawn.
  final KeyLabelSurface surface;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is KeyLabelInfo &&
          other.color == color &&
          other.scaleFactor == scaleFactor &&
          other.isUpperCase == isUpperCase &&
          other.surface == surface;

  @override
  int get hashCode => Object.hash(color, scaleFactor, isUpperCase, surface);

  @override
  String toString() =>
      'KeyLabelInfo(color: $color, scaleFactor: $scaleFactor, '
      'isUpperCase: $isUpperCase, surface: ${surface.name})';
}
