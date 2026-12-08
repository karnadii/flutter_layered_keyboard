import 'dart:math' as math;
import 'dart:ui' show Rect, Size;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show EdgeInsets;

import '../models/key_id.dart';
import 'key_geometry.dart';
import 'keyboard_layout.dart';
import 'layout_node.dart';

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

  @override
  bool operator ==(Object other) =>
      other is LayoutMetrics &&
      other.width == width &&
      other.unitHeight == unitHeight &&
      other.height == height &&
      other.bodyUnits == bodyUnits &&
      other.keyGap == keyGap &&
      other.padding == padding;

  @override
  int get hashCode =>
      Object.hash(width, unitHeight, height, bodyUnits, keyGap, padding);

  @override
  String toString() =>
      'LayoutMetrics(width: $width, unitHeight: $unitHeight, '
      'height: $height, bodyUnits: $bodyUnits, keyGap: $keyGap, '
      'padding: $padding)';
}

/// The resolved keys and body size of one layout.
@immutable
class LayoutResolution {
  /// Creates a resolution.
  const LayoutResolution({required this.geometry, required this.size});

  /// Where each key of the layout is.
  final Map<KeyId, KeyGeometry> geometry;

  /// The size of the body the geometry was resolved in.
  final Size size;
}

/// Resolves [layout] into the geometry of each of its keys and its body size.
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
/// [KeyGeometry.focusOrder] in reading order.
///
/// Throws an [ArgumentError] if the layout does not pass
/// [KeyboardLayout.validate].
LayoutResolution resolveLayoutFully(
  KeyboardLayout layout,
  LayoutMetrics metrics,
) {
  final resolver = _LayoutResolver(layout, metrics);
  return LayoutResolution(
    geometry: resolver.resolveKeys(),
    size: resolver.size,
  );
}

/// Resolves [layout] into the geometry of each of its keys.
///
/// See [resolveLayoutFully] for how [metrics] sizes the body.
Map<KeyId, KeyGeometry> resolveLayout(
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
        geometry: <KeyId, KeyGeometry>{},
        size: Size.zero,
      ),
      scrollingViewportHeight: scrolling.size.height,
    );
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
      KeyboardLayout(layout.id, layout.root),
      LayoutMetrics(
        width: metrics.width,
        unitHeight: unit,
        height: scrollHeight,
        bodyUnits: scrollUnits,
        keyGap: metrics.keyGap,
        padding: horizontalPadding,
      ),
    ),
    pinned: resolveLayoutFully(
      KeyboardLayout(layout.id, pinnedRoot),
      LayoutMetrics(
        width: metrics.width,
        unitHeight: unit,
        height: pinnedHeight,
        bodyUnits: pinnedUnits,
        keyGap: metrics.keyGap,
        padding: horizontalPadding,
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
  final Map<KeyId, KeyGeometry> _geometry = {};
  late final double _unit;
  late final double _contentHeight;
  late final Rect _content;
  int _focusOrder = 0;

  Size get size => Size(
    _metrics.width,
    _metrics.height ?? _contentHeight + _metrics.padding.vertical,
  );

  Map<KeyId, KeyGeometry> resolveKeys() {
    _place(_layout.root, _content);
    return _geometry;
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

  void _place(LayoutNode node, Rect rect) {
    switch (node) {
      case KeySlot():
        _placeKey(node, rect);
      case Gap():
        return;
      case RowNode(:final children):
        _placeRow(children, rect);
      case ColumnNode(:final children):
        _placeColumn(children, rect);
      case GridNode():
        _placeGrid(node, rect);
    }
  }

  void _placeKey(KeySlot slot, Rect hitBounds) {
    final double halfGapX = math.min(
      _metrics.keyGap.width / 2,
      hitBounds.width / 2,
    );
    final double halfGapY = math.min(
      _metrics.keyGap.height / 2,
      hitBounds.height / 2,
    );
    final keycap = Rect.fromLTRB(
      hitBounds.left + halfGapX,
      hitBounds.top + halfGapY,
      hitBounds.right - halfGapX,
      hitBounds.bottom - halfGapY,
    );
    final shape = slot.shape;
    final Rect? shapeBounds = shape?.pathFor(keycap).getBounds();
    _geometry[slot.id] = KeyGeometry(
      hitBounds: hitBounds,
      keycap: keycap,
      shape: shape,
      anchor: shapeBounds == null || shapeBounds.isEmpty ? keycap : shapeBounds,
      focusOrder: _focusOrder++,
    );
  }

  void _placeRow(List<LayoutChild> children, Rect rect) {
    final weights = _flexWeights(children);
    var weightIndex = 0;
    var fixedTotal = 0.0;
    var totalFlex = 0.0;
    for (final child in children) {
      final units = child.units;
      if (units != null) {
        fixedTotal += units * _unit;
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
          ? units * _unit
          : spacePerFlex * weights[weightIndex++];
      _place(
        child.node,
        Rect.fromLTWH(rect.left + x, rect.top, width, rect.height),
      );
      x += width;
    }
  }

  void _placeColumn(List<LayoutChild> children, Rect rect) {
    final weights = _flexWeights(children);
    var weightIndex = 0;
    var fixedTotal = 0.0;
    var totalFlex = 0.0;
    for (final child in children) {
      final units = child.units;
      if (units != null) {
        fixedTotal += units * _unit;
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
          ? units * _unit
          : spacePerFlex * weights[weightIndex++];
      _place(
        child.node,
        Rect.fromLTWH(rect.left, rect.top + y, rect.width, height),
      );
      y += height;
    }
  }

  void _placeGrid(GridNode grid, Rect rect) {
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
      );
    }
  }
}
