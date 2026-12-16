import 'dart:math' as math;
import 'dart:ui' show Offset, Path, PathOperation, Rect;

import 'package:flutter/foundation.dart';

import '../theme/key_style.dart';
import 'key_cutout.dart';
import 'key_geometry.dart';
import 'key_shape.dart';
import 'layout_node.dart';
import 'polygon_outline.dart';

/// Where one key group is, once a keyboard layout is resolved.
///
/// All rectangles and paths are relative to the top-left corner of the
/// keyboard body, as on [KeyGeometry]. [cell] is the group's fitted frame
/// before [rotation]; [center] is its middle after any turn, and [cell] is
/// centred on it. [platePath] is already turned.
///
/// Internal: not exported from `flutter_layered_keyboard.dart`; the
/// resolver and the widgets built on it are the only users.
@immutable
@internal
class KeyGroupGeometry {
  /// Creates the geometry of one key group.
  const KeyGroupGeometry({
    required this.id,
    required this.cell,
    required this.memberIds,
    required this.width,
    required this.height,
    this.rotation = 0,
    this.platePath,
    this.semanticLabel,
    this.plateStyle,
    this.cutouts = const [],
    @internal this.isPartitioned = false,
    @internal this.sectorIds = const [],
    @internal this.centerId,
    @internal this.startAngleDegrees = -45,
    @internal this.centerRadiusUnits = 0,
    @internal this.sectorDividers = const [],
    @internal this.dividerWidth = 0,
    @internal this.touch = KeyGroupTouch.independent,
    @internal this.chordAngle = 30,
    @internal this.angularMembers = const [],
    @internal this.centreMemberId,
    @internal this.centreMemberBounds,
  });

  /// The id of the group, as named by its [KeyGroupNode].
  final String id;

  /// The group's fitted frame in body coordinates, before [rotation].
  ///
  /// Centred on [center], so turning the group about that point carries
  /// the frame with it.
  final Rect cell;

  /// The member key ids, in declaration order.
  final List<String> memberIds;

  /// The frame width, in group units.
  final double width;

  /// The frame height, in group units.
  final double height;

  /// The middle of the group, after any turn.
  Offset get center => cell.center;

  /// How far the group turns, in radians clockwise about [center].
  final double rotation;

  /// The outline of the plate to paint, in body coordinates, after
  /// [rotation], or null when the group has no plate.
  final Path? platePath;

  /// What a screen reader announces for the group as a whole.
  final String? semanticLabel;

  /// The plate overrides carried from the group's node.
  final KeyStyle? plateStyle;

  /// The bites floating sensors take out of the plate, in body coordinates.
  ///
  /// The same bites as the members' keycaps carry. They only change the
  /// drawing.
  final List<KeyCutout> cutouts;

  /// Whether this group is one shape cut into slices.
  ///
  /// Internal: the keyboard body asks when it routes a touch.
  @internal
  final bool isPartitioned;

  /// The sector member ids of a partitioned group, clockwise.
  ///
  /// Internal: the keyboard body asks when it routes a touch by angle.
  @internal
  final List<String> sectorIds;

  /// The centre member of a partitioned group, or null for a dead hole.
  ///
  /// Internal: the keyboard body asks when it routes a touch by radius.
  @internal
  final String? centerId;

  /// Where the first sector starts, in degrees clockwise from the top.
  ///
  /// Internal: the keyboard body asks when it routes a touch by angle.
  @internal
  final double startAngleDegrees;

  /// The centre disc's radius, in group units.
  ///
  /// Internal: the keyboard body asks when it routes a touch by radius.
  @internal
  final double centerRadiusUnits;

  /// The sector boundaries of a partitioned group, as pairs of points in
  /// body coordinates: where the divider between two slices is drawn.
  ///
  /// Internal: the plate painter asks.
  @internal
  final List<(Offset, Offset)> sectorDividers;

  /// How wide a sector divider is drawn, in pixels: the key spacing the
  /// slices were inset by, twice over.
  ///
  /// Internal: the plate painter asks.
  @internal
  final double dividerWidth;

  /// How a touch resolves to the members of this group.
  ///
  /// Internal: the touch coordinator asks.
  @internal
  final KeyGroupTouch touch;

  /// How wide a chord band between neighbouring members is, in degrees.
  ///
  /// Internal: touch resolution asks.
  @internal
  final double chordAngle;

  /// The members a roll or chord touch resolves to by angle, as
  /// `(member id, angle in degrees clockwise from up)` pairs in the
  /// group's own frame, sorted by angle.
  ///
  /// The centre member, taken by radius instead, is not among them.
  ///
  /// Internal: touch resolution asks.
  @internal
  final List<(String, double)> angularMembers;

  /// The centre member of a free-form roll or chord group, or null.
  ///
  /// A partitioned group's centre member is [centerId] instead.
  ///
  /// Internal: touch resolution asks.
  @internal
  final String? centreMemberId;

  /// The centre member's axis-aligned bounds in group units, for a
  /// free-form roll or chord group.
  ///
  /// Internal: touch resolution asks.
  @internal
  final Rect? centreMemberBounds;

  /// The axis-aligned bounds of the plate, or of the turned [cell] when
  /// the group has no plate.
  Rect get bounds {
    final plate = platePath;
    if (plate != null) {
      final plateBounds = plate.getBounds();
      if (!plateBounds.isEmpty) return plateBounds;
    }
    if (rotation == 0) return cell;
    var left = double.infinity;
    var top = double.infinity;
    var right = double.negativeInfinity;
    var bottom = double.negativeInfinity;
    for (final corner in [
      cell.topLeft,
      cell.topRight,
      cell.bottomRight,
      cell.bottomLeft,
    ]) {
      final turned = toBody(_toLocalUnits(corner));
      left = math.min(left, turned.dx);
      top = math.min(top, turned.dy);
      right = math.max(right, turned.dx);
      bottom = math.max(bottom, turned.dy);
    }
    return Rect.fromLTRB(left, top, right, bottom);
  }

  Offset _toLocalUnits(Offset unrotatedPoint) {
    final scaleX = width > 0 ? cell.width / width : 1.0;
    final scaleY = height > 0 ? cell.height / height : 1.0;
    return Offset(
      width / 2 + (unrotatedPoint.dx - center.dx) / (scaleX == 0 ? 1 : scaleX),
      height / 2 + (unrotatedPoint.dy - center.dy) / (scaleY == 0 ? 1 : scaleY),
    );
  }

  /// [bodyPoint] in group units: the frame's own coordinates, from (0, 0)
  /// at its top-left to ([width], [height]) at its bottom-right.
  ///
  /// The group's [rotation] is undone first, so a point on a turned member
  /// lands where the member was placed in the frame.
  Offset toLocal(Offset bodyPoint) {
    if (rotation == 0) return _toLocalUnits(bodyPoint);
    final cos = math.cos(rotation);
    final sin = math.sin(rotation);
    final offset = bodyPoint - center;
    final unrotated =
        center +
        Offset(
          offset.dx * cos + offset.dy * sin,
          -offset.dx * sin + offset.dy * cos,
        );
    return _toLocalUnits(unrotated);
  }

  /// [point] in group units turned into body coordinates.
  Offset toBody(Offset point) {
    final scaleX = width > 0 ? cell.width / width : 1.0;
    final scaleY = height > 0 ? cell.height / height : 1.0;
    final unrotated = Offset(
      center.dx + (point.dx - width / 2) * scaleX,
      center.dy + (point.dy - height / 2) * scaleY,
    );
    if (rotation == 0) return unrotated;
    return center + rotateClockwise(unrotated - center, rotation);
  }

  /// The partitioned-group member a touch at [bodyPoint] belongs to.
  ///
  /// By radius first: inside the centre disc, the centre member, or null
  /// for a dead hole. Otherwise the sector that contains the touch's
  /// angle from the group's centre, also in the spacing gap between
  /// slices. Null as well when the group has no sectors.
  ///
  /// Internal: the keyboard body asks when it routes a touch.
  @internal
  String? resolvePartitionedMember(Offset bodyPoint) {
    if (sectorIds.isEmpty) return null;
    final local = toLocal(bodyPoint);
    final dx = local.dx - width / 2;
    final dy = local.dy - height / 2;
    if (math.sqrt(dx * dx + dy * dy) < centerRadiusUnits) return centerId;
    final angle = (math.atan2(dx, -dy) * 180 / math.pi) % 360;
    final sweep = 360 / sectorIds.length;
    final relative = (angle - startAngleDegrees) % 360;
    var index = (relative / sweep).floor();
    if (index < 0) index = 0;
    if (index >= sectorIds.length) index = sectorIds.length - 1;
    return sectorIds[index];
  }

  /// Whether [bodyPoint] is inside the area this group owns for a held
  /// touch: its plate, or its fitted frame when it has no plate.
  ///
  /// A touch outside keeps its last member pressed until it lifts.
  ///
  /// Internal: the touch coordinator asks.
  @internal
  bool containsGroupArea(Offset bodyPoint) {
    final plate = platePath;
    if (plate != null) return plate.contains(bodyPoint);
    final local = toLocal(bodyPoint);
    return local.dx >= 0 &&
        local.dy >= 0 &&
        local.dx <= width &&
        local.dy <= height;
  }

  /// The members [bodyPoint] belongs to under this group's touch rule.
  ///
  /// By angle from the group's centre to each member's centre, so the
  /// gaps between members never drop the touch, with the centre member
  /// taken by radius or by its bounds. A chord band between neighbours
  /// returns both. Empty inside a partitioned dead hole.
  ///
  /// Internal: the touch coordinator asks.
  @internal
  List<String> resolveGroupMembers(Offset bodyPoint) {
    if (touch == KeyGroupTouch.independent) {
      final member = resolvePartitionedMember(bodyPoint);
      return member == null ? const [] : [member];
    }
    final local = toLocal(bodyPoint);
    final offset = Offset(local.dx - width / 2, local.dy - height / 2);
    final radius = offset.distance;
    if (isPartitioned && radius < centerRadiusUnits) {
      return centerId == null ? const [] : [centerId!];
    }
    if (!isPartitioned &&
        centreMemberId != null &&
        centreMemberBounds != null &&
        centreMemberBounds!.contains(local)) {
      return [centreMemberId!];
    }
    if (angularMembers.isEmpty) {
      final centre = centreMemberId ?? centerId;
      return centre == null ? const [] : [centre];
    }
    final angle = radius == 0
        ? 0.0
        : (math.atan2(offset.dx, -offset.dy) * 180 / math.pi) % 360;
    if (touch == KeyGroupTouch.chord &&
        chordAngle > 0 &&
        angularMembers.length > 1) {
      for (var i = 0; i < angularMembers.length; i++) {
        final (firstId, firstAngle) = angularMembers[i];
        final (secondId, secondAngle) =
            angularMembers[(i + 1) % angularMembers.length];
        final gap = i + 1 < angularMembers.length
            ? secondAngle - firstAngle
            : 360.0 + secondAngle - firstAngle;
        final boundary = (firstAngle + gap / 2) % 360;
        if (_angularDistance(angle, boundary) <= chordAngle / 2 + 1e-9) {
          return [firstId, secondId];
        }
      }
    }
    String? bestId;
    var bestDistance = double.infinity;
    var bestDelta = 1.0;
    for (final (memberId, memberAngle) in angularMembers) {
      var delta = (angle - memberAngle) % 360;
      if (delta > 180) delta -= 360;
      final distance = delta.abs();
      final wins =
          distance < bestDistance - 1e-9 ||
          ((distance - bestDistance).abs() <= 1e-9 &&
              delta < 0 &&
              bestDelta >= 0);
      if (wins) {
        bestDistance = distance;
        bestDelta = delta;
        bestId = memberId;
      }
    }
    return bestId == null ? const [] : [bestId];
  }

  static double _angularDistance(double a, double b) {
    final difference = (a - b).abs() % 360;
    return difference > 180 ? 360 - difference : difference;
  }

  /// This group turned by [radians] clockwise about [pivot].
  ///
  /// Internal: the resolver turns a canvas child that holds the group.
  @internal
  KeyGroupGeometry rotatedAbout(Offset pivot, double radians) {
    final newCenter = pivot + rotateClockwise(center - pivot, radians);
    final shift = newCenter - center;
    Path? turnedPath = platePath;
    if (turnedPath != null && radians != 0) {
      final cos = math.cos(radians);
      final sin = math.sin(radians);
      final tx = pivot.dx - (cos * pivot.dx - sin * pivot.dy);
      final ty = pivot.dy - (sin * pivot.dx + cos * pivot.dy);
      turnedPath = turnedPath.transform(
        Float64List.fromList([
          cos, sin, 0, 0, //
          -sin, cos, 0, 0,
          0, 0, 1, 0,
          tx, ty, 0, 1,
        ]),
      );
    }
    Offset turn(Offset point) =>
        pivot + rotateClockwise(point - pivot, radians);
    return _copy(
      cell: cell.shift(shift),
      rotation: rotation + radians,
      platePath: turnedPath,
      cutouts: [
        for (final cutout in cutouts)
          KeyCutout(center: turn(cutout.center), radius: cutout.radius),
      ],
      sectorDividers: [
        for (final (start, end) in sectorDividers) (turn(start), turn(end)),
      ],
    );
  }

  /// A copy with other [cutouts] and other [platePath].
  ///
  /// Internal: the resolver cuts the plate where a floating sensor does.
  @internal
  KeyGroupGeometry withCutouts(List<KeyCutout> cutouts, Path? platePath) =>
      _copy(cutouts: cutouts, platePath: platePath);

  KeyGroupGeometry _copy({
    Rect? cell,
    double? rotation,
    Path? platePath,
    List<KeyCutout>? cutouts,
    List<(Offset, Offset)>? sectorDividers,
  }) => KeyGroupGeometry(
    id: id,
    cell: cell ?? this.cell,
    memberIds: memberIds,
    width: width,
    height: height,
    rotation: rotation ?? this.rotation,
    platePath: platePath ?? this.platePath,
    semanticLabel: semanticLabel,
    plateStyle: plateStyle,
    cutouts: cutouts ?? this.cutouts,
    isPartitioned: isPartitioned,
    sectorIds: sectorIds,
    centerId: centerId,
    startAngleDegrees: startAngleDegrees,
    centerRadiusUnits: centerRadiusUnits,
    sectorDividers: sectorDividers ?? this.sectorDividers,
    dividerWidth: dividerWidth,
    touch: touch,
    chordAngle: chordAngle,
    angularMembers: angularMembers,
    centreMemberId: centreMemberId,
    centreMemberBounds: centreMemberBounds,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is KeyGroupGeometry &&
          other.id == id &&
          other.cell == cell &&
          listEquals(other.memberIds, memberIds) &&
          other.width == width &&
          other.height == height &&
          other.center == center &&
          other.rotation == rotation &&
          other.semanticLabel == semanticLabel &&
          other.plateStyle == plateStyle &&
          listEquals(other.cutouts, cutouts) &&
          other.isPartitioned == isPartitioned &&
          listEquals(other.sectorIds, sectorIds) &&
          other.centerId == centerId &&
          other.startAngleDegrees == startAngleDegrees &&
          other.centerRadiusUnits == centerRadiusUnits &&
          other.touch == touch &&
          other.chordAngle == chordAngle &&
          listEquals(other.angularMembers, angularMembers) &&
          other.centreMemberId == centreMemberId &&
          other.centreMemberBounds == centreMemberBounds;

  @override
  int get hashCode => Object.hashAll([
    id,
    cell,
    Object.hashAll(memberIds),
    width,
    height,
    center,
    rotation,
    semanticLabel,
    plateStyle,
    Object.hashAll(cutouts),
    isPartitioned,
    Object.hashAll(sectorIds),
    centerId,
    startAngleDegrees,
    centerRadiusUnits,
    touch,
    chordAngle,
    Object.hashAll(angularMembers),
    centreMemberId,
    centreMemberBounds,
  ]);

  @override
  String toString() =>
      'KeyGroupGeometry($id, cell: $cell, members: $memberIds'
      '${rotation == 0 ? '' : ', rotation: $rotation'})';
}

/// Presets for the key groups a pad usually needs.
///
/// Each returns a [KeyGroupNode] whose members are ordinary keys with
/// their own bindings on every layer.
///
/// Use [KeyGroups.dPad] (or [KeyGroups.cross]) when the directions are
/// keys: arrows, game buttons, anything bound per layer, selected in an
/// editor or given a behaviour. Use `DPadSensor` when the output is one
/// hat value for an emulated gamepad, with the sensor's exact composition
/// and repeat. The two share one look.
abstract final class KeyGroups {
  /// A D-pad cut from one shape: [up], [right], [down] and [left] sectors
  /// clockwise, with an optional centre member.
  ///
  /// A partitioned group, so a touch resolves by angle and radius. The
  /// member ids default to `<id>.up` and so on. [center] needs a centre
  /// disc; the preset gives it a radius of 0.3 of the inscribed radius.
  static KeyGroupNode dPad({
    required String id,
    String? up,
    String? right,
    String? down,
    String? left,
    String? center,
    KeyShape shape = const KeyShape.ellipse(),
    KeyGroupTouch touch = KeyGroupTouch.chord,
    double chordAngle = 30,
  }) => KeyGroupNode.partitioned(
    id: id,
    sectorIds: [
      up ?? '$id.up',
      right ?? '$id.right',
      down ?? '$id.down',
      left ?? '$id.left',
    ],
    shape: shape,
    centerId: center,
    centerRadius: center == null ? 0 : 0.3,
    touch: touch,
    chordAngle: chordAngle,
    semanticLabel: 'D-pad',
  );

  /// The [dPad] members on a cross polygon.
  static KeyGroupNode cross({
    required String id,
    String? up,
    String? right,
    String? down,
    String? left,
    String? center,
    KeyShape shape = const KeyShape.polygon([
      Offset(1 / 3, 0),
      Offset(2 / 3, 0),
      Offset(2 / 3, 1 / 3),
      Offset(1, 1 / 3),
      Offset(1, 2 / 3),
      Offset(2 / 3, 2 / 3),
      Offset(2 / 3, 1),
      Offset(1 / 3, 1),
      Offset(1 / 3, 2 / 3),
      Offset(0, 2 / 3),
      Offset(0, 1 / 3),
      Offset(1 / 3, 1 / 3),
    ]),
    KeyGroupTouch touch = KeyGroupTouch.chord,
    double chordAngle = 30,
  }) => KeyGroupNode.partitioned(
    id: id,
    sectorIds: [
      up ?? '$id.up',
      right ?? '$id.right',
      down ?? '$id.down',
      left ?? '$id.left',
    ],
    shape: shape,
    centerId: center,
    centerRadius: center == null ? 0 : 0.3,
    touch: touch,
    chordAngle: chordAngle,
    semanticLabel: 'D-pad',
  );

  /// Four [buttonSize] buttons around a centre, for ABXY.
  ///
  /// [top], [right], [bottom] and [left] are the member ids, clockwise
  /// from the top. The frame is one unit square and the default plate is
  /// the ellipse fitted to it, so the buttons sit on a round plate; pass a
  /// different button shape, size or [outline] for other clusters.
  static KeyGroupNode diamond({
    required String id,
    required String top,
    required String right,
    required String bottom,
    required String left,
    KeyShape buttonShape = const KeyShape.ellipse(),
    double buttonSize = 0.36,
    KeyGroupOutline outline = const KeyGroupOutline.plate(KeyShape.ellipse()),
    KeyGroupTouch touch = KeyGroupTouch.independent,
    double chordAngle = 30,
  }) {
    if (!buttonSize.isFinite || buttonSize <= 0 || buttonSize > 1) {
      throw ArgumentError.value(
        buttonSize,
        'buttonSize',
        'A diamond button must fit the one-unit group frame',
      );
    }
    final inset = (1 - buttonSize) / 2;
    final far = 1 - buttonSize;
    CanvasChild member(String memberId, double x, double y) => CanvasChild(
      KeySlot(memberId, shape: buttonShape),
      x: x,
      y: y,
      width: buttonSize,
      height: buttonSize,
    );
    return KeyGroupNode(
      id: id,
      width: 1,
      height: 1,
      outline: outline,
      touch: touch,
      chordAngle: chordAngle,
      members: [
        member(top, inset, 0),
        member(right, far, inset),
        member(bottom, inset, far),
        member(left, 0, inset),
      ],
    );
  }

  /// Arrows in a 3 by 2 frame: [up] over [down], [left] and [right] beside
  /// it, on the union of their outlines.
  static KeyGroupNode invertedT({
    required String id,
    String up = 'up',
    String left = 'left',
    String down = 'down',
    String right = 'right',
    KeyGroupOutline outline = const KeyGroupOutline.union(),
    KeyGroupTouch touch = KeyGroupTouch.independent,
    double chordAngle = 30,
  }) => KeyGroupNode(
    id: id,
    width: 3,
    height: 2,
    outline: outline,
    touch: touch,
    chordAngle: chordAngle,
    members: [
      CanvasChild(KeySlot(up), x: 1, y: 0, width: 1, height: 1),
      CanvasChild(KeySlot(left), x: 0, y: 1, width: 1, height: 1),
      CanvasChild(KeySlot(down), x: 1, y: 1, width: 1, height: 1),
      CanvasChild(KeySlot(right), x: 2, y: 1, width: 1, height: 1),
    ],
  );
}

/// The direction [degreesClockwiseFromUp] points, as a unit vector with y
/// growing down.
///
/// Internal: not exported from the main library.
@internal
Offset groupDirection(double degreesClockwiseFromUp) {
  final radians = degreesClockwiseFromUp * math.pi / 180;
  return Offset(math.sin(radians), -math.cos(radians));
}

/// The points of [path] sampled along its contours, in path order.
///
/// Internal: not exported from the main library.
@internal
List<Offset> samplePathPoints(Path path) {
  final points = <Offset>[];
  for (final metric in path.computeMetrics()) {
    final length = metric.length;
    if (length <= 0) continue;
    final steps = (length / 2).ceil().clamp(16, 220);
    for (var step = 0; step < steps; step++) {
      final point = metric.getTangentForOffset(length * step / steps)?.position;
      if (point == null) continue;
      if (points.isEmpty || points.last != point) points.add(point);
    }
  }
  return points;
}

/// The outline of [shape] in [rect] as points in order, running clockwise
/// on screen.
///
/// Internal: not exported from the main library.
@internal
List<Offset> plateOutlinePoints(KeyShape shape, Rect rect) {
  final List<Offset> points;
  if (shape is PolygonKeyShape) {
    points = polygonPointsIn(rect, shape.vertices);
  } else if (shape is RegularPolygonKeyShape) {
    points = shape.pointsIn(rect);
  } else {
    points = samplePathPoints(shape.pathFor(rect));
  }
  if (points.length >= 3 && signedPolygonArea(points) < 0) {
    return points.reversed.toList();
  }
  return points;
}

/// How far the middle of [rect] is from the outline of [shape] in it: the
/// radius of the largest centred disc the shape contains.
///
/// Internal: not exported from the main library.
@internal
double inscribedRadiusIn(KeyShape shape, Rect rect) {
  if (shape is EllipseKeyShape) return math.min(rect.width, rect.height) / 2;
  final points = plateOutlinePoints(shape, rect);
  if (points.length < 2) return 0;
  var best = double.infinity;
  for (var i = 0; i < points.length; i++) {
    final distance = _distanceToSegment(
      rect.center,
      points[i],
      points[(i + 1) % points.length],
    );
    if (distance < best) best = distance;
  }
  return best.isFinite ? best : 0;
}

/// Where the ray from [center] along [direction] leaves the outline
/// [points], and the edge it leaves by, or null when it never does.
///
/// Internal: not exported from the main library.
@internal
(Offset, int)? rayOutlineExit(
  List<Offset> points,
  Offset center,
  Offset direction,
) {
  var bestT = double.infinity;
  (Offset, int)? best;
  for (var i = 0; i < points.length; i++) {
    final a = points[i];
    final edge = points[(i + 1) % points.length] - a;
    final denominator = _cross(edge, direction);
    if (denominator.abs() <= 1e-12) continue;
    final toCenter = center - a;
    final along = _cross(toCenter, direction) / denominator;
    final t = _cross(toCenter, edge) / denominator;
    if (along < -1e-9 || along > 1 + 1e-9 || t <= 1e-9 || t >= bestT) continue;
    bestT = t;
    best = (center + direction * t, i);
  }
  return best;
}

/// The point where [shape]'s outline in [rect] meets the ray from the
/// rect's centre at [degreesClockwiseFromUp], or null when it never does.
///
/// Internal: not exported from the main library.
@internal
Offset? outlinePointAlongRay(
  KeyShape shape,
  Rect rect,
  double degreesClockwiseFromUp,
) => rayOutlineExit(
  plateOutlinePoints(shape, rect),
  rect.center,
  groupDirection(degreesClockwiseFromUp),
)?.$1;

/// The slice of [shape] in [rect] between [startDegrees] and
/// [startDegrees] plus [sweepDegrees], outside a centre disc of
/// [innerRadius] pixels, as points in order.
///
/// Empty when a boundary ray never meets the outline. The slice is the
/// shape a partitioned group's sector uses before the key spacing insets
/// it.
///
/// Internal: not exported from the main library.
@internal
List<Offset> partitionSlicePoints({
  required KeyShape shape,
  required Rect rect,
  required double startDegrees,
  required double sweepDegrees,
  required double innerRadius,
}) {
  final outline = plateOutlinePoints(shape, rect);
  if (outline.length < 3) return const [];
  final center = rect.center;
  final startExit = rayOutlineExit(
    outline,
    center,
    groupDirection(startDegrees),
  );
  final endExit = rayOutlineExit(
    outline,
    center,
    groupDirection(startDegrees + sweepDegrees),
  );
  if (startExit == null || endExit == null) return const [];
  final (startPoint, startEdge) = startExit;
  final (endPoint, endEdge) = endExit;
  final chain = <Offset>[startPoint];
  if (startEdge != endEdge) {
    var index = (startEdge + 1) % outline.length;
    var guard = 0;
    while (index != (endEdge + 1) % outline.length) {
      chain.add(outline[index]);
      index = (index + 1) % outline.length;
      if (++guard > outline.length) return const [];
    }
  }
  chain.add(endPoint);
  // A boundary ray can leave the outline exactly at a vertex, which the
  // walk then visits twice.
  if (innerRadius <= 0) {
    return _withoutConsecutiveDuplicates([center, ...chain]);
  }
  final innerStart = center + groupDirection(startDegrees) * innerRadius;
  final innerEnd =
      center + groupDirection(startDegrees + sweepDegrees) * innerRadius;
  final arc = <Offset>[];
  final steps = math.max(2, (sweepDegrees / 3).ceil());
  for (var step = 1; step < steps; step++) {
    final angle = startDegrees + sweepDegrees - sweepDegrees * step / steps;
    arc.add(center + groupDirection(angle) * innerRadius);
  }
  return _withoutConsecutiveDuplicates([
    innerStart,
    ...chain,
    innerEnd,
    ...arc,
  ]);
}

/// [points] with runs of equal neighbours collapsed to one, and a closing
/// point that repeats the first dropped.
List<Offset> _withoutConsecutiveDuplicates(List<Offset> points) {
  final result = <Offset>[];
  for (final point in points) {
    if (result.isEmpty || result.last != point) result.add(point);
  }
  if (result.length > 1 && result.first == result.last) result.removeLast();
  return result;
}

/// The outline of one slice of [plateShape] in [rect], inset by [inset]
/// pixels on every edge, its corners rounded by [cornerRadius].
///
/// The slice is the shape intersected with its wedge — the sector from
/// [startDegrees] sweeping [sweepDegrees] — minus a centre disc of
/// [innerRadius] pixels, all of it then inset: the outline moves inward,
/// the wedge's sides move parallel inward, and the disc grows by the
/// inset, so neighbouring slices keep exactly twice [inset] between them
/// and a centre disc member the same.
///
/// Internal: not exported from the main library.
@internal
Path sliceOutlinePath({
  required KeyShape plateShape,
  required Rect rect,
  required double startDegrees,
  required double sweepDegrees,
  required double innerRadius,
  required double inset,
  required double cornerRadius,
}) {
  final outline = _offsetOutlinePoints(plateShape, rect, inset);
  if (outline.length < 3) return Path();
  final center = rect.center;
  final dirStart = groupDirection(startDegrees);
  final dirEnd = groupDirection(startDegrees + sweepDegrees);
  // The wedge sides moved inward: each line runs along its ray, shifted
  // toward the sector's interior by the inset.
  final startLinePoint = center + _rotateClockwise(dirStart) * inset;
  final endLinePoint = center + _rotateCounterClockwise(dirEnd) * inset;
  var points = _clipPolygonByLine(outline, startLinePoint, dirStart, true);
  points = _clipPolygonByLine(points, endLinePoint, dirEnd, false);
  if (points.length < 3) return Path();
  final discRadius = innerRadius + inset;
  if (discRadius > 0) {
    points = _withoutDisc(
      points,
      center,
      discRadius,
      startDegrees + sweepDegrees / 2,
    );
    if (points.length < 3) return Path();
  }
  return roundedPolygonPath(points, cornerRadius);
}

/// The direction [vector] turned a quarter turn clockwise on screen.
Offset _rotateClockwise(Offset vector) => Offset(-vector.dy, vector.dx);

/// The direction [vector] turned a quarter turn counter-clockwise.
Offset _rotateCounterClockwise(Offset vector) => Offset(vector.dy, -vector.dx);

/// [points] clipped to one side of the line through [linePoint] along
/// [direction]: where [direction] turns the kept side is positive-cross
/// when [keepPositive] holds, and negative-cross otherwise.
List<Offset> _clipPolygonByLine(
  List<Offset> points,
  Offset linePoint,
  Offset direction,
  bool keepPositive,
) {
  double side(Offset point) {
    final toPoint = point - linePoint;
    final cross = direction.dx * toPoint.dy - direction.dy * toPoint.dx;
    return keepPositive ? cross : -cross;
  }

  final result = <Offset>[];
  for (var i = 0; i < points.length; i++) {
    final current = points[i];
    final previous = points[(i + points.length - 1) % points.length];
    final currentSide = side(current);
    final previousSide = side(previous);
    final currentIn = currentSide >= -1e-9;
    final previousIn = previousSide >= -1e-9;
    if (currentIn != previousIn) {
      final t = previousSide / (previousSide - currentSide);
      result.add(
        Offset(
          previous.dx + (current.dx - previous.dx) * t,
          previous.dy + (current.dy - previous.dy) * t,
        ),
      );
    }
    if (currentIn) result.add(current);
  }
  return result;
}

/// [points] with the disc of [radius] around [center] taken out.
///
/// The part of the boundary inside the disc is replaced by the arc between
/// the two crossings, bulging toward the sector's [midDegrees] direction.
/// A polygon the disc does not touch is unchanged; one it swallows is
/// empty.
List<Offset> _withoutDisc(
  List<Offset> points,
  Offset center,
  double radius,
  double midDegrees,
) {
  bool inside(Offset point) => (point - center).distance < radius - 1e-9;
  final outside = <Offset>[];
  final crossings = <Offset>[];
  for (var i = 0; i < points.length; i++) {
    final a = points[i];
    final b = points[(i + 1) % points.length];
    final aIn = inside(a);
    final bIn = inside(b);
    if (!aIn) outside.add(a);
    if (aIn && bIn) continue;
    if (!aIn && !bIn) {
      // Both endpoints are outside, yet the segment itself can still cut
      // through the disc (for instance the straight chord of a two-sector
      // half-plate).
      for (final crossing in _circleChordCrossings(a, b, center, radius)) {
        crossings.add(crossing);
        outside.add(crossing);
      }
      continue;
    }
    // The edge crosses the circle once.
    final crossing = _circleCrossing(a, b, center, radius);
    if (crossing == null) continue;
    crossings.add(crossing);
    outside.add(crossing);
  }
  if (crossings.isEmpty) {
    // Either untouched, or swallowed whole.
    return outside.length >= 3 ? points : const [];
  }
  if (outside.length < 2 || crossings.length != 2) return const [];
  // The two crossings split the outside chain into the long way round the
  // plate and the short hop across the disc's mouth, where the boundary
  // points inside the disc were dropped. The plate's chain is the long
  // one; the arc closes it through the sector's middle angle.
  final firstAt = outside.indexWhere(
    (point) => identical(point, crossings.first),
  );
  final secondAt = outside.indexWhere(
    (point) => identical(point, crossings.last),
  );
  if (firstAt < 0 || secondAt < 0) return const [];
  final forward = outside.sublist(firstAt, secondAt + 1);
  final backward = [
    ...outside.sublist(secondAt),
    ...outside.sublist(0, firstAt + 1),
  ];
  final result = List<Offset>.from(
    forward.length >= backward.length ? forward : backward,
  );
  double angleOf(Offset point) {
    final offset = point - center;
    return (math.atan2(offset.dx, -offset.dy) * 180 / math.pi) % 360;
  }

  final from = angleOf(result.last);
  final to = angleOf(result.first);
  final mid = midDegrees % 360;
  // Choose the direction from `from` to `to` that passes through `mid`.
  var clockwise = (to - from) % 360;
  final throughMid = (mid - from) % 360;
  if (throughMid > clockwise) clockwise -= 360;
  final steps = math.max(2, (clockwise.abs() / 5).ceil());
  for (var step = 1; step < steps; step++) {
    result.add(
      center + groupDirection(from + clockwise * step / steps) * radius,
    );
  }
  return _withoutConsecutiveDuplicates(result);
}

/// The two crossings where the segment [a]-[b] enters and exits the
/// interior of the circle of [radius] around [center], or empty when it
/// misses or only grazes the circle.
List<Offset> _circleChordCrossings(
  Offset a,
  Offset b,
  Offset center,
  double radius,
) {
  final edge = b - a;
  final offset = a - center;
  final qa = edge.distanceSquared;
  if (qa == 0) return const [];
  final qb = 2 * (offset.dx * edge.dx + offset.dy * edge.dy);
  final qc = offset.distanceSquared - radius * radius;
  final discriminant = qb * qb - 4 * qa * qc;
  if (discriminant <= 1e-12) return const [];
  final root = math.sqrt(discriminant);
  final t1 = (-qb - root) / (2 * qa);
  final t2 = (-qb + root) / (2 * qa);
  if (t1 < -1e-9 || t2 > 1 + 1e-9 || t2 - t1 <= 1e-9) return const [];
  return [a + edge * t1.clamp(0.0, 1.0), a + edge * t2.clamp(0.0, 1.0)];
}

/// Where the segment [a]-[b] crosses the circle of [radius] around
/// [center], or null when it misses.
Offset? _circleCrossing(Offset a, Offset b, Offset center, double radius) {
  final edge = b - a;
  final offset = a - center;
  final qa = edge.distanceSquared;
  if (qa == 0) return null;
  final qb = 2 * (offset.dx * edge.dx + offset.dy * edge.dy);
  final qc = offset.distanceSquared - radius * radius;
  final discriminant = qb * qb - 4 * qa * qc;
  if (discriminant < 0) return null;
  final root = math.sqrt(discriminant);
  for (final t in [(-qb - root) / (2 * qa), (-qb + root) / (2 * qa)]) {
    if (t >= -1e-9 && t <= 1 + 1e-9) {
      return a + edge * t.clamp(0.0, 1.0);
    }
  }
  return null;
}

/// The outline of [shape] in [rect] moved inward by [inset] pixels, as
/// points in clockwise order.
List<Offset> _offsetOutlinePoints(KeyShape shape, Rect rect, double inset) {
  List<Offset> clockwise(List<Offset> points) =>
      points.length >= 3 && signedPolygonArea(points) < 0
      ? points.reversed.toList()
      : points;
  if (inset <= 0) return plateOutlinePoints(shape, rect);
  if (shape is EllipseKeyShape) {
    final rx = rect.width / 2 - inset;
    final ry = rect.height / 2 - inset;
    if (rx <= 0 || ry <= 0) return const [];
    final center = rect.center;
    return clockwise([
      for (var step = 0; step < 72; step++)
        Offset(
          center.dx + rx * math.cos(step * 2 * math.pi / 72),
          center.dy + ry * math.sin(step * 2 * math.pi / 72),
        ),
    ]);
  }
  if (shape is PolygonKeyShape) {
    final points = insetPolygonPoints(
      polygonPointsIn(rect, shape.vertices),
      inset,
    );
    return points == null ? const [] : clockwise(points);
  }
  if (shape is RegularPolygonKeyShape) {
    final points = insetPolygonPoints(shape.pointsIn(rect), inset);
    return points == null ? const [] : clockwise(points);
  }
  final deflated = rect.deflate(inset);
  if (deflated.width <= 0 || deflated.height <= 0) return const [];
  final path = shape.usesOutlineSpacing
      ? shape.outlinePathFor(rect, inset, 0)
      : shape.pathFor(deflated);
  return clockwise(samplePathPoints(path));
}

/// The plate outline of a free-form group in its fitted [frame], or null
/// for no plate.
///
/// [members] are the placed member geometries, used for the hull and the
/// union. [scale] is how many pixels one group unit is, [defaultPadding]
/// the theme's default group padding in units, and [cornerRadius] the
/// theme's key corner radius in pixels.
///
/// Internal: not exported from the main library.
@internal
Path? groupPlatePath({
  required KeyGroupOutline outline,
  required Rect frame,
  required double scale,
  required List<KeyGeometry> members,
  required double defaultPadding,
  required double cornerRadius,
}) {
  if (outline.isNone || members.isEmpty) return null;
  if (outline.isPlate) {
    final shape = outline.plateShape!;
    final padPx = (outline.padding ?? 0) * scale;
    if (shape is PolygonKeyShape) {
      final points = polygonPointsIn(frame, shape.vertices);
      final grown = outsetPolygonPoints(points, padPx) ?? points;
      return roundedPolygonPath(grown, cornerRadius);
    }
    if (shape is RegularPolygonKeyShape) {
      final points = shape.pointsIn(frame);
      final grown = outsetPolygonPoints(points, padPx) ?? points;
      return roundedPolygonPath(grown, cornerRadius);
    }
    final grownRect = frame.inflate(padPx);
    return shape.usesOutlineSpacing
        ? shape.outlinePathFor(grownRect, 0, cornerRadius)
        : shape.pathFor(grownRect);
  }
  final padPx = (outline.padding ?? defaultPadding) * scale;
  if (outline.isHull) {
    final points = <Offset>[
      for (final member in members) ...samplePathPoints(member.outlinePath),
    ];
    if (points.length < 3) return null;
    final hull = convexHullPoints(points);
    if (hull.length < 3) return null;
    final grown = outsetPolygonPoints(hull, padPx) ?? hull;
    return roundedPolygonPath(grown, cornerRadius);
  }
  // The union: each member outline grown, combined into one outline.
  Path? result;
  for (final member in members) {
    final points = samplePathPoints(member.outlinePath);
    if (points.length < 3) continue;
    final grown = outsetPolygonPoints(points, padPx) ?? points;
    final path = roundedPolygonPath(grown, cornerRadius);
    result = result == null
        ? path
        : Path.combine(PathOperation.union, result, path);
  }
  return result;
}

double _cross(Offset a, Offset b) => a.dx * b.dy - a.dy * b.dx;

double _distanceToSegment(Offset point, Offset a, Offset b) {
  final ab = b - a;
  final lengthSquared = ab.distanceSquared;
  if (lengthSquared == 0) return (point - a).distance;
  final t = ((point - a).dx * ab.dx + (point - a).dy * ab.dy) / lengthSquared;
  return (point - (a + ab * t.clamp(0.0, 1.0))).distance;
}
