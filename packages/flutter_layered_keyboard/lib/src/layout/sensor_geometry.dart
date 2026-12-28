import 'dart:math' as math;
import 'dart:ui' show Offset, Path, Rect;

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
final class SensorGeometry {
  /// Creates the geometry of one sensor.
  const SensorGeometry({
    required this.bounds,
    required this.paintOrder,
    this.shape,
    this.faceInset = EdgeInsets.zero,
    this.isKeySized = false,
    this.isFloating = false,
    this.rotation = 0,
    this.isLabelUpright = false,
  });

  /// The area the sensor covers, in its unrotated frame.
  ///
  /// A turned sensor is touched and painted through [toLocal] and
  /// [rotatedBounds]; contacts reach its engine in this frame, so its
  /// "up" is its own up.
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

  /// How far the sensor turns, in radians clockwise about [center].
  ///
  /// Zero is an upright sensor, and every other value is then exactly what
  /// an unrotated sensor's is.
  final double rotation;

  /// Whether the sensor's label stays upright while it turns.
  ///
  /// The face turns by [rotation] either way; with this set, the face is
  /// counter-rotated about [center] so its label reads upright.
  final bool isLabelUpright;

  /// The centre of [bounds]. The sensor turns about this point.
  Offset get center => bounds.center;

  /// The axis-aligned bounds of the rotated [bounds].
  ///
  /// An upright sensor's rotated bounds are its [bounds].
  Rect get rotatedBounds {
    if (rotation == 0) return bounds;
    final corners = [
      bounds.topLeft,
      bounds.topRight,
      bounds.bottomRight,
      bounds.bottomLeft,
    ];
    var left = double.infinity;
    var top = double.infinity;
    var right = double.negativeInfinity;
    var bottom = double.negativeInfinity;
    for (final corner in corners) {
      final turned = toBody(corner);
      left = math.min(left, turned.dx);
      top = math.min(top, turned.dy);
      right = math.max(right, turned.dx);
      bottom = math.max(bottom, turned.dy);
    }
    return Rect.fromLTRB(left, top, right, bottom);
  }

  /// [point] in body coordinates, turned by [rotation] about [center].
  Offset toBody(Offset point) {
    if (rotation == 0) return point;
    final cos = math.cos(rotation);
    final sin = math.sin(rotation);
    final offset = point - center;
    return center +
        Offset(
          offset.dx * cos - offset.dy * sin,
          offset.dx * sin + offset.dy * cos,
        );
  }

  /// [point] in body coordinates, in this sensor's unrotated frame.
  ///
  /// This is the inverse of [toBody].
  Offset toLocal(Offset point) {
    if (rotation == 0) return point;
    final cos = math.cos(rotation);
    final sin = math.sin(rotation);
    final offset = point - center;
    return center +
        Offset(
          offset.dx * cos + offset.dy * sin,
          -offset.dx * sin + offset.dy * cos,
        );
  }

  /// The sensor's outline in body coordinates, after rotation.
  Path get outlinePath {
    final shape = this.shape;
    final local = (shape == null || shape is RectangleKeyShape)
        ? (Path()..addRect(bounds))
        : shape.pathFor(bounds);
    if (rotation == 0) return local;
    final cos = math.cos(rotation);
    final sin = math.sin(rotation);
    final tx = center.dx - (cos * center.dx - sin * center.dy);
    final ty = center.dy - (sin * center.dx + cos * center.dy);
    return local.transform(
      Float64List.fromList([
        cos, sin, 0, 0, //
        -sin, cos, 0, 0,
        0, 0, 1, 0,
        tx, ty, 0, 1,
      ]),
    );
  }

  /// Whether [position], in body coordinates, is inside the sensor's
  /// outline.
  bool contains(Offset position) {
    final local = toLocal(position);
    final shape = this.shape;
    if (shape == null || shape is RectangleKeyShape) {
      return bounds.contains(local);
    }
    return shape.contains(bounds, local);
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
          other.paintOrder == paintOrder &&
          other.rotation == rotation &&
          other.isLabelUpright == isLabelUpright;

  @override
  int get hashCode => Object.hash(
    bounds,
    shape,
    faceInset,
    isKeySized,
    isFloating,
    paintOrder,
    rotation,
    isLabelUpright,
  );

  @override
  String toString() =>
      'SensorGeometry(bounds: $bounds, paintOrder: $paintOrder'
      '${shape == null ? '' : ', shape: $shape'}'
      '${rotation == 0 ? '' : ', rotation: $rotation'})';
}
