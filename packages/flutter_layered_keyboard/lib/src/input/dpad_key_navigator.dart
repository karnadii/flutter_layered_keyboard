import 'dart:ui' show Rect;

import 'package:flutter/widgets.dart' show TraversalDirection;

import '../layout/key_geometry.dart';

/// Moves a virtual D-pad focus across the keys of one layer.
///
/// `LayeredKeyboardInput` uses it to turn arrow keys into key navigation
/// while the text field keeps focus. It is pure geometry: the keys are the
/// current layer's resolved [KeyGeometry], already filtered to the slots
/// that have a binding, so it can be tested without a widget tree.
class DpadKeyNavigator {
  const DpadKeyNavigator._();

  /// The slot of the first navigable key of [keys], in reading order.
  ///
  /// Returns null when [keys] is empty.
  static String? initialSlot(List<KeyGeometry> keys) {
    KeyGeometry? first;
    for (final key in keys) {
      if (key.slotId == null) continue;
      if (first == null || key.focusOrder < first.focusOrder) first = key;
    }
    return first?.slotId;
  }

  /// The slot [direction] leads to from [currentSlotId], or null.
  ///
  /// With no [currentSlotId], or one that is not in [keys], it returns
  /// [initialSlot]. A key is a candidate only when its centre lies in
  /// [direction] of the current key's centre. Candidates are scored by their
  /// distance along the direction plus a heavier weight on their distance
  /// across it, so moving up or down stays in the same column and moving
  /// left or right stays in the same row; a candidate overlapping the
  /// current key across the direction wins over one that does not.
  ///
  /// When no key lies in [direction], it stays on [currentSlotId].
  static String? move(
    List<KeyGeometry> keys,
    String? currentSlotId,
    TraversalDirection direction,
  ) {
    if (currentSlotId == null) return initialSlot(keys);
    KeyGeometry? current;
    for (final key in keys) {
      if (key.slotId == currentSlotId) {
        current = key;
        break;
      }
    }
    if (current == null) return initialSlot(keys);

    final center = current.bounds.center;
    KeyGeometry? best;
    var bestIsOverlapping = false;
    var bestScore = double.infinity;
    for (final key in keys) {
      if (identical(key, current) || key.slotId == null) continue;
      final delta = key.bounds.center - center;
      final double primary;
      final double cross;
      switch (direction) {
        case TraversalDirection.left:
          primary = -delta.dx;
          cross = delta.dy.abs();
        case TraversalDirection.right:
          primary = delta.dx;
          cross = delta.dy.abs();
        case TraversalDirection.up:
          primary = -delta.dy;
          cross = delta.dx.abs();
        case TraversalDirection.down:
          primary = delta.dy;
          cross = delta.dx.abs();
      }
      if (primary <= 0) continue;
      final isOverlapping = _overlapsCrossBand(
        current.bounds,
        key.bounds,
        direction,
      );
      final score = primary + (isOverlapping ? 0 : 2.5 * cross);
      final isBetter =
          (isOverlapping && !bestIsOverlapping) ||
          (isOverlapping == bestIsOverlapping && score < bestScore);
      if (!isBetter) continue;
      best = key;
      bestIsOverlapping = isOverlapping;
      bestScore = score;
    }
    return best?.slotId ?? currentSlotId;
  }

  /// Whether [a] and [b] share space across [direction].
  ///
  /// Left and right moves compare the keys' vertical extents, up and down
  /// moves their horizontal ones.
  static bool _overlapsCrossBand(
    Rect a,
    Rect b,
    TraversalDirection direction,
  ) => switch (direction) {
    TraversalDirection.left ||
    TraversalDirection.right => a.top < b.bottom && b.top < a.bottom,
    TraversalDirection.up ||
    TraversalDirection.down => a.left < b.right && b.left < a.right,
  };
}
