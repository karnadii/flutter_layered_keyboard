import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

/// Where the cap of a slider is, for the engine that moves it and the painter
/// that draws it.
@immutable
class SliderGeometry {
  /// Creates the geometry of a slider of [size] along [axis].
  ///
  /// [hasLabel] keeps room for a text at the low end.
  const SliderGeometry(this.size, {required this.axis, required this.hasLabel});

  /// The size of the region.
  final Size size;

  /// The direction the cap slides.
  final Axis axis;

  /// Whether a text stands at the low end.
  final bool hasLabel;

  bool get _isVertical => axis == Axis.vertical;

  /// The extent of the region along [axis].
  double get length => _isVertical ? size.height : size.width;

  /// The extent of the region across [axis].
  double get thickness => _isVertical ? size.width : size.height;

  /// The extent of the cap along [axis].
  double get capLength => math.min(thickness * 0.46, length * 0.24);

  double get _margin => math.min(size.shortestSide * 0.12, 10);

  /// The extent of the text at the low end, or 0.
  double get labelLength =>
      hasLabel ? math.min(thickness * 0.5, length * 0.2) : 0;

  /// How far the middle of the cap moves between 0 and 1.
  double get travel =>
      math.max(1, length - 2 * _margin - labelLength - capLength);

  /// The middle of the cap at [value].
  Offset centerAt(double value) {
    final along = _margin + labelLength + capLength / 2 + value * travel;
    return _isVertical
        ? Offset(size.width / 2, size.height - along)
        : Offset(along, size.height / 2);
  }

  /// The middle of the text.
  Offset get labelCenter {
    final along = _margin + labelLength / 2;
    return _isVertical
        ? Offset(size.width / 2, size.height - along)
        : Offset(along, size.height / 2);
  }

  /// The value whose cap is at [position], which may be outside 0 to 1.
  double valueAt(Offset position) {
    final low = centerAt(0);
    final along = _isVertical ? low.dy - position.dy : position.dx - low.dx;
    return along / travel;
  }
}
