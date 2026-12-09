import 'dart:ui' show Offset, Rect;

import 'package:flutter/foundation.dart';

import 'key_shape.dart';

/// Where one region is, once a keyboard layout is resolved.
///
/// A region is a non-key touch area. Unlike a key it has no keycap inset and
/// no focus: [bounds] is both what is painted and what is touched, and
/// [paintOrder] decides which child wins where regions and keys overlap.
///
/// All rectangles are relative to the top-left corner of the keyboard body.
@immutable
class RegionGeometry {
  /// Creates the geometry of one region.
  const RegionGeometry({
    required this.bounds,
    required this.paintOrder,
    this.shape,
    this.isFloating = false,
  });

  /// The area the region covers.
  final Rect bounds;

  /// The outline to draw and touch, for a region that is not a plain
  /// rectangle.
  ///
  /// Null means [bounds] is enough.
  final KeyShape? shape;

  /// Whether the region floats between keys that are cut around it.
  final bool isFloating;

  /// The stacking position of the region, from back to front.
  ///
  /// It shares one sequence with the paint order of keys and scroll strips, so
  /// a region placed after a key on a canvas covers it and wins the touch
  /// there, and one placed before it does not.
  final int paintOrder;

  /// Whether [position] is inside the region's outline.
  bool contains(Offset position) {
    final shape = this.shape;
    if (shape == null || shape is RectangleKeyShape) {
      return bounds.contains(position);
    }
    return shape.contains(bounds, position);
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is RegionGeometry &&
          other.bounds == bounds &&
          other.shape == shape &&
          other.isFloating == isFloating &&
          other.paintOrder == paintOrder;

  @override
  int get hashCode => Object.hash(bounds, shape, isFloating, paintOrder);

  @override
  String toString() =>
      'RegionGeometry(bounds: $bounds, paintOrder: $paintOrder'
      '${shape == null ? '' : ', shape: $shape'})';
}
