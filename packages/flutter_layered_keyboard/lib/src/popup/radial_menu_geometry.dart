import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// Where a radial menu's items are placed and which one a finger points at.
///
/// The arc is centred on the finger's down position. It opens upward by
/// default and flips downward when there is more room below, so it stays
/// visible at the top of the screen. Each item's box is clamped inside the
/// host, and the angle a finger points at is unaffected by that clamping.
///
/// Positions are in the same global coordinate space as [downPosition] and
/// [popupRect].
@immutable
class RadialMenuGeometry {
  /// Computes the geometry of [itemCount] items around [downPosition].
  ///
  /// [popupRect] is the space the items must stay in, [topInset] the safe-area
  /// boundary inside it, and [itemSize] the width and height of one item.
  /// [margin] keeps the items off the host's edges.
  factory RadialMenuGeometry({
    required Offset downPosition,
    required Rect popupRect,
    required double topInset,
    required int itemCount,
    required double sweepAngle,
    required double radius,
    required double itemSize,
    double margin = 8,
  }) {
    final arc = _resolveArc(
      downPosition: downPosition,
      popupRect: popupRect,
      topInset: topInset,
      sweepAngle: sweepAngle,
      radius: radius,
      itemSize: itemSize,
      margin: margin,
    );
    return RadialMenuGeometry._(
      downPosition: downPosition,
      popupRect: popupRect,
      topInset: topInset,
      itemCount: itemCount,
      sweepAngle: sweepAngle,
      radius: radius,
      itemSize: itemSize,
      margin: margin,
      startAngle: arc.startAngle,
      isFlipped: arc.isFlipped,
    );
  }

  const RadialMenuGeometry._({
    required this.downPosition,
    required this.popupRect,
    required this.topInset,
    required this.itemCount,
    required this.sweepAngle,
    required this.radius,
    required this.itemSize,
    required this.margin,
    required this.startAngle,
    required this.isFlipped,
  });

  /// The size of one item at [scaleFactor].
  static double itemSizeFor(double scaleFactor) => 48 * scaleFactor;

  /// Where the finger went down.
  final Offset downPosition;

  /// The space the items stay in.
  final Rect popupRect;

  /// The top safe-area boundary, in global coordinates.
  final double topInset;

  /// How many items the arc holds.
  final int itemCount;

  /// The angle of the arc in radians.
  final double sweepAngle;

  /// The distance of an item centre from [downPosition].
  final double radius;

  /// The width and height of one item.
  final double itemSize;

  /// The gap kept between an item and the host's edges.
  final double margin;

  /// The angle of the first item, in radians from the positive x axis, with
  /// y growing down.
  final double startAngle;

  /// Whether the arc opens downward because there is more room below.
  final bool isFlipped;

  static ({double startAngle, bool isFlipped}) _resolveArc({
    required Offset downPosition,
    required Rect popupRect,
    required double topInset,
    required double sweepAngle,
    required double radius,
    required double itemSize,
    required double margin,
  }) {
    final upwardStart = -math.pi / 2 - sweepAngle / 2;
    final needed = radius + itemSize / 2 + margin;
    final above = downPosition.dy - math.max(popupRect.top, topInset) - margin;
    final below = popupRect.bottom - downPosition.dy - margin;
    if (above >= needed || above >= below) {
      return (startAngle: upwardStart, isFlipped: false);
    }
    return (startAngle: upwardStart + math.pi, isFlipped: true);
  }

  /// The angle of item [index].
  double angleOf(int index) {
    if (itemCount <= 1) return startAngle + sweepAngle / 2;
    return startAngle + index * sweepAngle / (itemCount - 1);
  }

  /// The centre of item [index], before clamping.
  Offset centerOf(int index) {
    final angle = angleOf(index);
    return downPosition + Offset(math.cos(angle), math.sin(angle)) * radius;
  }

  /// The box of item [index], clamped inside the host.
  Rect rectOf(int index) {
    final centre = centerOf(index);
    final left = _clamp(
      centre.dx - itemSize / 2,
      popupRect.left + margin,
      popupRect.right - itemSize - margin,
    );
    final top = _clamp(
      centre.dy - itemSize / 2,
      math.max(popupRect.top, topInset) + margin,
      popupRect.bottom - itemSize - margin,
    );
    return Rect.fromLTWH(left, top, itemSize, itemSize);
  }

  /// The item that a finger at [position] points at, or -1.
  ///
  /// A finger closer than [deadZone] to [downPosition] points at nothing, and
  /// so does one outside the arc.
  int highlightedIndex(Offset position, {required double deadZone}) {
    if (itemCount == 0) return -1;
    final offset = position - downPosition;
    if (offset.distance < deadZone) return -1;
    final angle = math.atan2(offset.dy, offset.dx);
    var best = -1;
    var bestDelta = double.infinity;
    for (var i = 0; i < itemCount; i++) {
      final delta = _angleDelta(angle, angleOf(i)).abs();
      if (delta < bestDelta) {
        bestDelta = delta;
        best = i;
      }
    }
    final halfStep = itemCount <= 1
        ? sweepAngle / 2
        : sweepAngle / (itemCount - 1) / 2;
    return bestDelta <= halfStep ? best : -1;
  }

  static double _angleDelta(double angle, double other) =>
      math.atan2(math.sin(angle - other), math.cos(angle - other));

  static double _clamp(double value, double lower, double upper) =>
      upper <= lower ? lower : value.clamp(lower, upper);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is RadialMenuGeometry &&
          other.downPosition == downPosition &&
          other.popupRect == popupRect &&
          other.topInset == topInset &&
          other.itemCount == itemCount &&
          other.sweepAngle == sweepAngle &&
          other.radius == radius &&
          other.itemSize == itemSize &&
          other.margin == margin &&
          other.startAngle == startAngle &&
          other.isFlipped == isFlipped;

  @override
  int get hashCode => Object.hash(
    downPosition,
    popupRect,
    topInset,
    itemCount,
    sweepAngle,
    radius,
    itemSize,
    margin,
    startAngle,
    isFlipped,
  );

  @override
  String toString() =>
      'RadialMenuGeometry(downPosition: $downPosition, itemCount: $itemCount, '
      'sweepAngle: $sweepAngle, radius: $radius, itemSize: $itemSize, '
      'startAngle: $startAngle, isFlipped: $isFlipped)';
}
