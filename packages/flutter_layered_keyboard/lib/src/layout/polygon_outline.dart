import 'dart:math' as math;
import 'dart:ui' show Offset, Path, Rect;

import 'package:flutter/foundation.dart';

/// The points in [cell] that the fractions [vertices] name.
///
/// A fraction runs from (0, 0) at the cell's top-left to (1, 1) at its
/// bottom-right, so the same fractions follow the cell wherever it goes.
///
/// Internal: not exported from the main library.
@internal
List<Offset> polygonPointsIn(Rect cell, List<Offset> vertices) => [
  for (final vertex in vertices)
    Offset(
      cell.left + vertex.dx * cell.width,
      cell.top + vertex.dy * cell.height,
    ),
];

/// The vertices of a regular polygon inscribed in [cell]'s ellipse.
///
/// The first vertex sits at the top of the ellipse, turned clockwise by
/// [rotationDegrees] (degrees, as the public API takes).
///
/// Internal: not exported from the main library.
@internal
List<Offset> regularPolygonPointsIn(
  Rect cell,
  int sides,
  double rotationDegrees,
) {
  final center = cell.center;
  final start = -math.pi / 2 + rotationDegrees * math.pi / 180;
  return [
    for (var side = 0; side < sides; side++)
      Offset(
        center.dx +
            cell.width / 2 * math.cos(start + side * 2 * math.pi / sides),
        center.dy +
            cell.height / 2 * math.sin(start + side * 2 * math.pi / sides),
      ),
  ];
}

/// Half the signed area of [points], by the shoelace formula.
///
/// Positive when the points run clockwise on screen (y growing down),
/// negative when they run counter-clockwise.
///
/// Internal: not exported from the main library.
@internal
double signedPolygonArea(List<Offset> points) {
  var sum = 0.0;
  for (var i = 0; i < points.length; i++) {
    final a = points[i];
    final b = points[(i + 1) % points.length];
    sum += a.dx * b.dy - b.dx * a.dy;
  }
  return sum / 2;
}

/// A straight path through [points], closed.
///
/// Internal: not exported from the main library.
@internal
Path straightPolygonPath(List<Offset> points) {
  final path = Path();
  if (points.isEmpty) return path;
  path.moveTo(points.first.dx, points.first.dy);
  for (final point in points.skip(1)) {
    path.lineTo(point.dx, point.dy);
  }
  path.close();
  return path;
}

/// Why [vertices] cannot be a polygon key's fractions, or null when they can.
///
/// The fractions must be at least three finite points between (0, 0) and
/// (1, 1) forming one simple polygon with some area: no vertex repeated in
/// a row, and no edge crossing another.
///
/// Internal: not exported from the main library.
@internal
String? polygonFractionsError(List<Offset> vertices) {
  if (vertices.length < 3) {
    return 'a polygon needs at least three vertices';
  }
  for (final vertex in vertices) {
    if (!vertex.dx.isFinite ||
        !vertex.dy.isFinite ||
        vertex.dx < -1e-9 ||
        vertex.dx > 1 + 1e-9 ||
        vertex.dy < -1e-9 ||
        vertex.dy > 1 + 1e-9) {
      return 'polygon vertices must lie between (0, 0) and (1, 1)';
    }
  }
  for (var i = 0; i < vertices.length; i++) {
    final a = vertices[i];
    final b = vertices[(i + 1) % vertices.length];
    if ((a - b).distanceSquared <= 1e-24) {
      return 'polygon vertices must not repeat in a row';
    }
  }
  if (signedPolygonArea(vertices).abs() <= 1e-12) {
    return 'a polygon needs some area';
  }
  if (!simplePolygon(vertices)) {
    return 'a polygon must not intersect itself';
  }
  return null;
}

/// Whether [points] form one simple polygon: no edge crosses or touches
/// another beyond the points they share, and no edge doubles back.
///
/// Internal: not exported from the main library.
@internal
bool simplePolygon(List<Offset> points) {
  final count = points.length;
  if (count < 3) return false;
  for (var i = 0; i < count; i++) {
    final a = points[i];
    final b = points[(i + 1) % count];
    if ((b - a).distanceSquared <= 1e-24) return false;
    for (var j = i + 1; j < count; j++) {
      final c = points[j];
      final d = points[(j + 1) % count];
      if ((d - c).distanceSquared <= 1e-24) return false;
      final adjacent = j == i + 1 || (i == 0 && j == count - 1);
      if (adjacent) {
        // Neighbours share one point; they may only meet there. Doubling
        // back along the same line overlaps the shared edge: the direction
        // into the shared point and the direction out of it then oppose.
        if (_collinear(a, b, c) && _collinear(a, b, d)) {
          final (intoShared, outOfShared) = j == i + 1
              ? (b - a, d - b)
              : (a - c, b - a);
          if (intoShared.dx * outOfShared.dx + intoShared.dy * outOfShared.dy <
              -1e-12) {
            return false;
          }
        }
        continue;
      }
      if (_segmentsMeet(a, b, c, d)) return false;
    }
  }
  return true;
}

/// The polygon [points] with every edge moved inward by [inset], its
/// corners where the moved edges meet (mitred).
///
/// Where two moved edges run parallel at a vertex, as on a straight run
/// through a collinear vertex, the moved point of the shared vertex is
/// that corner.
///
/// Internal: not exported from the main library.
@internal
List<Offset>? insetPolygonPoints(List<Offset> points, double inset) {
  final count = points.length;
  if (count < 3 || inset == 0) return points;
  final area = signedPolygonArea(points);
  if (area == 0) return null;
  final clockwise = area > 0;
  // Each edge's moved line, as a point on it and its direction.
  final linePoints = <Offset>[];
  final lineDirections = <Offset>[];
  for (var i = 0; i < count; i++) {
    final a = points[i];
    final b = points[(i + 1) % count];
    final edge = b - a;
    final length = edge.distance;
    if (length == 0) return null;
    final inward = clockwise
        ? Offset(-edge.dy / length, edge.dx / length)
        : Offset(edge.dy / length, -edge.dx / length);
    linePoints.add(a + inward * inset);
    lineDirections.add(edge / length);
  }
  return [
    for (var i = 0; i < count; i++)
      _lineIntersection(
            linePoints[(i + count - 1) % count],
            lineDirections[(i + count - 1) % count],
            linePoints[i],
            lineDirections[i],
          ) ??
          linePoints[i],
  ];
}

/// The polygon [points] with every edge moved outward by [outset], its
/// corners where the moved edges meet (mitred).
///
/// Internal: not exported from the main library.
@internal
List<Offset>? outsetPolygonPoints(List<Offset> points, double outset) =>
    insetPolygonPoints(points, -outset);

/// The convex hull of [points], in order, without repeated points.
///
/// Collinear points along an edge are left out: the hull's straight edges
/// run between its corners.
///
/// Internal: not exported from the main library.
@internal
List<Offset> convexHullPoints(List<Offset> points) {
  final sorted = [...points]
    ..sort((a, b) {
      final byX = a.dx.compareTo(b.dx);
      return byX != 0 ? byX : a.dy.compareTo(b.dy);
    });
  final unique = <Offset>[];
  for (final point in sorted) {
    if (unique.isEmpty || unique.last != point) unique.add(point);
  }
  if (unique.length <= 1) return unique;
  double cross(Offset origin, Offset a, Offset b) =>
      (a.dx - origin.dx) * (b.dy - origin.dy) -
      (a.dy - origin.dy) * (b.dx - origin.dx);
  final lower = <Offset>[];
  for (final point in unique) {
    while (lower.length >= 2 &&
        cross(lower[lower.length - 2], lower.last, point) <= 0) {
      lower.removeLast();
    }
    lower.add(point);
  }
  final upper = <Offset>[];
  for (final point in unique.reversed) {
    while (upper.length >= 2 &&
        cross(upper[upper.length - 2], upper.last, point) <= 0) {
      upper.removeLast();
    }
    upper.add(point);
  }
  // The last point of each chain is the first of the other.
  return [
    ...lower.sublist(0, lower.length - 1),
    ...upper.sublist(0, upper.length - 1),
  ];
}

/// Whether insetting [points] by [inset] leaves a polygon worth drawing:
/// the moved edges still run the way they did, enclose area on the same
/// side, never cross, and stay inside the original outline. An inset that
/// swallows a thin part of a concave polygon fails the last check even
/// before its edges cross.
///
/// Internal: not exported from the main library.
@internal
bool insetPolygonIsValid(List<Offset> points, double inset) {
  if (inset <= 0) return simplePolygon(points);
  final offset = insetPolygonPoints(points, inset);
  if (offset == null || offset.length != points.length) return false;
  final originalArea = signedPolygonArea(points);
  final offsetArea = signedPolygonArea(offset);
  if (originalArea == 0 || offsetArea.sign != originalArea.sign) return false;
  if (offsetArea.abs() <= 1e-9) return false;
  for (var i = 0; i < offset.length; i++) {
    final a = offset[i];
    final b = offset[(i + 1) % offset.length];
    if ((b - a).distanceSquared <= 1e-14) return false;
    // An edge that reversed direction has been swallowed by its neighbours.
    final before = points[i];
    final after = points[(i + 1) % points.length];
    final original = after - before;
    final moved = b - a;
    if (original.dx * moved.dx + original.dy * moved.dy <= 0) return false;
    if (!_insidePolygon((a + b) / 2, points)) return false;
  }
  return simplePolygon(offset);
}

/// [inset], or the most that [isValid] still accepts where that is less.
///
/// A key in a cell too small for the key spacing gets what fits, as a
/// rectangular one does. Zero when not even an outline without spacing is
/// valid, such as one in an empty cell.
///
/// Internal: not exported from the main library.
@internal
double fittingInset(double inset, bool Function(double inset) isValid) {
  if (inset <= 0) return 0;
  if (isValid(inset)) return inset;
  var fits = 0.0;
  var collapses = inset;
  // Within a thousandth of the spacing, far less than a pixel.
  for (var i = 0; i < 10; i++) {
    final middle = (fits + collapses) / 2;
    if (isValid(middle)) {
      fits = middle;
    } else {
      collapses = middle;
    }
  }
  return fits;
}

/// The outline of [points] inset by [inset] on every edge, its mitred
/// corners rounded by [cornerRadius].
///
/// Rounding trims each corner back along its edges and joins the trims
/// with a curve through the corner, so a sharp corner keeps at most half
/// of each neighbouring edge and two neighbours sharing an edge keep
/// exactly twice [inset] between their straight runs.
///
/// Internal: not exported from the main library.
@internal
Path insetPolygonPath(List<Offset> points, double inset, double cornerRadius) {
  final offset = inset > 0
      ? (insetPolygonPoints(points, inset) ?? points)
      : points;
  return roundedPolygonPath(offset, cornerRadius);
}

/// [points] as a path, its corners rounded by [radius].
///
/// Internal: not exported from the main library.
@internal
Path roundedPolygonPath(List<Offset> points, double radius) {
  final count = points.length;
  if (count < 3) return Path();
  if (radius <= 0) return straightPolygonPath(points);
  final area = signedPolygonArea(points);
  if (area == 0) return straightPolygonPath(points);
  final clockwise = area > 0 ? 1.0 : -1.0;

  final beforeTrim = <Offset>[];
  final afterTrim = <Offset>[];
  for (var i = 0; i < count; i++) {
    final previous = points[(i + count - 1) % count];
    final vertex = points[i];
    final next = points[(i + 1) % count];
    final toPrevious = previous - vertex;
    final toNext = next - vertex;
    final lengthPrevious = toPrevious.distance;
    final lengthNext = toNext.distance;
    if (lengthPrevious == 0 || lengthNext == 0) {
      beforeTrim.add(vertex);
      afterTrim.add(vertex);
      continue;
    }
    final incoming = (vertex - previous) / lengthPrevious;
    final outgoing = (next - vertex) / lengthNext;
    final cross = incoming.dx * outgoing.dy - incoming.dy * outgoing.dx;
    final dot = incoming.dx * outgoing.dx + incoming.dy * outgoing.dy;
    // The angle inside the polygon at this corner.
    var interior = math.pi - clockwise * math.atan2(cross, dot);
    if (interior <= 0) interior += 2 * math.pi;
    if (interior >= 2 * math.pi) interior -= 2 * math.pi;
    final tangent = math.tan(interior / 2).abs();
    var trim = tangent == 0 ? double.infinity : radius / tangent;
    trim = math.min(trim, 0.49 * math.min(lengthPrevious, lengthNext));
    if (!trim.isFinite || trim < 0) trim = 0;
    beforeTrim.add(vertex + toPrevious / lengthPrevious * trim);
    afterTrim.add(vertex + toNext / lengthNext * trim);
  }

  final path = Path()..moveTo(beforeTrim.first.dx, beforeTrim.first.dy);
  for (var i = 0; i < count; i++) {
    path.quadraticBezierTo(
      points[i].dx,
      points[i].dy,
      afterTrim[i].dx,
      afterTrim[i].dy,
    );
    final following = beforeTrim[(i + 1) % count];
    path.lineTo(following.dx, following.dy);
  }
  path.close();
  return path;
}

/// Where the line through [a] along [directionA] crosses the line through
/// [b] along [directionB], or null when they are parallel.
Offset? _lineIntersection(
  Offset a,
  Offset directionA,
  Offset b,
  Offset directionB,
) {
  final denominator =
      directionA.dx * directionB.dy - directionA.dy * directionB.dx;
  if (denominator.abs() <= 1e-12) return null;
  final delta = b - a;
  final t = (delta.dx * directionB.dy - delta.dy * directionB.dx) / denominator;
  return a + directionA * t;
}

/// Whether [point] is inside [polygon], boundary excluded.
///
/// Internal: not exported from the main library.
bool _insidePolygon(Offset point, List<Offset> polygon) {
  for (var i = 0; i < polygon.length; i++) {
    final a = polygon[i];
    final b = polygon[(i + 1) % polygon.length];
    if (_distanceToSegment(point, a, b) <= 1e-9) return false;
  }
  var inside = false;
  for (var i = 0, j = polygon.length - 1; i < polygon.length; j = i++) {
    final a = polygon[i];
    final b = polygon[j];
    if ((a.dy > point.dy) != (b.dy > point.dy) &&
        point.dx < (b.dx - a.dx) * (point.dy - a.dy) / (b.dy - a.dy) + a.dx) {
      inside = !inside;
    }
  }
  return inside;
}

double _distanceToSegment(Offset point, Offset a, Offset b) {
  final ab = b - a;
  final lengthSquared = ab.distanceSquared;
  if (lengthSquared == 0) return (point - a).distance;
  final t = ((point - a).dx * ab.dx + (point - a).dy * ab.dy) / lengthSquared;
  return (point - (a + ab * t.clamp(0.0, 1.0))).distance;
}

double _cross(Offset a, Offset b, Offset c) =>
    (b.dx - a.dx) * (c.dy - a.dy) - (b.dy - a.dy) * (c.dx - a.dx);

bool _collinear(Offset a, Offset b, Offset c) => _cross(a, b, c).abs() <= 1e-10;

/// Whether the segments [a]-[b] and [c]-[d] meet, touching included.
///
/// Internal: not exported from the main library.
bool _segmentsMeet(Offset a, Offset b, Offset c, Offset d) {
  const eps = 1e-10;
  final d1 = _cross(c, d, a);
  final d2 = _cross(c, d, b);
  final d3 = _cross(a, b, c);
  final d4 = _cross(a, b, d);
  if (((d1 > eps && d2 < -eps) || (d1 < -eps && d2 > eps)) &&
      ((d3 > eps && d4 < -eps) || (d3 < -eps && d4 > eps))) {
    return true;
  }
  bool onSegment(Offset p, Offset q, Offset r) =>
      q.dx >= math.min(p.dx, r.dx) - eps &&
      q.dx <= math.max(p.dx, r.dx) + eps &&
      q.dy >= math.min(p.dy, r.dy) - eps &&
      q.dy <= math.max(p.dy, r.dy) + eps;
  if (d1.abs() <= eps && onSegment(c, a, d)) return true;
  if (d2.abs() <= eps && onSegment(c, b, d)) return true;
  if (d3.abs() <= eps && onSegment(a, c, b)) return true;
  if (d4.abs() <= eps && onSegment(a, d, b)) return true;
  return false;
}
