import 'dart:math' as math;
import 'dart:ui' show Offset, Path, PathOperation, Rect, Size;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show Axis, EdgeInsets;
import 'package:flutter/services.dart' show PhysicalKeyboardKey;

import 'floating_sensor.dart';
import 'key_cutout.dart';
import 'key_geometry.dart';
import 'key_group.dart';
import 'key_shape.dart';
import 'polygon_outline.dart';
import 'keyboard_layout.dart';
import 'layout_node.dart';
import 'sensor_geometry.dart';

/// The box and spacing a layout is resolved into.
///
/// One unit is [unitHeight], normally `keyHeight * scale`. A row is one unit
/// tall; see [resolveLayout] for how [bodyUnits] and [height] change that.
@immutable
class LayoutMetrics {
  /// Creates metrics for a keyboard body [width] wide.
  ///
  /// [unitHeight] is the height of one row unit. [height] is an explicit body
  /// height, which overrides the unit. [bodyUnits] fixes the height in units,
  /// so switching layers never resizes the keyboard; it defaults to the
  /// layout's own units. [keyGap] is the space between neighbouring keycaps,
  /// split evenly between them, and [padding] is the outer inset around the
  /// keys.
  const LayoutMetrics({
    required this.width,
    required this.unitHeight,
    this.height,
    this.bodyUnits,
    this.keyGap = Size.zero,
    this.padding = EdgeInsets.zero,
    this.keyCornerRadius = 0,
    this.groupDefaultPadding = 0.1,
  });

  /// The width of the keyboard body.
  final double width;

  /// The height of one row unit before [height] overrides it.
  final double unitHeight;

  /// An explicit body height. Null sizes the body from its units.
  final double? height;

  /// The height in units, shared by every layout of a keymap.
  ///
  /// Null uses the layout's own intrinsic units.
  final double? bodyUnits;

  /// The gap between neighbouring keycaps, horizontally and vertically.
  final Size keyGap;

  /// The outer inset around the keys.
  final EdgeInsets padding;

  /// The corner radius outline-spaced (polygon) keys round their inset
  /// corners by, already scaled for this keyboard.
  ///
  /// The theme's key corner radius, as `keyboardBodyMetrics` and the
  /// true-unit metrics supply it. Zero keeps polygon corners sharp.
  final double keyCornerRadius;

  /// How far a key group's hull or union plate grows when its outline
  /// leaves the padding at the theme default, in group units.
  ///
  /// The theme's default group padding, as `keyboardBodyMetrics` and the
  /// true-unit metrics supply it.
  final double groupDefaultPadding;

  @override
  bool operator ==(Object other) =>
      other is LayoutMetrics &&
      other.width == width &&
      other.unitHeight == unitHeight &&
      other.height == height &&
      other.bodyUnits == bodyUnits &&
      other.keyGap == keyGap &&
      other.padding == padding &&
      other.keyCornerRadius == keyCornerRadius &&
      other.groupDefaultPadding == groupDefaultPadding;

  @override
  int get hashCode => Object.hash(
    width,
    unitHeight,
    height,
    bodyUnits,
    keyGap,
    padding,
    keyCornerRadius,
    groupDefaultPadding,
  );

  @override
  String toString() =>
      'LayoutMetrics(width: $width, unitHeight: $unitHeight, '
      'height: $height, bodyUnits: $bodyUnits, keyGap: $keyGap, '
      'padding: $padding)';
}

/// A scroll strip of a resolved layout.
///
/// The strip's [viewport] is where it sits in the keyboard body; its keys are
/// in content coordinates, which the keyboard shifts by the scroll offset.
@immutable
class ScrollStripGeometry {
  /// Creates a strip.
  const ScrollStripGeometry({
    required this.id,
    required this.parentId,
    required this.axis,
    required this.viewport,
    required this.contentExtent,
    required this.shouldSnapToPages,
    required this.keyIds,
    required this.firstFocusOrder,
    int? paintOrder,
  }) : paintOrder = paintOrder ?? firstFocusOrder;

  /// The id of the [ScrollNode] this strip comes from.
  final String id;

  /// The id of the strip this one is nested in, or null at the top level.
  final String? parentId;

  /// The direction the content scrolls in.
  final Axis axis;

  /// The visible part, in keyboard body coordinates.
  final Rect viewport;

  /// The full length of the content along [axis].
  final double contentExtent;

  /// Whether a drag settles on whole pages.
  final bool shouldSnapToPages;

  /// The keys this strip shows itself, in content order.
  ///
  /// The keys of a nested strip belong to that strip, not to this one.
  final List<String> keyIds;

  /// The focus order of the first key placed inside the strip.
  final int firstFocusOrder;

  /// The stacking position of the strip, from back to front.
  ///
  /// It follows placement order like [KeyGeometry.paintOrder], so a
  /// [CanvasNode] can stack a strip among its other children.
  final int paintOrder;

  /// The visible length along [axis].
  double get visibleExtent => switch (axis) {
    Axis.horizontal => viewport.width,
    Axis.vertical => viewport.height,
  };

  /// Whether the content is longer than the visible part.
  bool get canScroll => contentExtent > visibleExtent;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ScrollStripGeometry &&
          other.id == id &&
          other.parentId == parentId &&
          other.axis == axis &&
          other.viewport == viewport &&
          other.contentExtent == contentExtent &&
          other.shouldSnapToPages == shouldSnapToPages &&
          listEquals(other.keyIds, keyIds) &&
          other.firstFocusOrder == firstFocusOrder &&
          other.paintOrder == paintOrder;

  @override
  int get hashCode => Object.hash(
    id,
    parentId,
    axis,
    viewport,
    contentExtent,
    shouldSnapToPages,
    Object.hashAll(keyIds),
    firstFocusOrder,
    paintOrder,
  );

  @override
  String toString() =>
      'ScrollStripGeometry($id, axis: $axis, viewport: $viewport, '
      'contentExtent: $contentExtent)';
}

/// The resolved keys, sensors and body size of one layout.
@immutable
class LayoutResolution {
  /// Creates a resolution.
  const LayoutResolution({
    required this.geometry,
    required this.size,
    this.strips = const [],
    this.sensors = const {},
    this.groups = const [],
  });

  /// Where each key of the layout is.
  final Map<String, KeyGeometry> geometry;

  /// Where each sensor of the layout is, by sensor id.
  final Map<String, SensorGeometry> sensors;

  /// The size of the body the geometry was resolved in.
  final Size size;

  /// The scroll strips of the layout, nested strips included.
  final List<ScrollStripGeometry> strips;

  /// Where each key group of the layout is, in placement order.
  final List<KeyGroupGeometry> groups;
}

/// Resolves [layout] into the geometry of each of its keys and sensors and its
/// body size.
///
/// [metrics] gives the body width and one row unit. The body height is the
/// number of units times the unit, plus [LayoutMetrics.padding]; an explicit
/// [LayoutMetrics.height] instead sets the unit to `height / units`, and
/// [LayoutMetrics.bodyUnits] replaces the layout's own unit count.
///
/// This resolves [KeyboardLayout.root], the scrolling part. Use
/// [resolveLayoutSplit] to resolve a layout with a
/// [KeyboardLayout.pinnedRoot] as well.
///
/// The result is a pure function of its arguments: there is no ambient text
/// direction, so a row always runs left to right. Keys are numbered by
/// [KeyGeometry.focusOrder] in reading order; sensors have no focus order.
///
/// Throws an [ArgumentError] if the layout does not pass
/// [KeyboardLayout.validate].
LayoutResolution resolveLayoutFully(
  KeyboardLayout layout,
  LayoutMetrics metrics,
) {
  final resolver = _LayoutResolver(layout, metrics);
  final geometry = resolver.resolveKeys();
  return LayoutResolution(
    geometry: geometry,
    sensors: resolver.sensors,
    size: resolver.size,
    strips: resolver.strips,
    groups: resolver.groups,
  );
}

/// Resolves [layout] into the geometry of each of its keys.
///
/// See [resolveLayoutFully] for how [metrics] sizes the body.
Map<String, KeyGeometry> resolveLayout(
  KeyboardLayout layout,
  LayoutMetrics metrics,
) => resolveLayoutFully(layout, metrics).geometry;

/// The body size [resolveLayout] uses for [layout] and [metrics].
Size resolveLayoutSize(KeyboardLayout layout, LayoutMetrics metrics) =>
    resolveLayoutFully(layout, metrics).size;

/// The resolved scrolling and pinned parts of a layout.
@immutable
class LayoutSplitResolution {
  /// Creates a split resolution.
  const LayoutSplitResolution({
    required this.scrolling,
    required this.pinned,
    required this.scrollingViewportHeight,
  });

  /// The keys of [KeyboardLayout.root], laid out at their full height.
  final LayoutResolution scrolling;

  /// The keys of [KeyboardLayout.pinnedRoot], in their own coordinate space.
  final LayoutResolution pinned;

  /// The visible height of the scrolling part.
  ///
  /// [scrolling] is at least this tall; it is taller when the grid scrolls.
  final double scrollingViewportHeight;
}

/// Resolves [layout] into its scrolling and pinned parts.
///
/// [metrics] describes the whole key area. The pinned part keeps its natural
/// height at the bottom of the area. The scrolling part gets what is left and,
/// when that is more than it needs, grows into it; when it is less, the part
/// keeps its natural height and scrolls inside
/// [LayoutSplitResolution.scrollingViewportHeight].
///
/// Without a [KeyboardLayout.pinnedRoot] it is [resolveLayoutFully] with an
/// empty pinned part, so nothing about the scrolling part changes.
LayoutSplitResolution resolveLayoutSplit(
  KeyboardLayout layout,
  LayoutMetrics metrics,
) {
  final pinnedRoot = layout.pinnedRoot;
  if (pinnedRoot == null) {
    final scrolling = resolveLayoutFully(layout, metrics);
    return LayoutSplitResolution(
      scrolling: scrolling,
      pinned: const LayoutResolution(
        geometry: <String, KeyGeometry>{},
        size: Size.zero,
      ),
      scrollingViewportHeight: scrolling.size.height,
    );
  }

  layout.validate();

  List<FloatingSensor> floatingIn(LayoutNode tree) {
    if (layout.floatingSensors.isEmpty) return const [];
    final keys = fixedKeyIds(tree).toSet();
    return [
      for (final sensor in layout.floatingSensors)
        if (keys.containsAll(sensor.between)) sensor,
    ];
  }

  Map<String, PhysicalKeyboardKey> physicalIn(LayoutNode tree) {
    if (layout.physicalKeys.isEmpty) return const {};
    final keys = walkLayout(
      tree,
    ).whereType<KeySlot>().map((slot) => slot.id).toSet();
    return {
      for (final entry in layout.physicalKeys.entries)
        if (keys.contains(entry.key)) entry.key: entry.value,
    };
  }

  final padding = metrics.padding;
  final unit = metrics.unitHeight;
  final scrollUnits = layout.intrinsicUnits;
  final pinnedUnits = layout.pinnedUnits;
  final contentHeight = metrics.height != null
      ? math.max(0.0, metrics.height! - padding.vertical)
      : (metrics.bodyUnits ?? (scrollUnits + pinnedUnits)) * unit;

  final pinnedHeight = math.min(pinnedUnits * unit, contentHeight);
  final viewportHeight = contentHeight - pinnedHeight;
  final naturalScrollHeight = scrollUnits * unit;
  final scrollHeight = viewportHeight >= naturalScrollHeight
      ? viewportHeight
      : naturalScrollHeight;

  final horizontalPadding = EdgeInsets.only(
    left: padding.left,
    right: padding.right,
  );
  return LayoutSplitResolution(
    scrolling: resolveLayoutFully(
      KeyboardLayout(
        layout.id,
        layout.root,
        floatingSensors: floatingIn(layout.root),
        physicalKeys: physicalIn(layout.root),
      ),
      LayoutMetrics(
        width: metrics.width,
        unitHeight: unit,
        height: scrollHeight,
        bodyUnits: scrollUnits,
        keyGap: metrics.keyGap,
        padding: horizontalPadding,
        keyCornerRadius: metrics.keyCornerRadius,
        groupDefaultPadding: metrics.groupDefaultPadding,
      ),
    ),
    pinned: resolveLayoutFully(
      KeyboardLayout(
        layout.id,
        pinnedRoot,
        floatingSensors: floatingIn(pinnedRoot),
        physicalKeys: physicalIn(pinnedRoot),
      ),
      LayoutMetrics(
        width: metrics.width,
        unitHeight: unit,
        height: pinnedHeight,
        bodyUnits: pinnedUnits,
        keyGap: metrics.keyGap,
        padding: horizontalPadding,
        keyCornerRadius: metrics.keyCornerRadius,
        groupDefaultPadding: metrics.groupDefaultPadding,
      ),
    ),
    scrollingViewportHeight: viewportHeight,
  );
}

class _LayoutResolver {
  _LayoutResolver(this._layout, this._metrics) {
    _layout.validate();
    final double units = _metrics.bodyUnits ?? _layout.intrinsicUnits;
    if (_metrics.height != null) {
      final double available = math.max(
        0.0,
        _metrics.height! - _metrics.padding.vertical,
      );
      _unit = units > 0 ? available / units : _metrics.unitHeight;
      _contentHeight = available;
    } else {
      _unit = _metrics.unitHeight;
      _contentHeight = units * _unit;
    }
    _content = Rect.fromLTWH(
      _metrics.padding.left,
      _metrics.padding.top,
      math.max(0.0, _metrics.width - _metrics.padding.horizontal),
      _contentHeight,
    );
  }

  final KeyboardLayout _layout;
  final LayoutMetrics _metrics;
  final Map<String, KeyGeometry> _geometry = {};
  final Map<String, SensorGeometry> _sensors = {};
  final Map<String, KeyGroupGeometry> _groups = {};
  final List<ScrollStripGeometry> _strips = [];
  final List<String> _stripStack = [];
  late final double _unit;
  late final double _contentHeight;
  late final Rect _content;
  int _focusOrder = 0;
  int _paintOrder = 0;

  Size get size => Size(
    _metrics.width,
    _metrics.height ?? _contentHeight + _metrics.padding.vertical,
  );

  /// The strips placed so far, in placement order.
  List<ScrollStripGeometry> get strips => List.unmodifiable(_strips);

  /// The sensors placed so far, by sensor id.
  Map<String, SensorGeometry> get sensors => Map.unmodifiable(_sensors);

  /// The key groups placed so far, in placement order.
  List<KeyGroupGeometry> get groups => List.unmodifiable(_groups.values);

  Map<String, KeyGeometry> resolveKeys() {
    _place(_layout.root, _content);
    final fixedKeys = _layout.floatingSensors.isEmpty
        ? const <String>[]
        : fixedKeyIds(_layout.root).toList();
    for (final sensor in _layout.floatingSensors) {
      _placeFloating(sensor, fixedKeys);
    }
    return _geometry;
  }

  /// Places [sensor] between its keys and cuts every keycap it reaches.
  void _placeFloating(FloatingSensor sensor, List<String> fixedKeys) {
    final keys = [for (final id in sensor.between) _geometry[id]!];
    final shortest = keys
        .map((key) => key.hitBounds.shortestSide)
        .reduce(math.min);
    // What all cells share, which is a corner, an edge or, for a single key,
    // its cell. Cells apart from each other leave a negative size, whose
    // middle is the middle of the space between them. Unlike an average of the
    // cells, this stays on the corner when they differ in size or are staggered.
    // Turned cells share a turned polygon, so the shared part is found by
    // clipping one cell's outline by the others in body coordinates; an
    // empty clip falls back to the shared part of the cells' bounds.
    final center = _sharedCenter(keys);
    final radius = shortest * sensor.size / 2;
    _sensors[sensor.id] = SensorGeometry(
      bounds: Rect.fromCircle(center: center, radius: radius),
      shape: const KeyShape.ellipse(),
      paintOrder: _paintOrder++,
      isFloating: true,
    );

    final cutout = KeyCutout(
      center: center,
      radius: radius + _metrics.keyGap.shortestSide,
    );
    final fixedGroupIds = <String>{};
    for (final id in fixedKeys) {
      final key = _geometry[id]!;
      if (key.groupId != null) fixedGroupIds.add(key.groupId!);
      // Measured in the key's own frame, where the keycap is a rectangle
      // again; turning preserves distances, so this is the body's measure.
      final localCenter = key.toLocal(center);
      final nearest = Offset(
        localCenter.dx.clamp(key.keycap.left, key.keycap.right),
        localCenter.dy.clamp(key.keycap.top, key.keycap.bottom),
      );
      if ((nearest - localCenter).distance >= cutout.radius) continue;
      _geometry[id] = key.withCutouts([...key.cutouts, cutout]);
    }
    // Any fixed group plate reached by the cutout is cut like a keycap,
    // even when the sensor sits over the plate between members without
    // reaching a member keycap.
    for (final groupId in fixedGroupIds) {
      final group = _groups[groupId];
      final plate = group?.platePath;
      if (group == null || plate == null || group.cutouts.contains(cutout)) {
        continue;
      }
      final bounds = plate.getBounds();
      final nearest = Offset(
        center.dx.clamp(bounds.left, bounds.right),
        center.dy.clamp(bounds.top, bounds.bottom),
      );
      if ((nearest - center).distance >= cutout.radius) continue;
      final circle = Path()
        ..addOval(
          Rect.fromCircle(center: cutout.center, radius: cutout.radius),
        );
      if (Path.combine(
        PathOperation.intersect,
        plate,
        circle,
      ).getBounds().isEmpty) {
        continue;
      }
      _groups[groupId] = group.withCutouts([
        ...group.cutouts,
        cutout,
      ], Path.combine(PathOperation.difference, plate, circle));
    }
  }

  /// The middle of what the turned cells of [keys] share.
  ///
  /// The cells are clipped polygon by polygon in body coordinates. Cells
  /// that do not touch clip to nothing, and then the middle of the space
  /// between their bounds is used, as an upright layout's is.
  Offset _sharedCenter(List<KeyGeometry> keys) {
    // Outline-spaced keys share an edge of their polygons, not of their
    // (overlapping) cells, so their shared part is clipped from the
    // polygons themselves when every key has a convex one.
    final outlines = [for (final key in keys) _outlineCellPolygon(key)];
    if (outlines.every((outline) => outline != null)) {
      var polygon = outlines.first!;
      for (final outline in outlines.skip(1)) {
        polygon = _clipPolygon(polygon, outline!);
        if (polygon.isEmpty) break;
      }
      if (polygon.isNotEmpty) return _polygonBounds(polygon).center;
    }
    var polygon = _cellPolygon(keys.first);
    for (final key in keys.skip(1)) {
      polygon = _clipPolygon(polygon, _cellPolygon(key));
      if (polygon.isEmpty) break;
    }
    if (polygon.isNotEmpty) {
      final bounds = _polygonBounds(polygon);
      return bounds.center;
    }
    final shared = keys
        .map((key) => key.bounds)
        .reduce((shared, cell) => shared.intersect(cell));
    return shared.center;
  }

  /// The corners of [key]'s polygon outline in body coordinates, or null
  /// when the key has no convex polygon to share an edge by.
  ///
  /// The outline is the full-size polygon (before its spacing inset), turned
  /// like the key. A concave polygon cannot clip another, so it falls back
  /// to the cells' shared part.
  List<Offset>? _outlineCellPolygon(KeyGeometry key) {
    final shape = key.shape;
    final List<Offset> points;
    if (shape is PolygonKeyShape) {
      points = polygonPointsIn(key.hitBounds, shape.vertices);
    } else if (shape is RegularPolygonKeyShape) {
      points = shape.pointsIn(key.hitBounds);
    } else {
      return null;
    }
    final area = signedPolygonArea(points);
    if (area == 0) return null;
    final ordered = area > 0 ? points : points.reversed.toList();
    // Convex, winding clockwise on screen: every turn is to the same side.
    for (var i = 0; i < ordered.length; i++) {
      final before = ordered[(i + ordered.length - 1) % ordered.length];
      final vertex = ordered[i];
      final after = ordered[(i + 1) % ordered.length];
      final incoming = vertex - before;
      final outgoing = after - vertex;
      if (incoming.dx * outgoing.dy - incoming.dy * outgoing.dx < -1e-9) {
        return null;
      }
    }
    return [for (final point in ordered) key.toBody(point)];
  }

  /// The corners of [key]'s cell, turned into body coordinates.
  List<Offset> _cellPolygon(KeyGeometry key) => [
    key.toBody(key.hitBounds.topLeft),
    key.toBody(key.hitBounds.topRight),
    key.toBody(key.hitBounds.bottomRight),
    key.toBody(key.hitBounds.bottomLeft),
  ];

  /// [subject] clipped by the convex polygon [clip].
  ///
  /// Sutherland-Hodgman clipping: each edge of [clip] keeps the half of
  /// [subject] on its inner side. Both polygons wind the same way, the
  /// order [_cellPolygon] lists its corners in.
  List<Offset> _clipPolygon(List<Offset> subject, List<Offset> clip) {
    var output = subject;
    for (var edge = 0; edge < clip.length; edge++) {
      final start = clip[edge];
      final end = clip[(edge + 1) % clip.length];
      final input = output;
      output = [];
      if (input.isEmpty) break;
      var previous = input.last;
      var previousInside = _inside(start, end, previous);
      for (final current in input) {
        final currentInside = _inside(start, end, current);
        if (currentInside) {
          if (!previousInside) {
            output.add(_crossing(start, end, previous, current));
          }
          output.add(current);
        } else if (previousInside) {
          output.add(_crossing(start, end, previous, current));
        }
        previous = current;
        previousInside = currentInside;
      }
    }
    return output;
  }

  /// Whether [point] is on the inner side of the edge [start]-[end].
  ///
  /// The cells wind clockwise on screen, top-left to top-right to
  /// bottom-right, so the inside is where the edge turns left in body
  /// coordinates (y down): the cross product is not negative.
  bool _inside(Offset start, Offset end, Offset point) {
    final edge = end - start;
    final toPoint = point - start;
    return edge.dx * toPoint.dy - edge.dy * toPoint.dx >= -1e-9;
  }

  /// Where the segment [from]-[to] crosses the line through [start]-[end].
  Offset _crossing(Offset start, Offset end, Offset from, Offset to) {
    final edge = end - start;
    final segment = to - from;
    final denominator = edge.dx * segment.dy - edge.dy * segment.dx;
    if (denominator == 0) return to;
    final t =
        (edge.dx * (start.dy - from.dy) - edge.dy * (start.dx - from.dx)) /
        denominator;
    return Offset(from.dx + segment.dx * t, from.dy + segment.dy * t);
  }

  /// The flex weight in thousandths.
  ///
  /// Rounding keeps equal weights exactly equal, so shared space does not
  /// drift with floating point sums. A positive weight never becomes zero: a
  /// tiny one still takes a thousandth, the smallest share there is.
  static int _flexOf(double flex) => math.max(1, (flex * 1000).round());

  /// The weights of the flexible [children], in order.
  ///
  /// Ordinary weights keep the thousandth rounding of [_flexOf]. Scaling the
  /// largest one would overflow near the top of the double range, so then every
  /// weight is divided by it first: finite weights still resolve, and their
  /// ratio survives.
  static List<double> _flexWeights(List<LayoutChild> children) {
    final flexes = [
      for (final child in children)
        if (child.units == null) child.flex!,
    ];
    final largest = flexes.fold(0.0, math.max);
    if ((largest * 1000).isFinite) {
      return [for (final flex in flexes) _flexOf(flex).toDouble()];
    }
    return [for (final flex in flexes) flex / largest];
  }

  /// Places [node] in [rect].
  ///
  /// [horizontalUnit] and [verticalUnit] are the row units of each axis. They
  /// differ inside a strip, whose axis is scaled to fit its visible units;
  /// they default to the layout's [LayoutMetrics.unitHeight].
  void _place(
    LayoutNode node,
    Rect rect, {
    double? horizontalUnit,
    double? verticalUnit,
  }) {
    final double hUnit = horizontalUnit ?? _unit;
    final double vUnit = verticalUnit ?? _unit;
    switch (node) {
      case KeySlot():
        _placeKey(node, rect);
      case SensorSlot():
        _placeSensor(node, rect);
      case Gap():
        return;
      case RowNode(:final children):
        _placeRow(children, rect, hUnit, vUnit);
      case ColumnNode(:final children):
        _placeColumn(children, rect, hUnit, vUnit);
      case GridNode():
        _placeGrid(node, rect, hUnit, vUnit);
      case ScrollNode():
        _placeScroll(node, rect, hUnit, vUnit);
      case CanvasNode():
        _placeCanvas(node, rect);
      case KeyGroupNode():
        _placeGroup(node, rect);
      case UnlistedLayoutNode():
        throw StateError('Never made.');
    }
  }

  /// Places a strip's content along its axis and records the strip.
  ///
  /// The slot is the viewport: the strip fills what its parent gives it. One
  /// strip unit is `viewport extent / visibleUnits` along the axis, so exactly
  /// [ScrollNode.visibleUnits] children of one unit fit. Children follow one
  /// another at their natural size in strip units, so the content can be
  /// longer than the viewport.
  void _placeScroll(ScrollNode node, Rect slot, double hUnit, double vUnit) {
    final viewport = slot;
    final double mainExtent = switch (node.axis) {
      Axis.horizontal => viewport.width,
      Axis.vertical => viewport.height,
    };
    final double stripUnit = mainExtent / node.visibleUnits;
    final double childHUnit = node.axis == Axis.horizontal ? stripUnit : hUnit;
    final double childVUnit = node.axis == Axis.vertical ? stripUnit : vUnit;
    final parentId = _stripStack.isEmpty ? null : _stripStack.last;
    final firstFocusOrder = _focusOrder;
    final paintOrder = _paintOrder++;
    _stripStack.add(node.id);

    final keyIds = <String>[];
    var offset = 0.0;
    for (final child in node.children) {
      final double extent = _naturalUnits(child, node.axis) * stripUnit;
      final Rect childRect = switch (node.axis) {
        Axis.horizontal => Rect.fromLTWH(
          viewport.left + offset,
          viewport.top,
          extent,
          viewport.height,
        ),
        Axis.vertical => Rect.fromLTWH(
          viewport.left,
          viewport.top + offset,
          viewport.width,
          extent,
        ),
      };
      keyIds.addAll(_stripKeyIds(child));
      _place(
        child,
        childRect,
        horizontalUnit: childHUnit,
        verticalUnit: childVUnit,
      );
      offset += extent;
    }

    _stripStack.removeLast();
    _strips.add(
      ScrollStripGeometry(
        id: node.id,
        parentId: parentId,
        axis: node.axis,
        viewport: viewport,
        contentExtent: offset,
        shouldSnapToPages: node.shouldSnapToPages,
        keyIds: List.unmodifiable(keyIds),
        firstFocusOrder: firstFocusOrder,
        paintOrder: paintOrder,
      ),
    );
  }

  /// How many row units [node] takes along [axis] at its natural size.
  double _naturalUnits(LayoutNode node, Axis axis) =>
      axis == Axis.vertical ? node.intrinsicUnits : _naturalWidth(node);

  /// How many row units wide [node] is at its natural size.
  double _naturalWidth(LayoutNode node) => switch (node) {
    KeySlot() || SensorSlot() || Gap() => 1,
    RowNode(:final children) => children.fold(
      0.0,
      (sum, child) =>
          sum + (child.units ?? child.flex ?? _naturalWidth(child.node)),
    ),
    ColumnNode(:final children) => children.fold(
      0.0,
      (widest, child) => math.max(widest, _naturalWidth(child.node)),
    ),
    GridNode(:final columns) => columns.toDouble(),
    CanvasNode(:final width) => width,
    KeyGroupNode(:final width) => width,
    ScrollNode(:final axis, :final children, :final visibleUnits) =>
      axis == Axis.horizontal
          ? visibleUnits
          : children.fold(
              1.0,
              (widest, child) => math.max(widest, _naturalWidth(child)),
            ),
    UnlistedLayoutNode() => throw StateError('Never made.'),
  };

  /// The keys of [node] that a strip shows itself.
  ///
  /// A nested strip shows its own keys, so it is not descended into.
  Iterable<String> _stripKeyIds(LayoutNode node) sync* {
    switch (node) {
      case KeySlot(:final id):
        yield id;
      case ScrollNode():
        return;
      case RowNode(:final children) || ColumnNode(:final children):
        for (final child in children) {
          yield* _stripKeyIds(child.node);
        }
      case GridNode(:final cells):
        for (final cell in cells) {
          yield* _stripKeyIds(cell.node);
        }
      case CanvasNode(:final children):
        for (final child in children) {
          yield* _stripKeyIds(child.node);
        }
      case KeyGroupNode(:final memberIds):
        yield* memberIds;
      case SensorSlot():
      case Gap():
        return;
      case UnlistedLayoutNode():
        throw StateError('Never made.');
    }
  }

  /// Half the key gap on each side, or less in a cell too small for it.
  EdgeInsets _keycapInset(Rect cell) => EdgeInsets.symmetric(
    horizontal: math.min(_metrics.keyGap.width, cell.width) / 2,
    vertical: math.min(_metrics.keyGap.height, cell.height) / 2,
  );

  /// Half the horizontal key gap, or zero when the gap is not positive.
  ///
  /// This is the outline spacing of a polygon key: half of it moves each
  /// edge inward, so two neighbours sharing an edge keep one whole gap
  /// between them. In true-unit sizing the gap is the units spacing, so
  /// polygon spacing is that spacing too.
  double get _outlineInset => math.max(0.0, _metrics.keyGap.width) / 2;

  void _placeKey(KeySlot slot, Rect hitBounds) {
    final shape = slot.shape;
    final usesOutline = shape?.usesOutlineSpacing ?? false;
    final inset = usesOutline ? _outlineInset : 0.0;
    // An outline-spaced shape keeps its whole cell: the spacing moves each
    // edge of the outline inward instead of insetting the rectangle.
    final keycap = usesOutline
        ? hitBounds
        : _keycapInset(hitBounds).deflateRect(hitBounds);
    if (usesOutline && inset > 0 && shape is PolygonKeyShape) {
      final points = polygonPointsIn(hitBounds, shape.vertices);
      if (!insetPolygonIsValid(points, inset)) {
        throw ArgumentError.value(
          slot.id,
          'layout "${_layout.id}"',
          'Key "${slot.id}": its polygon collapses at a key spacing of '
              '${_metrics.keyGap.width} in a ${hitBounds.width} by '
              '${hitBounds.height} cell',
        );
      }
    }
    if (usesOutline && inset > 0 && shape is RegularPolygonKeyShape) {
      final points = shape.pointsIn(hitBounds);
      if (!insetPolygonIsValid(points, inset)) {
        throw ArgumentError.value(
          slot.id,
          'layout "${_layout.id}"',
          'Key "${slot.id}": its polygon collapses at a key spacing of '
              '${_metrics.keyGap.width} in a ${hitBounds.width} by '
              '${hitBounds.height} cell',
        );
      }
    }
    final Rect? shapeBounds = shape == null
        ? null
        : usesOutline
        ? shape
              .outlinePathFor(hitBounds, inset, _metrics.keyCornerRadius)
              .getBounds()
        : shape.pathFor(keycap).getBounds();
    _geometry[slot.id] = KeyGeometry(
      hitBounds: hitBounds,
      keycap: keycap,
      shape: shape,
      slotId: slot.id,
      anchor: shapeBounds == null || shapeBounds.isEmpty ? keycap : shapeBounds,
      focusOrder: _focusOrder++,
      paintOrder: _paintOrder++,
      outlineInset: inset,
      outlineCornerRadius: usesOutline ? _metrics.keyCornerRadius : 0,
    );
  }

  /// Places a sensor over its whole slot.
  ///
  /// The whole cell is touched unless the slot has a shape. It is painted too,
  /// except for the key gap around a key-sized sensor.
  void _placeSensor(SensorSlot slot, Rect bounds) {
    _sensors[slot.id] = SensorGeometry(
      bounds: bounds,
      shape: slot.shape,
      isKeySized: slot.isKeySized,
      faceInset: slot.isKeySized ? _keycapInset(bounds) : EdgeInsets.zero,
      paintOrder: _paintOrder++,
    );
  }

  /// Places a key group in [rect], fitting its frame inside the cell.
  ///
  /// The frame scales uniformly to fit and is centred, as a contained
  /// canvas is, so members keep their proportions whatever the cell's
  /// aspect ratio. Members are placed in declaration order and keep every
  /// rule of a placed key, rotations included.
  void _placeGroup(KeyGroupNode group, Rect rect) {
    final double scale = math.min(
      rect.width / group.width,
      rect.height / group.height,
    );
    final fitted = Rect.fromLTWH(
      rect.left + (rect.width - group.width * scale) / 2,
      rect.top + (rect.height - group.height * scale) / 2,
      group.width * scale,
      group.height * scale,
    );
    if (group.isPartitioned) {
      _placePartitionedGroup(group, fitted, scale);
      return;
    }
    for (final member in group.members) {
      final slot = member.node as KeySlot;
      final raw = Rect.fromLTWH(
        fitted.left + member.x * scale,
        fitted.top + member.y * scale,
        member.width * scale,
        member.height * scale,
      );
      if (member.rotation == 0) {
        _placeKey(slot, raw);
      } else {
        // As on a canvas: the pivot bakes the member's centre to its
        // turned place in group units, the fitted frame maps it, and the
        // member then turns about that centre.
        final canvasCenter = canvasChildRotatedCenter(member);
        final turnedCenter = Offset(
          fitted.left + canvasCenter.dx * scale,
          fitted.top + canvasCenter.dy * scale,
        );
        final beforeKeys = _geometry.keys.toSet();
        final beforeSensors = _sensors.keys.toSet();
        final beforeGroups = _groups.keys.toSet();
        _placeKey(slot, raw.shift(turnedCenter - raw.center));
        _rotatePlaced(
          beforeKeys,
          beforeSensors,
          beforeGroups: beforeGroups,
          center: turnedCenter,
          radians: member.rotation * math.pi / 180,
          isLabelUpright: member.isLabelUpright,
        );
      }
      _geometry[slot.id] = _geometry[slot.id]!.withGroupId(group.id);
    }
    final memberGeometries = [
      for (final member in group.members)
        _geometry[(member.node as KeySlot).id]!,
    ];
    var angularMembers = const <(String, double)>[];
    String? centreMemberId;
    Rect? centreMemberBounds;
    if (group.touch != KeyGroupTouch.independent) {
      final frameCenter = Offset(group.width / 2, group.height / 2);
      for (final member in group.members) {
        if (!groupMemberIsCentreCandidate(member, frameCenter)) continue;
        centreMemberId = (member.node as KeySlot).id;
        centreMemberBounds = canvasChildRotatedBounds(member);
      }
      angularMembers = [
        for (final member in group.members)
          if ((member.node as KeySlot).id != centreMemberId)
            (
              (member.node as KeySlot).id,
              groupAngleDegrees(frameCenter, canvasChildRotatedCenter(member)),
            ),
      ]..sort((a, b) => a.$2.compareTo(b.$2));
    }
    _groups[group.id] = KeyGroupGeometry(
      id: group.id,
      cell: fitted,
      memberIds: group.memberIds,
      touch: group.touch,
      chordAngle: group.chordAngle,
      angularMembers: angularMembers,
      centreMemberId: centreMemberId,
      centreMemberBounds: centreMemberBounds,
      width: group.width,
      height: group.height,
      platePath: groupPlatePath(
        outline: group.outline,
        frame: fitted,
        scale: scale,
        members: memberGeometries,
        defaultPadding: _metrics.groupDefaultPadding,
        cornerRadius: _metrics.keyCornerRadius,
      ),
      semanticLabel: group.semanticLabel,
      plateStyle: group.plateStyle,
    );
  }

  /// Places the slices of a partitioned [group] in its fitted [fitted]
  /// frame, at [scale] pixels per group unit.
  void _placePartitionedGroup(KeyGroupNode group, Rect fitted, double scale) {
    final shape = group.shape!;
    final platePath = shape.usesOutlineSpacing
        ? shape.outlinePathFor(fitted, 0, 0)
        : shape.pathFor(fitted);
    final innerRadius = group.centerRadius * inscribedRadiusIn(shape, fitted);
    final sweep = 360 / group.sectorIds.length;
    final inset = _outlineInset;
    final dividers = <(Offset, Offset)>[];
    for (var i = 0; i < group.sectorIds.length; i++) {
      final id = group.sectorIds[i];
      final start = group.startAngle + i * sweep;
      final points = partitionSlicePoints(
        shape: shape,
        rect: fitted,
        startDegrees: start,
        sweepDegrees: sweep,
        innerRadius: innerRadius,
      );
      if (points.length < 3) {
        throw ArgumentError.value(
          id,
          'layout "${_layout.id}"',
          'Key group "${group.id}" sector "$id" collapses: its slice has '
              'no area in the fitted frame',
        );
      }
      final bbox = _polygonBounds(points);
      if (bbox.width <= 0 || bbox.height <= 0) {
        throw ArgumentError.value(
          id,
          'layout "${_layout.id}"',
          'Key group "${group.id}" sector "$id" collapses: its slice has '
              'no area in the fitted frame',
        );
      }
      // The slice is spaced along its outline like a polygon key: its
      // shape rebuilds the plate from the slice's box and insets the
      // intersected slice by half the key spacing on every edge.
      final probe = sliceOutlinePath(
        plateShape: shape,
        rect: fitted,
        startDegrees: start,
        sweepDegrees: sweep,
        innerRadius: innerRadius,
        inset: inset,
        cornerRadius: _metrics.keyCornerRadius,
      );
      final probeBounds = probe.getBounds();
      if (probeBounds.width <= 0 || probeBounds.height <= 0) {
        throw ArgumentError.value(
          id,
          'layout "${_layout.id}"',
          'Key group "${group.id}" sector "$id" collapses at a key '
              'spacing of ${_metrics.keyGap.width} in a ${fitted.width} '
              'by ${fitted.height} frame',
        );
      }
      final plateFraction = Rect.fromLTWH(
        (bbox.left - fitted.left) / fitted.width,
        (bbox.top - fitted.top) / fitted.height,
        bbox.width / fitted.width,
        bbox.height / fitted.height,
      );
      final sliceShape = CustomKeyShape.outline((cell, insetPx) {
        final plateWidth = plateFraction.width > 0
            ? cell.width / plateFraction.width
            : 0.0;
        final plateHeight = plateFraction.height > 0
            ? cell.height / plateFraction.height
            : 0.0;
        final plateRect = Rect.fromLTWH(
          cell.left - plateFraction.left * plateWidth,
          cell.top - plateFraction.top * plateHeight,
          plateWidth,
          plateHeight,
        );
        return sliceOutlinePath(
          plateShape: shape,
          rect: plateRect,
          startDegrees: start,
          sweepDegrees: sweep,
          innerRadius: innerRadius,
          inset: insetPx,
          cornerRadius: _metrics.keyCornerRadius,
        );
      });
      _placeKey(KeySlot(id, shape: sliceShape), bbox);
      _geometry[id] = _geometry[id]!.withGroupId(group.id);
      final outer = outlinePointAlongRay(shape, fitted, start);
      if (outer != null) {
        final fromRadius = innerRadius + inset;
        final toRadius = (outer - fitted.center).distance - inset;
        if (toRadius > fromRadius) {
          final direction = groupDirection(start);
          dividers.add((
            fitted.center + direction * fromRadius,
            fitted.center + direction * toRadius,
          ));
        }
      }
    }
    final centerId = group.centerId;
    if (centerId != null) {
      if (innerRadius <= 0) {
        throw ArgumentError.value(
          centerId,
          'layout "${_layout.id}"',
          'Key group "${group.id}" centre member "$centerId" collapses: '
              'its centre radius is zero',
        );
      }
      if (innerRadius <= inset) {
        throw ArgumentError.value(
          centerId,
          'layout "${_layout.id}"',
          'Key group "${group.id}" centre member "$centerId" collapses '
              'at a key spacing of ${_metrics.keyGap.width}',
        );
      }
      final side = innerRadius * 2;
      final bbox = Rect.fromCenter(
        center: fitted.center,
        width: side,
        height: side,
      );
      // A disc, inset like the slices: the circle shrunk by the outline
      // spacing the shape is given.
      final discShape = CustomKeyShape.outline((cell, insetPx) {
        final radius = cell.width / 2 - insetPx;
        if (radius <= 0) return Path();
        final center = cell.center;
        return roundedPolygonPath([
          for (var step = 0; step < 48; step++)
            Offset(
              center.dx + radius * math.cos(step * 2 * math.pi / 48),
              center.dy + radius * math.sin(step * 2 * math.pi / 48),
            ),
        ], _metrics.keyCornerRadius);
      });
      _placeKey(KeySlot(centerId, shape: discShape), bbox);
      _geometry[centerId] = _geometry[centerId]!.withGroupId(group.id);
    }
    final angularMembers = [
      for (var i = 0; i < group.sectorIds.length; i++)
        (group.sectorIds[i], (group.startAngle + sweep / 2 + i * sweep) % 360),
    ]..sort((a, b) => a.$2.compareTo(b.$2));
    _groups[group.id] = KeyGroupGeometry(
      id: group.id,
      cell: fitted,
      memberIds: group.memberIds,
      width: group.width,
      height: group.height,
      platePath: platePath,
      semanticLabel: group.semanticLabel,
      plateStyle: group.plateStyle,
      touch: group.touch,
      chordAngle: group.chordAngle,
      angularMembers: angularMembers,
      isPartitioned: true,
      sectorIds: group.sectorIds,
      centerId: centerId,
      startAngleDegrees: group.startAngle,
      centerRadiusUnits: scale > 0 ? innerRadius / scale : 0,
      sectorDividers: dividers,
      dividerWidth: inset * 2,
    );
  }

  void _placeRow(
    List<LayoutChild> children,
    Rect rect,
    double hUnit,
    double vUnit,
  ) {
    final weights = _flexWeights(children);
    var weightIndex = 0;
    var fixedTotal = 0.0;
    var totalFlex = 0.0;
    for (final child in children) {
      final units = child.units;
      if (units != null) {
        fixedTotal += units * hUnit;
      } else {
        totalFlex += weights[weightIndex++];
      }
    }
    final double free = math.max(0.0, rect.width - fixedTotal);
    final double spacePerFlex = totalFlex > 0 ? free / totalFlex : 0.0;

    // Accumulate inside the row and add the row's origin at the end, the order
    // a render tree composes offsets in. It keeps the last bits of the
    // position the same as the widget renderer's.
    var x = 0.0;
    weightIndex = 0;
    for (final child in children) {
      final units = child.units;
      final double width = units != null
          ? units * hUnit
          : spacePerFlex * weights[weightIndex++];
      _place(
        child.node,
        Rect.fromLTWH(rect.left + x, rect.top, width, rect.height),
        horizontalUnit: hUnit,
        verticalUnit: vUnit,
      );
      x += width;
    }
  }

  void _placeColumn(
    List<LayoutChild> children,
    Rect rect,
    double hUnit,
    double vUnit,
  ) {
    final weights = _flexWeights(children);
    var weightIndex = 0;
    var fixedTotal = 0.0;
    var totalFlex = 0.0;
    for (final child in children) {
      final units = child.units;
      if (units != null) {
        fixedTotal += units * vUnit;
      } else {
        totalFlex += weights[weightIndex++];
      }
    }
    final double free = math.max(0.0, rect.height - fixedTotal);
    final double spacePerFlex = totalFlex > 0 ? free / totalFlex : 0.0;

    var y = 0.0;
    weightIndex = 0;
    for (final child in children) {
      final units = child.units;
      final double height = units != null
          ? units * vUnit
          : spacePerFlex * weights[weightIndex++];
      _place(
        child.node,
        Rect.fromLTWH(rect.left, rect.top + y, rect.width, height),
        horizontalUnit: hUnit,
        verticalUnit: vUnit,
      );
      y += height;
    }
  }

  void _placeGrid(GridNode grid, Rect rect, double hUnit, double vUnit) {
    final double cellWidth = rect.width / grid.columns;
    final double cellHeight = rect.height / grid.rows;
    // Reading order, so focus follows the physical grid and not the order the
    // cells happen to be listed in.
    final cells = [...grid.cells]
      ..sort((a, b) {
        final int byRow = a.row.compareTo(b.row);
        return byRow != 0 ? byRow : a.column.compareTo(b.column);
      });
    for (final cell in cells) {
      _place(
        cell.node,
        Rect.fromLTWH(
          rect.left + cell.column * cellWidth,
          rect.top + cell.row * cellHeight,
          cell.columnSpan * cellWidth,
          cell.rowSpan * cellHeight,
        ),
        horizontalUnit: hUnit,
        verticalUnit: vUnit,
      );
    }
  }

  /// Places the children of a free canvas in [slot].
  ///
  /// The canvas maps its own unit space onto the slot, stretched or contained
  /// and centred, and every child is placed in that space. Children keep their
  /// list order for stacking, while their focus numbers follow reading order:
  /// a D-pad listed left, up, right, down is still focused up first.
  void _placeCanvas(CanvasNode canvas, Rect slot) {
    final double scaleX;
    final double scaleY;
    final double left;
    final double top;
    switch (canvas.fit) {
      case CanvasFit.stretch:
        scaleX = slot.width / canvas.width;
        scaleY = slot.height / canvas.height;
        left = slot.left;
        top = slot.top;
      case CanvasFit.contain:
        final scale = math.min(
          slot.width / canvas.width,
          slot.height / canvas.height,
        );
        scaleX = scale;
        scaleY = scale;
        left = slot.left + (slot.width - canvas.width * scale) / 2;
        top = slot.top + (slot.height - canvas.height * scale) / 2;
    }

    final children = canvas.children;
    final rects = [
      for (final child in children)
        Rect.fromLTWH(
          left + child.x * scaleX,
          top + child.y * scaleY,
          child.width * scaleX,
          child.height * scaleY,
        ),
    ];
    // A turned child's pivot moves its centre before it turns about it,
    // so its rectangle sits centred on the turned centre. The turn in
    // canvas units keeps a stretched canvas honest: the pivot bakes in
    // the space the child was authored in, then the canvas maps it.
    final centers = [
      for (var index = 0; index < children.length; index++)
        if (children[index].rotation == 0)
          rects[index].center
        else
          _canvasPoint(
            canvasChildRotatedCenter(children[index]),
            left: left,
            top: top,
            scaleX: scaleX,
            scaleY: scaleY,
          ),
    ];
    final shifted = [
      for (var index = 0; index < children.length; index++)
        rects[index].shift(centers[index] - rects[index].center),
    ];
    // Reading order decides focus; the list decides stacking. Reading
    // order is by the centre of each child's bounds, top to bottom then
    // left to right, which for a turned child is its turned centre.
    final order = List<int>.generate(children.length, (index) => index)
      ..sort((a, b) {
        final byTop = centers[a].dy.compareTo(centers[b].dy);
        if (byTop != 0) return byTop;
        final byLeft = centers[a].dx.compareTo(centers[b].dx);
        return byLeft != 0 ? byLeft : a.compareTo(b);
      });
    var next = _focusOrder;
    final starts = List<int>.filled(children.length, 0);
    for (final index in order) {
      starts[index] = next;
      next += _keyCount(children[index].node);
    }
    final end = next;
    for (var index = 0; index < children.length; index++) {
      _focusOrder = starts[index];
      final child = children[index];
      if (child.rotation == 0) {
        _place(
          child.node,
          rects[index],
          horizontalUnit: scaleX,
          verticalUnit: scaleY,
        );
        continue;
      }
      final beforeKeys = _geometry.keys.toSet();
      final beforeSensors = _sensors.keys.toSet();
      final beforeGroups = _groups.keys.toSet();
      _place(
        child.node,
        shifted[index],
        horizontalUnit: scaleX,
        verticalUnit: scaleY,
      );
      _rotatePlaced(
        beforeKeys,
        beforeSensors,
        beforeGroups: beforeGroups,
        center: centers[index],
        radians: child.rotation * math.pi / 180,
        isLabelUpright: child.isLabelUpright,
      );
    }
    _focusOrder = end;
  }

  /// The body point a canvas point maps to.
  Offset _canvasPoint(
    Offset point, {
    required double left,
    required double top,
    required double scaleX,
    required double scaleY,
  }) => Offset(left + point.dx * scaleX, top + point.dy * scaleY);

  /// Turns every key and sensor placed since [beforeKeys] and
  /// [beforeSensors] by [radians] about [center].
  ///
  /// The children of a turned canvas child were placed upright in the
  /// child's rectangle, whose centre [center] is; turning each of them
  /// about it, and by the child's angle, places the whole subtree as the
  /// child describes. A scroll strip among them keeps its axis-aligned
  /// viewport: its keys turn, its box does not.
  void _rotatePlaced(
    Set<String> beforeKeys,
    Set<String> beforeSensors, {
    required Offset center,
    required double radians,
    required bool isLabelUpright,
    Set<String>? beforeGroups,
  }) {
    for (final id in _geometry.keys.toList()) {
      if (beforeKeys.contains(id)) continue;
      final key = _geometry[id]!;
      final turned = center + rotateClockwise(key.center - center, radians);
      final shift = turned - key.center;
      _geometry[id] = KeyGeometry(
        hitBounds: key.hitBounds.shift(shift),
        keycap: key.keycap.shift(shift),
        focusOrder: key.focusOrder,
        paintOrder: key.paintOrder,
        anchor: key.anchor.shift(shift),
        shape: key.shape,
        cutouts: key.cutouts,
        slotId: key.slotId,
        groupId: key.groupId,
        rotation: key.rotation + radians,
        isLabelUpright: key.isLabelUpright || isLabelUpright,
        outlineInset: key.outlineInset,
        outlineCornerRadius: key.outlineCornerRadius,
      );
    }
    for (final id in _sensors.keys.toList()) {
      if (beforeSensors.contains(id)) continue;
      final sensor = _sensors[id]!;
      final turned = center + rotateClockwise(sensor.center - center, radians);
      final shift = turned - sensor.center;
      _sensors[id] = SensorGeometry(
        bounds: sensor.bounds.shift(shift),
        shape: sensor.shape,
        faceInset: sensor.faceInset,
        isKeySized: sensor.isKeySized,
        isFloating: sensor.isFloating,
        paintOrder: sensor.paintOrder,
        rotation: sensor.rotation + radians,
        isLabelUpright: sensor.isLabelUpright || isLabelUpright,
      );
    }
    if (beforeGroups != null) {
      for (final id in _groups.keys.toList()) {
        if (beforeGroups.contains(id)) continue;
        _groups[id] = _groups[id]!.rotatedAbout(center, radians);
      }
    }
  }

  /// How many keys [node] holds, nested strips and canvases included.
  int _keyCount(LayoutNode node) {
    var count = 0;
    for (final descendant in walkLayout(node)) {
      if (descendant is KeySlot) count++;
    }
    return count;
  }
}

/// The axis-aligned bounds of a non-empty [polygon].
Rect _polygonBounds(List<Offset> polygon) {
  var left = polygon.first.dx;
  var top = polygon.first.dy;
  var right = left;
  var bottom = top;
  for (final point in polygon) {
    left = math.min(left, point.dx);
    top = math.min(top, point.dy);
    right = math.max(right, point.dx);
    bottom = math.max(bottom, point.dy);
  }
  return Rect.fromLTRB(left, top, right, bottom);
}
