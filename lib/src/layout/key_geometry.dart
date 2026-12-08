import 'dart:ui' show Rect;

import 'package:flutter/foundation.dart';

import 'key_shape.dart';

/// Where one key is, once a keyboard layout is resolved.
///
/// All rectangles are relative to the top-left corner of the keyboard body.
@immutable
class KeyGeometry {
  /// Creates the geometry of one key.
  const KeyGeometry({
    required this.hitBounds,
    required this.keycap,
    required this.focusOrder,
    int? paintOrder,
    Rect? anchor,
    this.shape,
  }) : paintOrder = paintOrder ?? focusOrder,
       anchor = anchor ?? keycap;

  /// The touch target: the keycap plus its share of the gaps around it.
  ///
  /// Neighbouring hit bounds meet in the gaps, so they never overlap.
  final Rect hitBounds;

  /// The painted key, inside [hitBounds] by half a gap on each side.
  final Rect keycap;

  /// The outline to draw and touch, for a key that is not a plain rectangle.
  ///
  /// Null means [keycap] is enough. A plain rectangle keeps the whole
  /// [hitBounds] tappable; any other shape is touched through its outline.
  final KeyShape? shape;

  /// Where press and alternates popups attach.
  ///
  /// Defaults to [keycap]. A shaped key is anchored to the bounds of its
  /// outline instead, so a popup does not float over empty space.
  final Rect anchor;

  /// The position of the key in reading order, starting at zero.
  ///
  /// Rows, columns and grid cells are walked in their physical left-to-right,
  /// top-to-bottom order, so focus does not follow the app's text direction.
  /// A free canvas numbers its children by position even though it stacks
  /// them in list order.
  final int focusOrder;

  /// The stacking position of the key, from back to front.
  ///
  /// It equals [focusOrder] unless keys are placed freely: a free canvas
  /// stacks its children in list order while focus follows their position, so
  /// a key with a larger paint order covers one with a smaller value.
  final int paintOrder;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is KeyGeometry &&
          other.hitBounds == hitBounds &&
          other.keycap == keycap &&
          other.shape == shape &&
          other.anchor == anchor &&
          other.focusOrder == focusOrder &&
          other.paintOrder == paintOrder;

  @override
  int get hashCode =>
      Object.hash(hitBounds, keycap, shape, anchor, focusOrder, paintOrder);

  @override
  String toString() =>
      'KeyGeometry(hitBounds: $hitBounds, keycap: $keycap, '
      'anchor: $anchor, focusOrder: $focusOrder, paintOrder: $paintOrder)';
}
