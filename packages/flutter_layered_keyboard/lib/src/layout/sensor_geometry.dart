import 'dart:ui' show Offset, Rect;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show EdgeInsets;

import 'key_shape.dart';

/// Where one sensor is, once a keyboard layout is resolved.
///
/// A sensor is a non-key touch area without focus. [bounds] is what is touched,
/// and also what is painted unless [faceInset] leaves room around it.
/// [paintOrder] decides which child wins where sensors and keys overlap.
///
/// All rectangles are relative to the top-left corner of the keyboard body.
@immutable
class SensorGeometry {
  /// Creates the geometry of one sensor.
  const SensorGeometry({
    required this.bounds,
    required this.paintOrder,
    this.shape,
    this.faceInset = EdgeInsets.zero,
    this.isKeySized = false,
    this.isFloating = false,
  });

  /// The area the sensor covers.
  final Rect bounds;

  /// The outline to draw and touch, for a sensor that is not a plain
  /// rectangle.
  ///
  /// Null means [bounds] is enough.
  final KeyShape? shape;

  /// The room left around the painted face inside [bounds].
  ///
  /// It is the keycap inset of a key-sized sensor, and zero for the others.
  final EdgeInsets faceInset;

  /// Whether the sensor stands among keys and looks like one of them.
  final bool isKeySized;

  /// Whether the sensor floats between keys that are cut around it.
  final bool isFloating;

  /// The stacking position of the sensor, from back to front.
  ///
  /// It shares one sequence with the paint order of keys and scroll strips, so
  /// a sensor placed after a key on a canvas covers it and wins the touch
  /// there, and one placed before it does not.
  final int paintOrder;

  /// Whether [position] is inside the sensor's outline.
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
      other is SensorGeometry &&
          other.bounds == bounds &&
          other.shape == shape &&
          other.faceInset == faceInset &&
          other.isKeySized == isKeySized &&
          other.isFloating == isFloating &&
          other.paintOrder == paintOrder;

  @override
  int get hashCode =>
      Object.hash(bounds, shape, faceInset, isKeySized, isFloating, paintOrder);

  @override
  String toString() =>
      'SensorGeometry(bounds: $bounds, paintOrder: $paintOrder'
      '${shape == null ? '' : ', shape: $shape'})';
}
