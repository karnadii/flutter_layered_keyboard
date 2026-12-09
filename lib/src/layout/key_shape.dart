import 'dart:math' as math;
import 'dart:ui' show Offset, Path, Radius, Rect, RRect;

import 'package:flutter/foundation.dart';

/// The outline of a key.
///
/// A shape is geometry, not a binding: it belongs to a key slot and is
/// resolved into the key's geometry. It is drawn inside the keycap and decides
/// where the key can be touched.
///
/// Every shape builds its path from the rectangle it is given, so the same
/// shape works in the key's local coordinates and in the keyboard body's.
/// Built-in shapes compare by value; a custom shape compares by the identity
/// of its builder.
///
/// ```dart
/// const KeySlot(KeyId('a'), shape: KeyShape.ellipse());
/// ```
@immutable
sealed class KeyShape {
  /// Creates a shape.
  const KeyShape();

  /// A plain rectangle, drawn with the theme's corner radius.
  ///
  /// It keeps the whole key cell tappable, like a key without a shape.
  const factory KeyShape.rectangle() = RectangleKeyShape;

  /// A rounded rectangle.
  ///
  /// [radius] is a fraction of the keycap's shorter side, so it follows the key
  /// size. It defaults to 0.25; values above 0.5 are clamped to a stadium.
  const factory KeyShape.roundedRectangle({double radius}) =
      RoundedRectangleKeyShape;

  /// An ellipse fitted to the keycap: a circle on a square key.
  const factory KeyShape.ellipse() = EllipseKeyShape;

  /// A stadium: a rounded rectangle with semicircular ends.
  const factory KeyShape.stadium() = StadiumKeyShape;

  /// The shape [builder] draws inside the keycap rectangle it is given.
  ///
  /// The builder should return a closed path inside that rectangle. It runs
  /// whenever the key paints or is touched, so it should be cheap and not
  /// depend on anything but the rectangle.
  const factory KeyShape.custom(Path Function(Rect keycap) builder) =
      CustomKeyShape;

  /// The outline of this shape inside [keycap].
  ///
  /// The path uses [keycap]'s coordinate space and stays inside it.
  Path pathFor(Rect keycap);

  /// Whether [point] is inside this shape in [keycap]'s coordinate space.
  bool contains(Rect keycap, Offset point) => pathFor(keycap).contains(point);
}

/// A plain rectangle.
final class RectangleKeyShape extends KeyShape {
  /// Creates a plain rectangle.
  const RectangleKeyShape();

  @override
  Path pathFor(Rect keycap) => Path()..addRect(keycap);

  @override
  bool operator ==(Object other) => other is RectangleKeyShape;

  @override
  int get hashCode => (RectangleKeyShape).hashCode;

  @override
  String toString() => 'KeyShape.rectangle()';
}

/// A rounded rectangle whose radius is a fraction of its shorter side.
final class RoundedRectangleKeyShape extends KeyShape {
  /// Creates a rounded rectangle with [radius] as a fraction of the shorter
  /// side.
  const RoundedRectangleKeyShape({this.radius = 0.25})
    : assert(radius >= 0, 'radius must not be negative');

  /// The corner radius as a fraction of the shorter side, from 0 to 0.5.
  final double radius;

  @override
  Path pathFor(Rect keycap) {
    final shortest = math.min(keycap.width, keycap.height);
    final corner = (radius * shortest).clamp(0.0, shortest / 2);
    return Path()
      ..addRRect(RRect.fromRectAndRadius(keycap, Radius.circular(corner)));
  }

  @override
  bool operator ==(Object other) =>
      other is RoundedRectangleKeyShape && other.radius == radius;

  @override
  int get hashCode => Object.hash(RoundedRectangleKeyShape, radius);

  @override
  String toString() => 'KeyShape.roundedRectangle(radius: $radius)';
}

/// An ellipse fitted to the keycap.
final class EllipseKeyShape extends KeyShape {
  /// Creates an ellipse.
  const EllipseKeyShape();

  @override
  Path pathFor(Rect keycap) => Path()..addOval(keycap);

  @override
  bool operator ==(Object other) => other is EllipseKeyShape;

  @override
  int get hashCode => (EllipseKeyShape).hashCode;

  @override
  String toString() => 'KeyShape.ellipse()';
}

/// A stadium: a rounded rectangle with semicircular ends.
final class StadiumKeyShape extends KeyShape {
  /// Creates a stadium.
  const StadiumKeyShape();

  @override
  Path pathFor(Rect keycap) {
    final radius = math.min(keycap.width, keycap.height) / 2;
    return Path()
      ..addRRect(RRect.fromRectAndRadius(keycap, Radius.circular(radius)));
  }

  @override
  bool operator ==(Object other) => other is StadiumKeyShape;

  @override
  int get hashCode => (StadiumKeyShape).hashCode;

  @override
  String toString() => 'KeyShape.stadium()';
}

/// A shape built by a function.
final class CustomKeyShape extends KeyShape {
  /// Creates a shape from [builder].
  const CustomKeyShape(this.builder);

  /// Builds the outline for a keycap rectangle.
  final Path Function(Rect keycap) builder;

  @override
  Path pathFor(Rect keycap) => builder(keycap);

  @override
  bool operator ==(Object other) =>
      other is CustomKeyShape && other.builder == builder;

  @override
  int get hashCode => Object.hash(CustomKeyShape, builder);

  @override
  String toString() => 'KeyShape.custom($builder)';
}

/// What a touch does when it lands in a key's cell but outside its shape.
enum KeyShapeHitPolicy {
  /// The touch does nothing.
  none,

  /// The touch goes to the nearest key shape.
  ///
  /// It still has to land inside some key's hit bounds, or in the room of up to
  /// half a key beside the first or last key of a row, such as the one left of
  /// A. Other space around the keys stays untappable. This is the default.
  nearest,
}
