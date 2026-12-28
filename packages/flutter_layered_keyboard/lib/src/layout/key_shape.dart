import 'dart:math' as math;
import 'dart:ui' show Offset, Path, Radius, Rect, RRect;

import 'package:flutter/foundation.dart';

import 'polygon_outline.dart';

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
/// const KeySlot('a', shape: KeyShape.ellipse());
/// ```
///
/// A minor release may add subtypes: end a `switch` with a default case.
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

  /// A polygon with the given [vertices], as fractions of the cell.
  ///
  /// Each vertex runs from (0, 0) at the cell's top-left to (1, 1) at its
  /// bottom-right, in order, forming one simple (non-self-intersecting)
  /// polygon; concave shapes such as an L-shaped ISO Enter are welcome.
  /// `KeyboardLayout.validate` checks the fractions, and resolving a layout
  /// fails for a slot whose outline spacing would collapse the polygon.
  ///
  /// A polygon key's keycap is its whole cell: its painted outline is the
  /// polygon inset by half the key spacing on every edge (see
  /// [PolygonKeyShape]), so neighbours that share an edge keep exactly one
  /// key spacing between them.
  const factory KeyShape.polygon(List<Offset> vertices) = PolygonKeyShape;

  /// A regular polygon inscribed in the cell's ellipse.
  ///
  /// [sides] must be at least three. [rotation] is in degrees clockwise,
  /// and with the default of 0 a vertex sits at the top of the cell.
  ///
  /// Like [KeyShape.polygon], it is spaced along its outline rather than
  /// by insetting its cell.
  const factory KeyShape.regularPolygon({required int sides, double rotation}) =
      RegularPolygonKeyShape;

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

  /// A custom shape [builder] spaced along its outline, like a polygon.
  ///
  /// The builder is given the whole cell and the outline inset (half the
  /// key spacing), and returns the outline to paint and touch inside the
  /// cell. With an inset of 0 — as [pathFor] asks for — it draws the
  /// outline at the cell's full size. Rounding the corners, if the shape
  /// wants it, is the builder's own work.
  ///
  /// This is the same shape as `CustomKeyShape.outline`.
  const factory KeyShape.customOutline(
    Path Function(Rect cell, double inset) builder,
  ) = CustomKeyShape.outline;

  /// The outline of this shape inside [keycap].
  ///
  /// The path uses [keycap]'s coordinate space and stays inside it.
  Path pathFor(Rect keycap);

  /// Whether spacing follows this shape's outline instead of insetting
  /// the rectangle it is drawn in.
  ///
  /// True for the polygon shapes and for an outline [CustomKeyShape];
  /// those keys keep their whole cell as keycap and are touched through
  /// [outlinePathFor] instead. Every other shape keeps today's rectangle
  /// inset, which the resolver applies to the keycap before [pathFor] is
  /// ever asked.
  ///
  /// Internal: not exported for hosts to implement against, but every
  /// built-in shape answers it.
  @internal
  bool get usesOutlineSpacing => false;

  /// This shape's outline inside [cell], spaced along the outline.
  ///
  /// [inset] is how far every edge moves inward from the cell outline
  /// (half the key spacing), and [cornerRadius] rounds the corners the
  /// moved edges meet at. Shapes that do not use outline spacing ignore
  /// both and answer [pathFor].
  ///
  /// Internal: the resolver and the key's painting and touch handling ask
  /// for this; hosts build shapes, they do not place them.
  @internal
  Path outlinePathFor(Rect cell, double inset, double cornerRadius) =>
      pathFor(cell);

  /// Whether [point] is inside this shape in [keycap]'s coordinate space.
  bool contains(Rect keycap, Offset point) => pathFor(keycap).contains(point);
}

/// Stands for every [KeyShape] a later minor release may add.
///
/// It is never made and not exported, so a `switch` outside this package
/// can't name it and the compiler asks for a default case there. Inside the
/// package a `switch` names it, and the compiler goes on listing the places
/// that a new shape has to be handled in.
@internal
abstract final class UnlistedKeyShape extends KeyShape {
  const UnlistedKeyShape._();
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
    : assert(
        radius >= 0 && radius < double.infinity,
        'radius must be finite and not negative',
      );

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

/// A polygon: [vertices] as fractions of the cell, in order.
///
/// The keycap of a polygon key is its whole cell, with no rectangle inset.
/// Its painted and touchable outline is the polygon with every edge moved
/// inward by half the key spacing, the corners where the moved edges meet
/// mitred and then rounded by the theme's corner radius. Two neighbouring
/// polygons that share an edge therefore show exactly one key spacing
/// between them, slanted edges included.
///
/// ```dart
/// // An L-shaped ISO Enter in a 1.5 by 2 cell.
/// const KeyShape.polygon([
///   Offset(0.35, 0),
///   Offset(1, 0),
///   Offset(1, 1),
///   Offset(0, 1),
///   Offset(0, 0.5),
///   Offset(0.35, 0.5),
/// ]);
/// ```
final class PolygonKeyShape extends KeyShape {
  /// Creates a polygon from [vertices], fractions of the cell.
  ///
  /// At least three vertices are needed to enclose anything;
  /// `KeyboardLayout.validate` checks the fractions themselves and names
  /// the slot when they do not form one simple polygon.
  const PolygonKeyShape(this.vertices);

  /// The polygon's corners, from (0, 0) to (1, 1), in order.
  final List<Offset> vertices;

  @override
  bool get usesOutlineSpacing => true;

  @override
  Path pathFor(Rect keycap) =>
      straightPolygonPath(polygonPointsIn(keycap, vertices));

  @override
  Path outlinePathFor(Rect cell, double inset, double cornerRadius) =>
      insetPolygonPath(polygonPointsIn(cell, vertices), inset, cornerRadius);

  @override
  bool operator ==(Object other) =>
      other is PolygonKeyShape && listEquals(other.vertices, vertices);

  @override
  int get hashCode => Object.hash(PolygonKeyShape, Object.hashAll(vertices));

  @override
  String toString() => 'KeyShape.polygon($vertices)';
}

/// A regular polygon inscribed in the cell's ellipse.
///
/// Spacing follows its outline like [PolygonKeyShape]'s: the keycap is the
/// whole cell, and the painted outline is inset by half the key spacing on
/// every edge, mitred and rounded by the theme's corner radius.
final class RegularPolygonKeyShape extends KeyShape {
  /// Creates a regular polygon of [sides] sides.
  ///
  /// [rotation] is in degrees clockwise; at 0 a vertex sits at the top.
  const RegularPolygonKeyShape({required this.sides, this.rotation = 0})
    : assert(sides >= 3, 'a regular polygon needs at least three sides');

  /// How many sides the polygon has. At least three.
  final int sides;

  /// How far the polygon turns from having a vertex at the top, in degrees
  /// clockwise.
  final double rotation;

  /// This polygon's corners in [cell], in order.
  List<Offset> pointsIn(Rect cell) =>
      regularPolygonPointsIn(cell, sides, rotation);

  @override
  bool get usesOutlineSpacing => true;

  @override
  Path pathFor(Rect keycap) => straightPolygonPath(pointsIn(keycap));

  @override
  Path outlinePathFor(Rect cell, double inset, double cornerRadius) =>
      insetPolygonPath(pointsIn(cell), inset, cornerRadius);

  @override
  bool operator ==(Object other) =>
      other is RegularPolygonKeyShape &&
      other.sides == sides &&
      other.rotation == rotation;

  @override
  int get hashCode => Object.hash(RegularPolygonKeyShape, sides, rotation);

  @override
  String toString() =>
      'KeyShape.regularPolygon(sides: $sides'
      '${rotation == 0 ? '' : ', rotation: $rotation'})';
}

/// A shape built by a function.
///
/// The plain constructor keeps today's behaviour: the builder draws inside
/// the keycap rectangle (the cell inset by half the key spacing). The
/// [CustomKeyShape.outline] constructor opts into outline spacing instead:
/// the builder is given the whole cell and the outline inset, and its
/// outline is painted and touched as drawn, so a custom shape can tessellate
/// edge to edge exactly like [PolygonKeyShape].
final class CustomKeyShape extends KeyShape {
  /// Creates a shape from [builder], drawn inside the keycap.
  const CustomKeyShape(Path Function(Rect keycap) builder)
    : _builder = builder,
      _outlineBuilder = null;

  /// Creates a shape from [outlineBuilder], spaced along its outline.
  ///
  /// The builder is given the cell and the outline inset (half the key
  /// spacing) and returns the outline to paint and touch. At an inset of
  /// zero it draws at the cell's full size, which is what [pathFor] asks.
  const CustomKeyShape.outline(
    Path Function(Rect cell, double inset) outlineBuilder,
  ) : _builder = null,
      _outlineBuilder = outlineBuilder;

  final Path Function(Rect keycap)? _builder;
  final Path Function(Rect cell, double inset)? _outlineBuilder;

  /// Builds the outline for a keycap rectangle.
  ///
  /// For a shape made with [CustomKeyShape.outline] this builds at an
  /// inset of zero — the outline at the cell's full size.
  Path Function(Rect keycap) get builder =>
      _builder ?? (keycap) => _outlineBuilder!(keycap, 0);

  /// Builds the outline for a cell and an outline inset, or null for a
  /// shape made with the plain constructor.
  Path Function(Rect cell, double inset)? get outlineBuilder => _outlineBuilder;

  @override
  bool get usesOutlineSpacing => _outlineBuilder != null;

  @override
  Path pathFor(Rect keycap) =>
      _builder?.call(keycap) ?? _outlineBuilder!(keycap, 0);

  @override
  Path outlinePathFor(Rect cell, double inset, double cornerRadius) =>
      _outlineBuilder?.call(cell, inset) ?? pathFor(cell);

  @override
  bool operator ==(Object other) =>
      other is CustomKeyShape &&
      other._builder == _builder &&
      other._outlineBuilder == _outlineBuilder;

  @override
  int get hashCode => Object.hash(CustomKeyShape, _builder, _outlineBuilder);

  @override
  String toString() => _outlineBuilder != null
      ? 'CustomKeyShape.outline($_outlineBuilder)'
      : 'KeyShape.custom($_builder)';
}

/// What a touch does when it lands in a key's cell but outside its shape.
///
/// A minor release may add values: end a `switch` with a default case.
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
