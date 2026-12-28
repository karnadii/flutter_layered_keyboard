import 'dart:math' as math;
import 'dart:ui' show Offset, Path, PathOperation, Rect;

import 'package:flutter/foundation.dart';

/// A round bite out of a keycap, where a floating sensor sits.
@immutable
final class KeyCutout {
  /// Creates a bite of [radius] around [center].
  const KeyCutout({required this.center, required this.radius});

  /// The middle of the bite, in the coordinates of the geometry it belongs to.
  final Offset center;

  /// The radius of the bite, which includes the gap around the sensor.
  final double radius;

  /// This bite moved by [offset].
  KeyCutout shift(Offset offset) =>
      KeyCutout(center: center + offset, radius: radius);

  /// Whether this bite takes anything from [rect].
  bool overlaps(Rect rect) {
    final nearest = Offset(
      clampDouble(center.dx, rect.left, rect.right),
      clampDouble(center.dy, rect.top, rect.bottom),
    );
    return (nearest - center).distance < radius;
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is KeyCutout && other.center == center && other.radius == radius;

  @override
  int get hashCode => Object.hash(center, radius);

  @override
  String toString() => 'KeyCutout(center: $center, radius: $radius)';
}

/// Takes [cutouts] out of [outline], a keycap that fills [keycap].
///
/// Where a bite meets an edge of a [isRectangular] keycap the corner is rounded,
/// so a cut key looks moulded rather than stamped. Other outlines do not follow
/// the edges of [keycap], so they keep the corner.
@internal
Path cutKeycap(
  Path outline,
  Rect keycap,
  Iterable<KeyCutout> cutouts, {
  bool isRectangular = true,
}) {
  var result = outline;
  for (final cutout in cutouts) {
    final circle = Path()
      ..addOval(Rect.fromCircle(center: cutout.center, radius: cutout.radius));
    result = Path.combine(PathOperation.difference, result, circle);
    if (!isRectangular) continue;
    for (final tip in _tips(keycap, cutout)) {
      result = Path.combine(PathOperation.difference, result, tip);
    }
  }
  return result;
}

/// The sharp tips [cutout] leaves where it crosses the edges of [keycap].
Iterable<Path> _tips(Rect keycap, KeyCutout cutout) sync* {
  final fillet = cutout.radius * 0.3;
  final edges = [
    (keycap.topLeft, keycap.topRight, const Offset(0, 1)),
    (keycap.bottomLeft, keycap.bottomRight, const Offset(0, -1)),
    (keycap.topLeft, keycap.bottomLeft, const Offset(1, 0)),
    (keycap.topRight, keycap.bottomRight, const Offset(-1, 0)),
  ];
  for (final (start, end, inward) in edges) {
    final length = (end - start).distance;
    if (length <= 0) continue;
    final along = (end - start) / length;
    final toCenter = cutout.center - start;
    final centerAlong = _dot(toCenter, along);
    final centerInward = _dot(toCenter, inward);
    final crossing = _halfChord(cutout.radius, centerInward);
    // The fillet touches the edge and the bite, so its centre is one fillet
    // radius away from both.
    final reach = _halfChord(cutout.radius + fillet, centerInward - fillet);
    if (crossing == null || reach == null) continue;
    for (final side in const [-1.0, 1.0]) {
      final touch = centerAlong + side * reach;
      if (touch < 0 || touch > length) continue;
      final edgeTouch = start + along * touch;
      final filletCenter = edgeTouch + inward * fillet;
      final cutTouch =
          cutout.center +
          (filletCenter - cutout.center) *
              (cutout.radius / (cutout.radius + fillet));
      final tip = start + along * (centerAlong + side * crossing);
      yield Path.combine(
        PathOperation.difference,
        Path()..addPolygon([edgeTouch, tip, cutTouch], true),
        Path()..addOval(Rect.fromCircle(center: filletCenter, radius: fillet)),
      );
    }
  }
}

double _dot(Offset a, Offset b) => a.dx * b.dx + a.dy * b.dy;

/// Half the chord of a circle of [radius] at [distance] from its middle, or
/// null when the line misses the circle.
double? _halfChord(double radius, double distance) {
  final squared = radius * radius - distance * distance;
  return squared <= 0 ? null : math.sqrt(squared);
}
