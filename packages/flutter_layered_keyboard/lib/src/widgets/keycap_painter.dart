import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../theme/keycap_style.dart';

/// The eased press of [press], from 0 to 1.
///
/// The key sinks with the same value, so a cap's face and the key around it
/// move as one animation. Reduced motion leaves [press] null, and the cap
/// jumps to its end state instead.
@internal
double easedPress(Animation<double> press) {
  final value = press.status == AnimationStatus.reverse
      ? 1 - Curves.easeOutBack.transform(1 - press.value)
      : Curves.easeOut.transform(press.value);
  return value.clamp(0.0, 1.0);
}

/// Paints a keycap and its border under the legends.
///
/// The press animation repaints it without a rebuild, so a key's face sinks
/// as paint, never as layout.
@internal
class KeycapPainter extends CustomPainter {
  /// Creates a cap painter.
  KeycapPainter({
    required this.style,
    required this.geometry,
    required this.state,
    required this.colors,
    this.border,
    this.shadows = const [],
    this.roundedRect,
    this.press,
  }) : super(repaint: press);

  /// How the cap is drawn.
  final KeycapStyle style;

  /// The cap's resting geometry.
  final KeycapGeometry geometry;

  /// The key's state; its press is replaced by the animation's at paint time.
  final KeycapState state;

  /// The resolved colours.
  final KeycapColors colors;

  /// The outline drawn over the cap, or null.
  final BorderSide? border;

  /// Shadows painted under the cap.
  final List<BoxShadow> shadows;

  /// The outline as a rounded rectangle, when it is one.
  final RRect? roundedRect;

  /// The key's press animation, or null with reduced motion.
  final Animation<double>? press;

  /// The press at this paint, eased.
  double get _press {
    final animation = press;
    if (animation == null) return state.press;
    return easedPress(animation);
  }

  @override
  void paint(Canvas canvas, Size size) {
    _paintShadows(canvas);
    style.paint(
      canvas,
      geometry.outline,
      state.copyWith(press: _press),
      colors,
    );

    final side = border;
    if (side == null || side.style == BorderStyle.none || side.width <= 0) {
      return;
    }
    // Twice the width, clipped to the cap, keeps the line inside it: the
    // same rule the cut keycap border uses.
    canvas
      ..save()
      ..clipPath(geometry.outline)
      ..drawPath(
        geometry.outline,
        Paint()
          ..color = side.color
          ..style = PaintingStyle.stroke
          ..strokeWidth = side.width * 2,
      )
      ..restore();
  }

  /// Paints [shadows] without a blurred path, which costs the GPU a pass of
  /// its own for every key.
  ///
  /// A blurred rounded rectangle is drawn directly by the GPU. Other shapes
  /// get two flat layers, the second a little lower, for a soft edge.
  void _paintShadows(Canvas canvas) {
    final rect = roundedRect;
    for (final shadow in shadows) {
      if (rect != null) {
        canvas.drawRRect(
          rect.shift(shadow.offset).inflate(shadow.spreadRadius),
          shadow.toPaint(),
        );
        continue;
      }
      final color = shadow.color;
      for (final (drop, strength) in const [(0.0, 0.5), (0.35, 0.35)]) {
        canvas.drawPath(
          geometry.outline.shift(
            shadow.offset.translate(0, shadow.blurRadius * drop),
          ),
          Paint()..color = color.withValues(alpha: color.a * strength),
        );
      }
    }
  }

  @override
  bool shouldRepaint(KeycapPainter oldDelegate) =>
      oldDelegate.style != style ||
      !identical(oldDelegate.geometry, geometry) ||
      oldDelegate.state != state ||
      oldDelegate.colors != colors ||
      oldDelegate.border != border ||
      !listEquals(oldDelegate.shadows, shadows) ||
      oldDelegate.roundedRect != roundedRect ||
      !identical(oldDelegate.press, press);
}

/// Paints a key's homing bump: a small bar low on its face.
///
/// It is painted under the legends on any keycap style, in [bounds] when the
/// cap has a smaller face than the key, or in the whole box less [inset].
@internal
class HomingPainter extends CustomPainter {
  /// Creates a homing bump painter.
  const HomingPainter({
    required this.color,
    this.bounds,
    this.inset = EdgeInsets.zero,
  });

  /// The colour of the bar; it is drawn at half opacity.
  final Color color;

  /// The face to centre the bar on, in this painter's coordinates, or null
  /// to use the whole box less [inset].
  final Rect? bounds;

  /// The distance from the box to the keycap, when [bounds] is null.
  final EdgeInsets inset;

  @override
  void paint(Canvas canvas, Size size) {
    final face = bounds ?? inset.deflateRect(Offset.zero & size);
    if (face.isEmpty) return;
    final short = face.shortestSide;
    final width = math.min(face.width * 0.34, short * 0.9);
    final height = math.max(1.5, short * 0.045);
    if (width <= 1 || height <= 0) return;
    final top = math.max(face.top, face.bottom - height * 3);
    final bar = Rect.fromLTWH(
      face.center.dx - width / 2,
      top,
      width,
      height,
    ).intersect(face);
    if (bar.isEmpty) return;
    canvas.drawRRect(
      RRect.fromRectAndRadius(bar, Radius.circular(height / 2)),
      Paint()..color = color.withValues(alpha: 0.5),
    );
  }

  @override
  bool shouldRepaint(HomingPainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.bounds != bounds ||
      oldDelegate.inset != inset;
}
