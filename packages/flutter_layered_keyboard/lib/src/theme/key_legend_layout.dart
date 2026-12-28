import 'package:flutter/foundation.dart';

import '../models/key_legend.dart';

/// Marks a `copyWith` argument as not given, so a nullable field whose
/// null means something can be cleared by passing null explicitly.
const Object _unset = Object();

/// How a stacked key's two legends line up.
///
/// A minor release may add values: end a `switch` with a default case.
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
final class KeyLegendLayout {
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
    this.primaryScale = 1,
    this.isPrinted = false,
    this.edgeInset,
  }) : assert(
         shiftedScale > 0 && primaryScale > 0,
         'Legend scales must be positive',
       ),
       assert(
         edgeInset == null || (edgeInset >= 0 && edgeInset < 0.5),
         'edgeInset is a fraction of the keycap, from 0 up to 0.5',
       );

  /// The phone keyboard's layout, the default: the primary legend centred,
  /// and hints and alternates in the top-right corner.
  const KeyLegendLayout.phone() : this();

  /// The primary legend in the top-left corner, printed as on a physical
  /// keycap, with hints at the top right.
  const KeyLegendLayout.topLeft()
    : this(
        primaryPosition: KeyLegendPosition.topLeft,
        primaryScale: 0.75,
        isPrinted: true,
        edgeInset: 0.16,
      );

  /// The primary legend at the bottom, with the shifted form above it at
  /// the same size, printed as on a physical keycap: `!` over `1`.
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
         primaryScale: 0.72,
         isPrinted: true,
         edgeInset: 0.16,
       );

  /// The primary legend centred, with the shifted form above it, smaller,
  /// printed as on a physical keycap.
  ///
  /// No hint is shown.
  const KeyLegendLayout.centered()
    : this(
        hintPosition: null,
        shiftedPosition: KeyLegendPosition.topCenter,
        shiftedScale: 0.62,
        primaryScale: 0.85,
        isPrinted: true,
        edgeInset: 0.12,
      );

  /// Where the primary legend sits.
  final KeyLegendPosition primaryPosition;

  /// Where hints, alternates and the other generated corner content sit.
  ///
  /// Null shows none.
  final KeyLegendPosition? hintPosition;

  /// Where a separate shifted legend sits, or null when there is none.
  final KeyLegendPosition? shiftedPosition;

  /// The size of a separate shifted legend relative to the primary
  /// legend's text.
  final double shiftedScale;

  /// The size of the primary legend relative to the theme's key text and
  /// icons.
  ///
  /// The physical presets print smaller than a phone keyboard, so the
  /// legends sit in the keycap's corners with room around them.
  final double primaryScale;

  /// Whether legends stay as printed on a physical keycap.
  ///
  /// A printed legend does not change with Shift: `1` stays `1` with `!`
  /// above it, and a letter is printed once, in upper case. The Shift key
  /// still shows its state. False, the phone default, swaps the primary
  /// legend to its shifted form while Shift is on.
  final bool isPrinted;

  /// The distance of edge legends from the keycap's edges, as a fraction
  /// of its shorter side, or null for the phone keyboard's tight corner
  /// inset.
  ///
  /// A fraction keeps the margin in proportion on keys of every size.
  final double? edgeInset;

  /// A copy with the given fields replaced.
  ///
  /// [hintPosition], [shiftedPosition] and [edgeInset] may be cleared by
  /// passing null: omitted arguments keep the current value, an explicit
  /// null clears.
  KeyLegendLayout copyWith({
    KeyLegendPosition? primaryPosition,
    Object? hintPosition = _unset,
    Object? shiftedPosition = _unset,
    double? shiftedScale,
    double? primaryScale,
    bool? isPrinted,
    Object? edgeInset = _unset,
  }) => KeyLegendLayout(
    primaryPosition: primaryPosition ?? this.primaryPosition,
    hintPosition: identical(hintPosition, _unset)
        ? this.hintPosition
        : hintPosition as KeyLegendPosition?,
    shiftedPosition: identical(shiftedPosition, _unset)
        ? this.shiftedPosition
        : shiftedPosition as KeyLegendPosition?,
    shiftedScale: shiftedScale ?? this.shiftedScale,
    primaryScale: primaryScale ?? this.primaryScale,
    isPrinted: isPrinted ?? this.isPrinted,
    edgeInset: identical(edgeInset, _unset)
        ? this.edgeInset
        : (edgeInset as num?)?.toDouble(),
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is KeyLegendLayout &&
          other.primaryPosition == primaryPosition &&
          other.hintPosition == hintPosition &&
          other.shiftedPosition == shiftedPosition &&
          other.shiftedScale == shiftedScale &&
          other.primaryScale == primaryScale &&
          other.isPrinted == isPrinted &&
          other.edgeInset == edgeInset;

  @override
  int get hashCode => Object.hash(
    primaryPosition,
    hintPosition,
    shiftedPosition,
    shiftedScale,
    primaryScale,
    isPrinted,
    edgeInset,
  );

  @override
  String toString() =>
      'KeyLegendLayout(primary: ${primaryPosition.name}, '
      'hint: ${hintPosition?.name}, shifted: ${shiftedPosition?.name}, '
      'shiftedScale: $shiftedScale, primaryScale: $primaryScale, '
      'isPrinted: $isPrinted, edgeInset: $edgeInset)';
}
