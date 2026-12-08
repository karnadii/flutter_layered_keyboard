import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../layout/key_geometry.dart';
import '../layout/key_shape.dart';
import '../layout/layout_resolver.dart';
import '../models/key_binding.dart';
import '../models/key_id.dart';
import '../theme/keyboard_theme.dart';
import 'layered_keyboard_key.dart';

/// Wraps or replaces one key.
///
/// [child] is the default key for [definition]. Return it inside another
/// widget to decorate it, or return something else to replace it; a
/// replacement reads `LayeredKeyboardScope.of(context)` for the controller and
/// theme.
typedef KeyBuilder = Widget Function(
  BuildContext context,
  KeyBinding definition,
  Widget child,
);

/// The metrics of the key area of a keyboard.
///
/// [width] is the key area's width, inside the safe area. [height] is an
/// explicit key area height, or null to size it from [bodyUnits] and the
/// layout's own units. [theme] is already scaled by [scaleFactor]; its
/// keyboard padding is scaled here.
LayoutMetrics keyboardBodyMetrics({
  required double width,
  required KeyboardTheme theme,
  required double scaleFactor,
  double? height,
  double? bodyUnits,
}) {
  final keyGap = Size(
    theme.effectiveHorizontalKeySpacing,
    theme.effectiveVerticalKeySpacing,
  );
  final keyboardPadding = theme.keyboardPadding;
  // No room for the padding: the rows take the whole height.
  final applyVerticalPadding =
      height == null || height > keyboardPadding.vertical * scaleFactor;
  return LayoutMetrics(
    width: width,
    unitHeight: theme.keyHeight * scaleFactor,
    height: height,
    bodyUnits: bodyUnits,
    keyGap: keyGap,
    padding: EdgeInsets.fromLTRB(
      keyboardPadding.left * scaleFactor + keyGap.width,
      applyVerticalPadding ? keyboardPadding.top * scaleFactor : 0.0,
      keyboardPadding.right * scaleFactor + keyGap.width,
      applyVerticalPadding ? keyboardPadding.bottom * scaleFactor : 0.0,
    ),
  );
}

/// The keys of a keyboard, placed at their resolved rectangles.
///
/// Every key is a [LayoutId] named by its [KeyId], so [KeyboardBodyLayout] can
/// place it from geometry alone. A [KeyId] keeps its element across layer
/// changes: [LayoutId] keys its child by the id.
@internal
class KeyboardBody extends StatelessWidget {
  /// Creates a key area of [size] holding [definitions] at [geometry].
  const KeyboardBody({
    super.key,
    required this.size,
    required this.geometry,
    required this.definitions,
    this.keyBuilder,
    this.hitPolicy = KeyShapeHitPolicy.nearest,
  });

  /// The size of the key area, outer padding included.
  final Size size;

  /// Where each key goes, relative to the top-left corner of the key area.
  final Map<KeyId, KeyGeometry> geometry;

  /// The key at each slot, by id.
  final Map<KeyId, KeyBinding> definitions;

  /// Wraps or replaces each key.
  final KeyBuilder? keyBuilder;

  /// What a touch outside every key shape does.
  final KeyShapeHitPolicy hitPolicy;

  @override
  Widget build(BuildContext context) {
    // A slot without a binding is empty space, so it gets no widget.
    final ids = geometry.keys.where(definitions.containsKey).toList()
      // Reading order, so D-pad focus and semantics follow the physical grid
      // even when the tree lists cells in another order.
      ..sort(
        (a, b) => geometry[a]!.focusOrder.compareTo(geometry[b]!.focusOrder),
      );
    return SizedBox.fromSize(
      size: size,
      child: _ShapedCustomMultiChildLayout(
        delegate: KeyboardBodyLayout(geometry),
        geometry: geometry,
        hitPolicy: hitPolicy,
        children: [
          // A pressed key repaints on its own, not with the whole keyboard.
          for (final id in ids)
            LayoutId(
              id: id,
              child: RepaintBoundary(child: _buildKey(context, id)),
            ),
        ],
      ),
    );
  }

  Widget _buildKey(BuildContext context, KeyId id) {
    final definition = definitions[id]!;
    final key = LayeredKeyboardKey(
      definition: definition,
      geometry: geometry[id],
    );
    return keyBuilder?.call(context, definition, key) ?? key;
  }
}

/// Places every child of a [KeyboardBody] at its resolved hit bounds.
@internal
class KeyboardBodyLayout extends MultiChildLayoutDelegate {
  /// Creates a delegate for [geometry].
  KeyboardBodyLayout(this.geometry);

  /// Where each key goes.
  final Map<KeyId, KeyGeometry> geometry;

  @override
  void performLayout(Size size) {
    for (final entry in geometry.entries) {
      if (!hasChild(entry.key)) continue;
      final hitBounds = entry.value.hitBounds;
      layoutChild(entry.key, BoxConstraints.tight(hitBounds.size));
      positionChild(entry.key, hitBounds.topLeft);
    }
  }

  @override
  bool shouldRelayout(KeyboardBodyLayout oldDelegate) =>
      oldDelegate.geometry != geometry;
}

/// A [CustomMultiChildLayout] whose children are hit through their shapes.
class _ShapedCustomMultiChildLayout extends CustomMultiChildLayout {
  const _ShapedCustomMultiChildLayout({
    required super.delegate,
    required this.geometry,
    required this.hitPolicy,
    super.children,
  });

  final Map<KeyId, KeyGeometry> geometry;
  final KeyShapeHitPolicy hitPolicy;

  @override
  RenderCustomMultiChildLayoutBox createRenderObject(BuildContext context) =>
      _RenderShapedMultiChildLayout(
        delegate: delegate,
        geometry: geometry,
        hitPolicy: hitPolicy,
      );

  @override
  void updateRenderObject(
    BuildContext context,
    covariant RenderCustomMultiChildLayoutBox renderObject,
  ) {
    super.updateRenderObject(context, renderObject);
    (renderObject as _RenderShapedMultiChildLayout)
      ..geometry = geometry
      ..hitPolicy = hitPolicy;
  }
}

/// Routes a touch to the key whose shape is under it.
///
/// The layout already gives each key its cell. This only decides which cell's
/// key a touch belongs to, so the key widgets keep their own press handling and
/// a touch never starts two presses.
class _RenderShapedMultiChildLayout extends RenderCustomMultiChildLayoutBox {
  _RenderShapedMultiChildLayout({
    required super.delegate,
    required this.geometry,
    required this.hitPolicy,
  });

  Map<KeyId, KeyGeometry> geometry;
  KeyShapeHitPolicy hitPolicy;

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    final ids = <KeyId>{};
    for (
      RenderBox? child = firstChild;
      child != null;
      child = childAfter(child)
    ) {
      final id = (child.parentData! as MultiChildLayoutParentData).id;
      if (id is KeyId) ids.add(id);
    }
    final target = _targetAt(position, ids);
    if (target == null) return false;
    for (
      RenderBox? child = firstChild;
      child != null;
      child = childAfter(child)
    ) {
      final parentData = child.parentData! as MultiChildLayoutParentData;
      if (parentData.id != target) continue;
      // The nearest key can be a neighbour, and Flutter only hit tests inside
      // a child's box. Clamping the local position to that box lets the press
      // start there; the pointer's global position is unchanged, so gestures
      // still see the real one.
      final local = position - parentData.offset;
      final clamped = Offset(
        local.dx.clamp(0.0, math.max(0.0, child.size.width - 0.01)),
        local.dy.clamp(0.0, math.max(0.0, child.size.height - 0.01)),
      );
      return child.hitTest(result, position: clamped);
    }
    return false;
  }

  /// The key a touch at [position] belongs to, or null for none.
  KeyId? _targetAt(Offset position, Set<KeyId> ids) {
    KeyId? containing;
    for (final entry in geometry.entries) {
      if (!ids.contains(entry.key)) continue;
      if (_contains(entry.value, position)) return entry.key;
      if (containing == null && entry.value.hitBounds.contains(position)) {
        containing = entry.key;
      }
    }
    if (hitPolicy == KeyShapeHitPolicy.none || containing == null) {
      return null;
    }
    // A touch in a cell but outside every shape goes to the nearest one. The
    // cell it landed in wins ties, so a plain rectangle keeps its whole cell.
    var nearest = containing;
    var best = _distanceTo(geometry[containing]!, position);
    for (final entry in geometry.entries) {
      if (!ids.contains(entry.key) || entry.key == containing) continue;
      final distance = _distanceTo(entry.value, position);
      if (distance < best) {
        best = distance;
        nearest = entry.key;
      }
    }
    return nearest;
  }

  bool _contains(KeyGeometry geometry, Offset position) {
    final shape = geometry.shape;
    if (shape == null || shape is RectangleKeyShape) {
      return geometry.hitBounds.contains(position);
    }
    return shape.contains(geometry.keycap, position);
  }

  double _distanceTo(KeyGeometry geometry, Offset position) {
    final shape = geometry.shape;
    if (shape == null || shape is RectangleKeyShape) {
      return _distanceToRect(geometry.hitBounds, position);
    }
    final path = shape.pathFor(geometry.keycap);
    if (path.contains(position)) return 0;
    return _distanceToPath(path, position);
  }

  static double _distanceToRect(Rect rect, Offset point) {
    final dx = point.dx < rect.left
        ? rect.left - point.dx
        : (point.dx > rect.right ? point.dx - rect.right : 0.0);
    final dy = point.dy < rect.top
        ? rect.top - point.dy
        : (point.dy > rect.bottom ? point.dy - rect.bottom : 0.0);
    return math.sqrt(dx * dx + dy * dy);
  }

  /// How far [point] is from the outline of [path].
  ///
  /// The path is sampled, which is accurate enough to choose a key and only
  /// runs on pointer down.
  static double _distanceToPath(Path path, Offset point) {
    var best = double.infinity;
    for (final metric in path.computeMetrics()) {
      final length = metric.length;
      if (length <= 0) continue;
      final steps = (length / 2).ceil().clamp(8, 256);
      Offset? previous;
      for (var i = 0; i <= steps; i++) {
        final current = metric
            .getTangentForOffset(length * i / steps)
            ?.position;
        if (current == null) continue;
        if (previous == null) {
          best = math.min(best, (point - current).distance);
        } else {
          best = math.min(best, _distanceToSegment(point, previous, current));
        }
        previous = current;
      }
    }
    return best;
  }

  static double _distanceToSegment(Offset point, Offset a, Offset b) {
    final ab = b - a;
    final lengthSquared = ab.distanceSquared;
    if (lengthSquared == 0) return (point - a).distance;
    final ap = point - a;
    final t = ((ap.dx * ab.dx + ap.dy * ab.dy) / lengthSquared).clamp(0.0, 1.0);
    return (point - (a + ab * t)).distance;
  }
}
