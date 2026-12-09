import 'dart:ui' show Offset;

import 'package:flutter/foundation.dart';

import '../models/key_binding.dart';
import '../models/keyboard_action.dart';

/// One of the four directions of a directional region.
///
/// A region reports a direction for its drawing, and types the matching arrow
/// key through [binding].
@internal
enum RegionDirection {
  /// Towards the top of the region.
  up,

  /// Towards the bottom of the region.
  down,

  /// Towards the left edge.
  left,

  /// Towards the right edge.
  right;

  /// The arrow key this direction types.
  KeyBinding get binding => switch (this) {
    up => const KeyBinding(action: KeyboardAction.arrowUp(), label: '↑'),
    down => const KeyBinding(action: KeyboardAction.arrowDown(), label: '↓'),
    left => const KeyBinding(action: KeyboardAction.arrowLeft(), label: '←'),
    right => const KeyBinding(action: KeyboardAction.arrowRight(), label: '→'),
  };

  /// The spoken name of this direction.
  String get semanticLabel => switch (this) {
    up => 'Up',
    down => 'Down',
    left => 'Left',
    right => 'Right',
  };

  /// The 4-way sector of [offset], or null at the exact origin.
  ///
  /// The dominant axis wins, so a diagonal goes to the nearer of the two
  /// sectors it lies between.
  static RegionDirection? sectorOf(Offset offset) {
    if (offset.distanceSquared == 0) return null;
    if (offset.dx.abs() > offset.dy.abs()) {
      return offset.dx > 0 ? right : left;
    }
    return offset.dy > 0 ? down : up;
  }
}
