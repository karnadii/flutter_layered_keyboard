import 'dart:ui' show Offset;

import 'package:meta/meta.dart' show experimental;

import '../devices/engines/hat_switch_composer.dart';
import '../models/key_binding.dart';
import '../models/keyboard_action.dart';

/// One of the four directions of a directional sensor.
///
/// A sensor reports a direction for its drawing. [binding] is the arrow key
/// that points the same way.
///
/// Closed: a `switch` over every value needs no default case.
@experimental
enum SensorDirection {
  /// Towards the top of the sensor.
  up,

  /// Towards the bottom of the sensor.
  down,

  /// Towards the left edge.
  left,

  /// Towards the right edge.
  right;

  /// The arrow key that points this way.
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

  /// The direction of a D-pad button.
  static SensorDirection ofDPad(DPadDirection direction) => switch (direction) {
    DPadDirection.up => up,
    DPadDirection.down => down,
    DPadDirection.left => left,
    DPadDirection.right => right,
  };

  /// The 4-way sector of [offset], or null at the exact origin.
  ///
  /// The dominant axis wins, so a diagonal goes to the nearer of the two
  /// sectors it lies between.
  static SensorDirection? sectorOf(Offset offset) {
    if (offset.distanceSquared == 0) return null;
    if (offset.dx.abs() > offset.dy.abs()) {
      return offset.dx > 0 ? right : left;
    }
    return offset.dy > 0 ? down : up;
  }
}
