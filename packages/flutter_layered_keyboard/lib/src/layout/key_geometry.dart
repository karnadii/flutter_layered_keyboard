import 'dart:math' as math;
import 'dart:ui' show Offset, Path, Rect;

import 'package:flutter/foundation.dart';

import 'key_cutout.dart';
import 'key_shape.dart';

/// Where one key is, once a keyboard layout is resolved.
///
/// All rectangles are relative to the top-left corner of the keyboard body.
@immutable
final class KeyGeometry {
  /// Creates the geometry of one key.
  const KeyGeometry({
    required this.hitBounds,
    required this.keycap,
    required this.focusOrder,
    int? paintOrder,
    Rect? anchor,
    this.shape,
    this.cutouts = const [],
    this.slotId,
    this.groupId,
    this.rotation = 0,
    this.isLabelUpright = false,
    this.outlineInset = 0,
    this.outlineCornerRadius = 0,
  }) : paintOrder = paintOrder ?? focusOrder,
       anchor = anchor ?? keycap;

  /// The slot this geometry belongs to, when the layout named it.
  ///
  /// A press can re-resolve its binding by slot after a layer change
  /// that its own pointer-down interrupted.
  final String? slotId;

  /// The id of the key group this key belongs to, or null for a key that
  /// is in no group.
  final String? groupId;

  /// The touch target: the keycap plus its share of the gaps around it.
  ///
  /// Neighbouring hit bounds meet in the gaps, so they never overlap.
  ///
  /// This is the key's rectangle in its *unrotated* frame: the frame a
  /// rotated key turns in, centred on [center]. A rotated key is touched
  /// through [toLocal] and its [bounds], never through this rectangle
  /// directly in body coordinates.
  final Rect hitBounds;

  /// The painted key, inside [hitBounds] by half a gap on each side.
  ///
  /// Like [hitBounds], this is in the key's unrotated frame.
  ///
  /// For a shape that spaces along its outline ([KeyShape.usesOutlineSpacing])
  /// there is no rectangle inset to apply: the keycap is the whole cell, and
  /// the spacing lives in the outline itself — the polygon drawn inset by
  /// [outlineInset] on every edge.
  final Rect keycap;

  /// How far an outline-spaced shape's edges move inward, in pixels.
  ///
  /// Half the key spacing, as the resolver applied it. Zero for every shape
  /// that keeps the rectangle inset, whose spacing is already in [keycap].
  final double outlineInset;

  /// The corner radius an outline-spaced shape rounds its inset corners by,
  /// in pixels, after they are mitred.
  ///
  /// The theme's key corner radius, scaled as the keyboard scales its keys.
  /// Zero draws sharp corners.
  final double outlineCornerRadius;

  /// The outline to draw and touch, for a key that is not a plain rectangle.
  ///
  /// Null means [keycap] is enough. A plain rectangle keeps the whole
  /// [hitBounds] tappable; any other shape is touched through its outline.
  final KeyShape? shape;

  /// The bites floating sensors take out of the keycap, in body coordinates.
  ///
  /// They only change the drawing. A touch in the gap around a sensor still
  /// goes to this key.
  final List<KeyCutout> cutouts;

  /// Where press and alternates popups attach.
  ///
  /// Defaults to [keycap]. A shaped key is anchored to the bounds of its
  /// outline instead — for an outline-spaced shape, the bounds of its inset
  /// outline — so a popup does not float over empty space. Like
  /// [hitBounds], this is in the key's unrotated frame; a turned key's
  /// popups anchor to its [bounds] instead.
  final Rect anchor;

  /// The position of the key in reading order, starting at zero.
  ///
  /// Rows, columns and grid cells are walked in their physical left-to-right,
  /// top-to-bottom order, so focus does not follow the app's text direction.
  /// A free canvas numbers its children by position even though it stacks
  /// them in list order.
  final int focusOrder;

  /// The stacking position of the key, from back to front.
  ///
  /// It equals [focusOrder] unless keys are placed freely: a free canvas
  /// stacks its children in list order while focus follows their position, so
  /// a key with a larger paint order covers one with a smaller value.
  final int paintOrder;

  /// How far the key turns, in radians clockwise about [center].
  ///
  /// Zero is an upright key, and every value of this geometry is then
  /// exactly what an unrotated key's is.
  final double rotation;

  /// Whether the key's label and hints stay upright while it turns.
  ///
  /// The keycap turns by [rotation] either way; with this set, its content
  /// is counter-rotated about [center] so it reads upright.
  final bool isLabelUpright;

  /// The centre of [hitBounds], after any pivot is baked in.
  ///
  /// The key turns about this point, so it is also the centre of [bounds].
  Offset get center => hitBounds.center;

  /// The axis-aligned bounds of the rotated [hitBounds].
  ///
  /// This is the rectangle popups anchor to, a key's semantics rectangle,
  /// and the part of the body the turned key can reach. An upright key's
  /// bounds are its [hitBounds].
  Rect get bounds {
    if (rotation == 0) return hitBounds;
    final corners = [
      hitBounds.topLeft,
      hitBounds.topRight,
      hitBounds.bottomRight,
      hitBounds.bottomLeft,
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

  /// [point] in body coordinates, in this key's unrotated frame.
  ///
  /// This is the inverse of [toBody]: a touch is mapped into the key's
  /// frame with it, then the usual hit rules apply to [hitBounds] and the
  /// shape there.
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

  /// The outline to paint and touch, in body coordinates, after rotation.
  ///
  /// For an outline-spaced shape this is the inset, rounded outline — the
  /// one neighbours sharing an edge keep one key spacing from. Nearest-shape
  /// distances and floating-sensor cutouts are measured against this
  /// outline, so a turned keycap's slanted sides keep the same gap
  /// everywhere.
  Path get outlinePath {
    final shape = this.shape;
    final local = (shape == null || shape is RectangleKeyShape)
        ? (Path()..addRect(keycap))
        : shape.usesOutlineSpacing
        ? shape.outlinePathFor(keycap, outlineInset, outlineCornerRadius)
        : shape.pathFor(keycap);
    if (rotation == 0) return local;
    final cos = math.cos(rotation);
    final sin = math.sin(rotation);
    // Column-major affine: x' = cos*x - sin*y + tx, y' = sin*x + cos*y + ty,
    // with the translation that keeps [center] fixed.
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

  /// A copy with other [cutouts].
  KeyGeometry withCutouts(List<KeyCutout> cutouts) => KeyGeometry(
    hitBounds: hitBounds,
    keycap: keycap,
    focusOrder: focusOrder,
    paintOrder: paintOrder,
    anchor: anchor,
    shape: shape,
    cutouts: cutouts,
    slotId: slotId,
    groupId: groupId,
    rotation: rotation,
    isLabelUpright: isLabelUpright,
    outlineInset: outlineInset,
    outlineCornerRadius: outlineCornerRadius,
  );

  /// A copy in the key group [groupId].
  ///
  /// Internal: the resolver puts a placed member into its group this way.
  @internal
  KeyGeometry withGroupId(String? groupId) => KeyGeometry(
    hitBounds: hitBounds,
    keycap: keycap,
    focusOrder: focusOrder,
    paintOrder: paintOrder,
    anchor: anchor,
    shape: shape,
    cutouts: cutouts,
    slotId: slotId,
    groupId: groupId,
    rotation: rotation,
    isLabelUpright: isLabelUpright,
    outlineInset: outlineInset,
    outlineCornerRadius: outlineCornerRadius,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is KeyGeometry &&
          other.hitBounds == hitBounds &&
          other.keycap == keycap &&
          other.shape == shape &&
          listEquals(other.cutouts, cutouts) &&
          other.anchor == anchor &&
          other.focusOrder == focusOrder &&
          other.paintOrder == paintOrder &&
          other.slotId == slotId &&
          other.groupId == groupId &&
          other.rotation == rotation &&
          other.isLabelUpright == isLabelUpright &&
          other.outlineInset == outlineInset &&
          other.outlineCornerRadius == outlineCornerRadius;

  @override
  int get hashCode => Object.hash(
    hitBounds,
    keycap,
    shape,
    Object.hashAll(cutouts),
    anchor,
    focusOrder,
    paintOrder,
    slotId,
    groupId,
    rotation,
    isLabelUpright,
    outlineInset,
    outlineCornerRadius,
  );

  @override
  String toString() =>
      'KeyGeometry(hitBounds: $hitBounds, keycap: $keycap, '
      'anchor: $anchor, focusOrder: $focusOrder, paintOrder: $paintOrder'
      '${rotation == 0 ? '' : ', rotation: $rotation'})';
}

/// The bounds [geometry] reports for a selection.
///
/// A polygon key's outline, not its cell: tessellated cells overlap, so
/// the cell would name the neighbours' ground too. Every other key keeps
/// its keycap, or its turned bounds when it turns.
///
/// Internal: the key widgets and the body's empty slots ask.
@internal
Rect selectionBoundsOf(KeyGeometry geometry) {
  final shape = geometry.shape;
  if (shape != null && shape.usesOutlineSpacing) {
    final bounds = geometry.outlinePath.getBounds();
    if (!bounds.isEmpty) return bounds;
  }
  return geometry.rotation == 0 ? geometry.keycap : geometry.bounds;
}
