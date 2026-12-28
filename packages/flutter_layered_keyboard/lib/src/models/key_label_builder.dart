import 'package:flutter/foundation.dart';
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
/// KeyBinding(
///   action: const KeyboardAction.custom('sqrt'),
///   semanticLabel: 'Square root',
///   labelBuilder: (context, info) =>
///       Math(r'\sqrt{x}', color: info.color, fontSize: 18 * info.scaleFactor),
/// )
/// ```
typedef KeyLabelBuilder =
    Widget Function(BuildContext context, KeyLabelInfo info);

/// Builds a label drawing [left] big in the left half of its surface
/// and [right] small in the right half, such as a dial pad's `2` with
/// `ABC` beside it.
///
/// Sizes follow [KeyLabelInfo.scaleFactor] and large text is clamped,
/// so the pair fits the halves it is given. On popup surfaces only
/// [left] is drawn, at the size a plain label would be.
@internal
KeyLabelBuilder leftRightLabel(String left, String right) {
  return (context, info) {
    final scale = info.scaleFactor;
    final scaler = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.2);
    Text big(String text) => Text(
      text,
      maxLines: 1,
      softWrap: false,
      textAlign: TextAlign.center,
      textScaler: scaler,
      style: TextStyle(color: info.color, fontSize: 20 * scale, height: 1),
    );
    if (info.surface != KeyLabelSurface.key) return big(left);
    return Row(
      children: [
        Expanded(child: big(left)),
        Expanded(
          child: Text(
            right,
            maxLines: 1,
            softWrap: false,
            textAlign: TextAlign.center,
            textScaler: scaler,
            style: TextStyle(
              color: info.color,
              fontSize: 11 * scale,
              height: 1,
            ),
          ),
        ),
      ],
    );
  };
}

/// Where a [KeyLabelBuilder] is drawing.
///
/// A minor release may add values: end a `switch` with a default case.
enum KeyLabelSurface {
  /// On the keycap.
  key,

  /// In a printed legend on the keycap, such as the corner hint.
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
final class KeyLabelInfo {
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
