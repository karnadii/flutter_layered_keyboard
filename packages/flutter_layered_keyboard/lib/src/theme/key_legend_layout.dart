import 'package:flutter/foundation.dart';

import '../models/key_legend.dart';

/// How a stacked key's two legends line up.
enum KeyLegendAlignment {
  /// Both legends start at the left edge.
  left,

  /// Both legends are centred.
  center,
}

/// Where a key's legends go when the key does not say.
///
/// A theme holds one as `KeyboardTheme.legendLayout`. The presets are
/// [KeyLegendLayout.phone] (the default), [KeyLegendLayout.topLeft],
/// [KeyLegendLayout.stacked] and [KeyLegendLayout.centered].
///
/// A binding's own `legends` are printed wherever the layout would put
/// something, and a binding's `primaryPosition` moves the primary legend.
@immutable
class KeyLegendLayout {
  /// Creates a layout with the given positions.
  ///
  /// [shiftedPosition] is where the shifted form of a key's character is
  /// printed when it is shown as its own legend. Null means it is not: the
  /// primary legend shows the shifted character while Shift is on, and the
  /// hint at [hintPosition] shows the other one.
  const KeyLegendLayout({
    this.primaryPosition = KeyLegendPosition.center,
    this.hintPosition = KeyLegendPosition.topRight,
    this.shiftedPosition,
    this.shiftedScale = 1,
  });

  /// The phone keyboard's layout, the default: the primary legend centred,
  /// and hints and alternates in the top-right corner.
  const KeyLegendLayout.phone() : this();

  /// The primary legend in the top-left corner, with hints at the top right.
  const KeyLegendLayout.topLeft()
    : this(primaryPosition: KeyLegendPosition.topLeft);

  /// The primary legend at the bottom, with the shifted form above it.
  ///
  /// With [align] left, both are at the left edge; with
  /// [KeyLegendAlignment.center], both are centred. No hint is shown.
  const KeyLegendLayout.stacked({
    KeyLegendAlignment align = KeyLegendAlignment.left,
  }) : this(
         primaryPosition: align == KeyLegendAlignment.left
             ? KeyLegendPosition.bottomLeft
             : KeyLegendPosition.bottomCenter,
         hintPosition: null,
         shiftedPosition: align == KeyLegendAlignment.left
             ? KeyLegendPosition.topLeft
             : KeyLegendPosition.topCenter,
       );

  /// The primary legend centred, with the shifted form above it, small.
  ///
  /// No hint is shown.
  const KeyLegendLayout.centered()
    : this(
        hintPosition: null,
        shiftedPosition: KeyLegendPosition.topCenter,
        shiftedScale: 0.7,
      );

  /// Where the primary legend sits.
  final KeyLegendPosition primaryPosition;

  /// Where hints, alternates and the other generated corner content sit.
  ///
  /// Null shows none.
  final KeyLegendPosition? hintPosition;

  /// Where a separate shifted legend sits, or null when there is none.
  final KeyLegendPosition? shiftedPosition;

  /// The size of the shifted legend relative to the theme's size there.
  final double shiftedScale;

  /// A copy with the given fields replaced. Null arguments change nothing.
  KeyLegendLayout copyWith({
    KeyLegendPosition? primaryPosition,
    KeyLegendPosition? hintPosition,
    KeyLegendPosition? shiftedPosition,
    double? shiftedScale,
  }) => KeyLegendLayout(
    primaryPosition: primaryPosition ?? this.primaryPosition,
    hintPosition: hintPosition ?? this.hintPosition,
    shiftedPosition: shiftedPosition ?? this.shiftedPosition,
    shiftedScale: shiftedScale ?? this.shiftedScale,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is KeyLegendLayout &&
          other.primaryPosition == primaryPosition &&
          other.hintPosition == hintPosition &&
          other.shiftedPosition == shiftedPosition &&
          other.shiftedScale == shiftedScale;

  @override
  int get hashCode =>
      Object.hash(primaryPosition, hintPosition, shiftedPosition, shiftedScale);

  @override
  String toString() =>
      'KeyLegendLayout(primary: ${primaryPosition.name}, '
      'hint: ${hintPosition?.name}, shifted: ${shiftedPosition?.name}, '
      'shiftedScale: $shiftedScale)';
}
