import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Paints [child] turned by [rotation] about its own centre.
///
/// Layout never changes: the child keeps its size and its place, and only
/// its painting turns, as a key's press motion does. Hit testing is not
/// transformed either; the keyboard body decides which turned key a
/// touch belongs to before the touch reaches the child.
///
/// Internal: not exported from `flutter_layered_keyboard.dart`.
@internal
class RotatedPaint extends SingleChildRenderObjectWidget {
  /// Creates paint turned by [rotation] radians clockwise.
  const RotatedPaint({super.key, required this.rotation, required super.child});

  /// How far the child turns, in radians clockwise about its centre.
  final double rotation;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderRotatedPaint(rotation);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    super.updateRenderObject(context, renderObject);
    (renderObject as _RenderRotatedPaint).rotation = rotation;
  }
}

class _RenderRotatedPaint extends RenderProxyBox {
  _RenderRotatedPaint(this._rotation);

  double _rotation;
  set rotation(double value) {
    if (value == _rotation) return;
    _rotation = value;
    markNeedsPaint();
  }

  /// Turning about the centre, or null when upright.
  Matrix4? get _transform {
    if (_rotation == 0 || size.isEmpty) return null;
    final center = size.center(Offset.zero);
    return Matrix4.identity()
      ..translateByDouble(center.dx, center.dy, 0, 1)
      ..rotateZ(_rotation)
      ..translateByDouble(-center.dx, -center.dy, 0, 1);
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    final turn = _transform;
    if (turn != null) transform.multiply(turn);
    super.applyPaintTransform(child, transform);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final transform = _transform;
    if (transform == null) {
      layer = null;
      super.paint(context, offset);
      return;
    }
    layer = context.pushTransform(
      needsCompositing,
      offset,
      transform,
      super.paint,
      oldLayer: layer is TransformLayer ? layer as TransformLayer? : null,
    );
  }
}
