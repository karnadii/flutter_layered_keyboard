import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:meta/meta.dart' show experimental;

import '../gestures/sensor_direction.dart';
import '../layout/key_cutout.dart';
import '../layout/key_shape.dart';
import '../layout/slider_geometry.dart';
import '../models/touchpad_options.dart';
import '../theme/keyboard_theme.dart';

/// The colours of a [KeyboardSensorTheme] with none of them missing.
@experimental
@immutable
final class SensorPalette {
  /// Takes the colours of [theme], as resolved by
  /// [KeyboardTheme.effectiveSensor].
  factory SensorPalette(KeyboardSensorTheme theme) {
    final surface = theme.backgroundColor ?? const Color(0xFF808080);
    return SensorPalette._(
      surface: surface,
      pressedSurface: theme.pressedColor ?? surface,
      accent: theme.accentColor ?? surface,
      onAccent: theme.onAccentColor ?? surface,
      control: theme.controlColor ?? surface,
      track: theme.trackColor ?? surface,
      mark: theme.markColor ?? surface,
    );
  }

  const SensorPalette._({
    required this.surface,
    required this.pressedSurface,
    required this.accent,
    required this.onAccent,
    required this.control,
    required this.track,
    required this.mark,
  });

  /// The resting plate of the sensor.
  final Color surface;

  /// The plate while the sensor is touched.
  final Color pressedSurface;

  /// What is active.
  final Color accent;

  /// Marks on top of [accent].
  final Color onAccent;

  /// The raised part a finger moves.
  final Color control;

  /// The recess the raised part moves in.
  final Color track;

  /// Resting marks.
  final Color mark;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SensorPalette &&
          other.surface == surface &&
          other.pressedSurface == pressedSurface &&
          other.accent == accent &&
          other.onAccent == onAccent &&
          other.control == control &&
          other.track == track &&
          other.mark == mark;

  @override
  int get hashCode => Object.hash(
    surface,
    pressedSurface,
    accent,
    onAccent,
    control,
    track,
    mark,
  );
}

const Color _white = Color(0xFFFFFFFF);
const Color _black = Color(0xFF000000);

Color _lighten(Color color, double amount) =>
    Color.lerp(color, _white, amount)!;

Color _darken(Color color, double amount) => Color.lerp(color, _black, amount)!;

/// The unit vector of [direction], with y pointing down.
Offset _axisOf(SensorDirection direction) => switch (direction) {
  SensorDirection.up => const Offset(0, -1),
  SensorDirection.down => const Offset(0, 1),
  SensorDirection.left => const Offset(-1, 0),
  SensorDirection.right => const Offset(1, 0),
};

/// The vector that [directions] push together, with a length of at most 1.
Offset pushOf(Set<SensorDirection> directions) {
  var push = Offset.zero;
  for (final direction in directions) {
    push += _axisOf(direction);
  }
  return push.distance > 1 ? push / push.distance : push;
}

/// Draws [path] as a part that stands [height] pixels above what is below it.
void _paintRaised(Canvas canvas, Path path, Color color, double height) {
  final bounds = path.getBounds();
  if (bounds.isEmpty) return;
  canvas
    ..drawPath(
      path.shift(Offset(0, height * 0.6)),
      Paint()
        ..color = _black.withValues(alpha: 0.28)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, height * 0.6),
    )
    ..drawPath(
      path,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [_lighten(color, 0.1), _darken(color, 0.06)],
        ).createShader(bounds),
    )
    // A rim that catches the light at the top edge only.
    ..drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.center,
          colors: [_white.withValues(alpha: 0.35), _white.withValues(alpha: 0)],
        ).createShader(bounds),
    );
}

/// Draws [path] as a recess, shaded under its upper edge by [depth] pixels.
void _paintRecess(Canvas canvas, Path path, Color color, double depth) {
  canvas
    ..drawPath(path, Paint()..color = color)
    ..save()
    ..clipPath(path)
    ..drawPath(
      path.shift(Offset(0, depth * 0.4)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = depth
        ..color = _black.withValues(alpha: 0.22)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, depth * 0.7),
    )
    ..restore();
}

/// Draws an open arrowhead at [centre] that points along [axis].
void _paintChevron(
  Canvas canvas,
  Offset centre,
  Offset axis,
  double size,
  Color color,
) {
  final side = Offset(-axis.dy, axis.dx);
  final tip = centre + axis * size * 0.5;
  final back = centre - axis * size * 0.5;
  final left = back + side * size;
  final right = back - side * size;
  canvas.drawPath(
    Path()
      ..moveTo(left.dx, left.dy)
      ..lineTo(tip.dx, tip.dy)
      ..lineTo(right.dx, right.dy),
    Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.5, size * 0.42)
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round,
  );
}

/// Draws [text] centred on [centre], shrunk to fit [maxSize].
void _paintLabel(
  Canvas canvas,
  String text,
  TextStyle style,
  TextScaler textScaler,
  Offset centre,
  Size maxSize,
) {
  final painter = TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: TextDirection.ltr,
    textScaler: textScaler,
    maxLines: 1,
  )..layout();
  final scale = math.min(
    1.0,
    math.min(maxSize.width / painter.width, maxSize.height / painter.height),
  );
  canvas
    ..save()
    ..translate(centre.dx, centre.dy)
    ..scale(scale);
  painter
    ..paint(canvas, Offset(-painter.width / 2, -painter.height / 2))
    ..dispose();
  canvas.restore();
}

/// The outline of a sensor, through its [shape] or the theme's [borderRadius].
@experimental
@immutable
final class SensorOutline {
  /// Creates the outline of one sensor.
  const SensorOutline({
    required this.shape,
    required this.borderRadius,
    required this.textDirection,
  });

  /// The slot's own shape, or null for the theme's rounded rectangle.
  final KeyShape? shape;

  /// The corners of a sensor without a shape of its own.
  final BorderRadiusGeometry borderRadius;

  /// Resolves [borderRadius].
  final TextDirection textDirection;

  /// The outline inside [size].
  Path pathFor(Size size) {
    final rect = Offset.zero & size;
    final shape = this.shape;
    if (shape == null || shape is RectangleKeyShape) {
      return Path()
        ..addRRect(borderRadius.resolve(textDirection).toRRect(rect));
    }
    return shape.pathFor(rect);
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SensorOutline &&
          other.shape == shape &&
          other.borderRadius == borderRadius &&
          other.textDirection == textDirection;

  @override
  int get hashCode => Object.hash(shape, borderRadius, textDirection);
}

/// Paints the plate below a sensor's controls.
class SensorPlatePainter extends CustomPainter {
  /// Creates a painter for the plate of one sensor.
  const SensorPlatePainter({
    required this.outline,
    required this.palette,
    required this.border,
    required this.press,
    this.shadows = const [],
  });

  /// The edge of the plate.
  final SensorOutline outline;

  /// The sensor's colours.
  final SensorPalette palette;

  /// The theme's outline, if any.
  final BorderSide? border;

  /// How far the sensor is pressed, from 0 to 1.
  final double press;

  /// The shadows below the plate, if it stands among keys.
  final List<BoxShadow> shadows;

  @override
  void paint(Canvas canvas, Size size) {
    final path = outline.pathFor(size);
    for (final shadow in shadows) {
      canvas.drawPath(path.shift(shadow.offset), shadow.toPaint());
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = Color.lerp(palette.surface, palette.pressedSurface, press)!,
    );
    final border = this.border;
    if (border == null ||
        border.style == BorderStyle.none ||
        border.width <= 0) {
      return;
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = border.color
        ..style = PaintingStyle.stroke
        ..strokeWidth = border.width,
    );
  }

  @override
  bool shouldRepaint(SensorPlatePainter oldDelegate) =>
      oldDelegate.outline != outline ||
      oldDelegate.palette != palette ||
      oldDelegate.border != border ||
      oldDelegate.press != press ||
      !listEquals(oldDelegate.shadows, shadows);
}

/// Paints a touchpad: a dotted surface that lights up around each finger.
class TouchpadPainter extends CustomPainter {
  /// Creates a painter for a touchpad.
  const TouchpadPainter({
    required this.outline,
    required this.palette,
    required this.clickpadZone,
    required this.edgeScrolling,
    required this.isScrolling,
    required this.fingers,
    required this.edgeScrollAxis,
    required this.press,
    required this.scaleFactor,
  });

  /// The edge the surface is clipped to.
  final SensorOutline outline;

  /// The sensor's colours.
  final SensorPalette palette;

  /// The zone of right clicks, or null for none.
  final ClickpadZone? clickpadZone;

  /// The edges that scroll, or null for none.
  final EdgeScrolling? edgeScrolling;

  /// Whether one finger scrolls.
  final bool isScrolling;

  /// The fingers to light, in the sensor's coordinates.
  final Iterable<Offset> fingers;

  /// The axis an edge scrolls now, or null.
  final Axis? edgeScrollAxis;

  /// How far the lights are faded in, from 0 to 1.
  final double press;

  /// The keyboard's scale.
  final double scaleFactor;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    canvas
      ..save()
      ..clipPath(outline.pathFor(size));
    if (press > 0) _paintGlows(canvas, press);
    _paintDots(canvas, size, press);
    final edgeScrolling = this.edgeScrolling;
    final clickpadZone = this.clickpadZone;
    if (edgeScrolling != null) _paintEdge(canvas, size, edgeScrolling);
    if (clickpadZone != null) _paintClickZone(canvas, size, clickpadZone);
    if (isScrolling) {
      _paintScrollHint(canvas, size.center(Offset.zero), 10 * scaleFactor);
    }
    canvas.restore();
  }

  double get _glowRadius => 54 * scaleFactor;

  void _paintGlows(Canvas canvas, double press) {
    for (final finger in fingers) {
      // The light spreads while it fades, so a lift reads as a ripple.
      final radius = _glowRadius * (1.35 - 0.35 * press);
      canvas.drawCircle(
        finger,
        radius,
        Paint()
          ..shader = RadialGradient(
            colors: [
              palette.accent.withValues(alpha: 0.65 * press),
              palette.accent.withValues(alpha: 0.3 * press),
              palette.accent.withValues(alpha: 0),
            ],
            stops: const [0, 0.5, 1],
          ).createShader(Rect.fromCircle(center: finger, radius: radius)),
      );
    }
  }

  void _paintDots(Canvas canvas, Size size, double press) {
    final pitch = 14 * scaleFactor;
    final columns = (size.width / pitch).floor();
    final rows = (size.height / pitch).floor();
    if (columns <= 0 || rows <= 0) return;
    final first = Offset(
      (size.width - (columns - 1) * pitch) / 2,
      (size.height - (rows - 1) * pitch) / 2,
    );
    final resting = palette.mark.withValues(alpha: palette.mark.a * 0.28);
    final paint = Paint();
    for (var row = 0; row < rows; row++) {
      for (var column = 0; column < columns; column++) {
        final dot = first + Offset(column * pitch, row * pitch);
        var light = 0.0;
        for (final finger in press > 0 ? fingers : const <Offset>[]) {
          final reach = 1 - (dot - finger).distance / (_glowRadius * 2);
          if (reach > light) light = reach;
        }
        light *= press;
        paint.color = Color.lerp(resting, palette.accent, light)!;
        canvas.drawCircle(dot, (0.9 + 1.3 * light) * scaleFactor, paint);
      }
    }
  }

  void _paintEdge(Canvas canvas, Size size, EdgeScrolling edge) {
    final width = size.width * edge.width;
    final strip = Rect.fromLTRB(size.width - width, 0, size.width, size.height);
    final active = edgeScrollAxis == Axis.vertical ? press : 0.0;
    canvas.drawRect(
      strip,
      Paint()
        ..color = Color.lerp(
          palette.track,
          palette.accent.withValues(alpha: 0.45),
          active,
        )!,
    );
    if (edgeScrollAxis == Axis.horizontal) {
      canvas.drawRect(
        Rect.fromLTRB(
          0,
          size.height * (1 - edge.width),
          size.width,
          size.height,
        ),
        Paint()..color = palette.accent.withValues(alpha: 0.45 * press),
      );
    }
    _paintScrollHint(
      canvas,
      strip.center,
      math.min(width * 0.22, 6 * scaleFactor),
    );
  }

  void _paintScrollHint(Canvas canvas, Offset centre, double size) {
    for (final axis in const [Offset(0, -1), Offset(0, 1)]) {
      _paintChevron(
        canvas,
        centre + axis * size * 1.6,
        axis,
        size * 0.8,
        palette.mark,
      );
    }
  }

  void _paintClickZone(Canvas canvas, Size size, ClickpadZone zone) {
    final zoneRect = Rect.fromLTRB(
      size.width * (1 - zone.width),
      size.height * (1 - zone.height),
      size.width,
      size.height,
    );
    canvas.drawLine(
      zoneRect.topLeft,
      zoneRect.bottomLeft - Offset(0, zoneRect.height * 0.25),
      Paint()
        ..color = palette.mark
        ..strokeWidth = 1.5 * scaleFactor
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(TouchpadPainter oldDelegate) =>
      oldDelegate.outline != outline ||
      oldDelegate.palette != palette ||
      oldDelegate.clickpadZone != clickpadZone ||
      oldDelegate.edgeScrolling != edgeScrolling ||
      oldDelegate.isScrolling != isScrolling ||
      oldDelegate.press != press ||
      oldDelegate.edgeScrollAxis != edgeScrollAxis ||
      oldDelegate.scaleFactor != scaleFactor ||
      !listEquals(
        oldDelegate.fingers.toList(growable: false),
        fingers.toList(growable: false),
      );
}

/// Paints a joystick: a thumb cap that moves in a round well.
class JoystickPainter extends CustomPainter {
  /// Creates a painter for a stick pushed by [vector].
  const JoystickPainter({
    required this.palette,
    required this.vector,
    required this.origin,
    required this.press,
    required this.label,
    required this.labelStyle,
    required this.textScaler,
  });

  /// The sensor's colours.
  final SensorPalette palette;

  /// The push, from the centre to a length of 1.
  final Offset vector;

  /// Where a floating stick has its centre, or null for the middle.
  final Offset? origin;

  /// How far the stick is pressed, from 0 to 1.
  final double press;

  /// The text on the cap, or null for none.
  final String? label;

  /// The style of [label], without a colour.
  final TextStyle labelStyle;

  /// Scales [label].
  final TextScaler textScaler;

  @override
  void paint(Canvas canvas, Size size) {
    final radius = math.min(size.width, size.height) / 2;
    if (radius <= 0) return;
    final centre = _centreIn(size, radius);
    final well = radius * 0.93;
    final wellPath = Path()
      ..addOval(Rect.fromCircle(center: centre, radius: well));
    _paintRecess(canvas, wellPath, palette.track, radius * 0.14);
    _paintTicks(canvas, centre, radius);

    final tilt = math.min(vector.distance, 1.0);
    if (tilt > 0.02) _paintPush(canvas, wellPath, centre, well, tilt);
    _paintCap(canvas, centre, radius, tilt);
  }

  /// The centre of the well, kept far enough inside to show all of it.
  Offset _centreIn(Size size, double radius) {
    final origin = this.origin;
    if (origin == null) return size.center(Offset.zero);
    return Offset(
      origin.dx.clamp(radius, math.max(radius, size.width - radius)),
      origin.dy.clamp(radius, math.max(radius, size.height - radius)),
    );
  }

  void _paintTicks(Canvas canvas, Offset centre, double radius) {
    final paint = Paint()
      ..color = palette.mark.withValues(alpha: palette.mark.a * 0.6)
      ..strokeWidth = math.max(1, radius * 0.035)
      ..strokeCap = StrokeCap.round;
    for (final direction in SensorDirection.values) {
      final axis = _axisOf(direction);
      canvas.drawLine(
        centre + axis * radius * 0.79,
        centre + axis * radius * 0.85,
        paint,
      );
    }
  }

  /// Lights the rim the stick is pushed towards, wider the harder it is
  /// pushed.
  void _paintPush(
    Canvas canvas,
    Path wellPath,
    Offset centre,
    double well,
    double tilt,
  ) {
    final angle = vector.direction;
    final sweep = math.pi * (0.22 + 0.4 * tilt);
    final width = well * 0.09;
    canvas
      ..save()
      ..clipPath(wellPath)
      ..drawCircle(
        centre + Offset.fromDirection(angle, well),
        well * 0.9,
        Paint()
          ..shader =
              RadialGradient(
                colors: [
                  palette.accent.withValues(alpha: 0.4 * tilt),
                  palette.accent.withValues(alpha: 0),
                ],
              ).createShader(
                Rect.fromCircle(
                  center: centre + Offset.fromDirection(angle, well),
                  radius: well * 0.9,
                ),
              ),
      )
      ..restore()
      ..drawArc(
        Rect.fromCircle(center: centre, radius: well - width / 2),
        angle - sweep / 2,
        sweep,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = width
          ..strokeCap = StrokeCap.round
          ..color = palette.accent.withValues(
            alpha: (tilt * 1.6).clamp(0.0, 1.0),
          ),
      );
  }

  void _paintCap(Canvas canvas, Offset centre, double radius, double tilt) {
    final cap = radius * (0.47 - 0.015 * press);
    final position = centre + vector * radius * 0.42;
    canvas
      ..save()
      ..translate(position.dx, position.dy);
    if (tilt > 0) {
      // A tilted cap is seen at an angle, so it is shorter along the push.
      canvas
        ..rotate(vector.direction)
        ..scale(1 - 0.1 * tilt, 1)
        ..rotate(-vector.direction);
    }
    final circle = Rect.fromCircle(center: Offset.zero, radius: cap);
    _paintRaised(
      canvas,
      Path()..addOval(circle),
      palette.control,
      radius * (0.13 - 0.04 * press),
    );
    // The dish a thumb rests in is shaded the other way round.
    final dish = cap * 0.76;
    canvas
      ..drawCircle(
        Offset.zero,
        dish,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              _darken(palette.control, 0.09),
              _lighten(palette.control, 0.07),
            ],
          ).createShader(Rect.fromCircle(center: Offset.zero, radius: dish)),
      )
      ..drawCircle(
        Offset.zero,
        (cap + dish) / 2,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = (cap - dish) * 0.42
          ..color = palette.accent.withValues(alpha: press),
      );
    final label = this.label;
    if (label != null && label.isNotEmpty) {
      _paintLabel(
        canvas,
        label,
        labelStyle.copyWith(
          color: Color.lerp(palette.mark, palette.accent, press),
          fontSize: dish * 0.7,
        ),
        textScaler,
        Offset.zero,
        Size(dish * 1.4, dish * 1.2),
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(JoystickPainter oldDelegate) =>
      oldDelegate.vector != vector ||
      oldDelegate.origin != origin ||
      oldDelegate.press != press ||
      oldDelegate.palette != palette ||
      oldDelegate.label != label ||
      oldDelegate.labelStyle != labelStyle ||
      oldDelegate.textScaler != textScaler;
}

/// Paints a sectored plate: one outline filled and bordered, with sector
/// divider lines across it and any floating-sensor bites cut out.
///
/// This is the one plate painter behind both a partitioned key group's
/// plate and the pad of a `DPadSensor` face, so the two read as one
/// control. A group plate paints it flat ([raisedHeight] zero), reading
/// its colours from `KeyboardTheme.keyGroup`; a D-pad face paints its
/// pad raised, reading its colours from the sensor palette, and draws
/// its push, marks and centre button over it.
///
/// Internal: not exported from any public library.
@internal
class SectoredPlatePainter extends CustomPainter {
  /// Creates a painter for [path] filled with [color].
  ///
  /// [origin] is where [path]'s coordinates start, subtracted before
  /// drawing: a group plate's path is in body coordinates while its
  /// widget is only as large as the plate, so the origin is the path's
  /// bounds top-left. A raised pad's path is already local.
  SectoredPlatePainter({
    required this.path,
    required this.color,
    this.border,
    this.shadows = const [],
    this.scaleFactor = 1,
    this.dividers = const [],
    this.dividerWidth = 0,
    this.dividerColor,
    this.cutouts = const [],
    this.origin = Offset.zero,
    this.raisedHeight = 0,
    this.markColor,
  });

  /// The plate outline, in the coordinates [origin] starts from.
  final Path path;

  /// The plate fill, or the raised pad's base colour.
  final Color color;

  /// The outline around the plate, or null for none.
  final BorderSide? border;

  /// The shadows below the plate.
  final List<BoxShadow> shadows;

  /// How much the keyboard is scaled, for shadow sizes.
  final double scaleFactor;

  /// The sector boundaries of a partitioned plate, as point pairs.
  final List<(Offset, Offset)> dividers;

  /// How wide a sector divider is drawn, in pixels.
  final double dividerWidth;

  /// The colour of the sector dividers.
  final Color? dividerColor;

  /// The bites floating sensors take out of the plate.
  final List<KeyCutout> cutouts;

  /// Where [path]'s coordinates start; subtracted before drawing.
  final Offset origin;

  /// How far the plate stands above what is below it, in pixels.
  ///
  /// Zero paints the plate flat, as a key group plate is; a D-pad pad
  /// paints raised by this much.
  final double raisedHeight;

  /// A mark's tint drawn over the fill, or null for no mark.
  final Color? markColor;

  @override
  void paint(Canvas canvas, Size size) {
    final bounds = path.getBounds();
    if (bounds.isEmpty) return;
    if (cutouts.isEmpty) {
      canvas.save();
      canvas.translate(-origin.dx, -origin.dy);
      _drawPlate(canvas, bounds);
      canvas.restore();
      return;
    }
    // Cut on an isolated layer, so the bites show whatever is under the
    // plate instead of erasing through to nothing.
    canvas.saveLayer(bounds.shift(-origin).inflate(32), Paint());
    canvas.translate(-origin.dx, -origin.dy);
    _drawPlate(canvas, bounds);
    final erase = Paint()..blendMode = BlendMode.dstOut;
    for (final cutout in cutouts) {
      canvas.drawCircle(cutout.center, cutout.radius, erase);
    }
    canvas.restore();
  }

  void _drawPlate(Canvas canvas, Rect bounds) {
    if (raisedHeight > 0) {
      _paintRaised(canvas, path, color, raisedHeight);
    } else {
      for (final shadow in shadows) {
        final blur = shadow.blurRadius * scaleFactor;
        final spread = shadow.spreadRadius * scaleFactor;
        canvas.save();
        canvas.translate(
          shadow.offset.dx * scaleFactor,
          shadow.offset.dy * scaleFactor,
        );
        if (spread != 0 && bounds.width > 0 && bounds.height > 0) {
          final center = bounds.center;
          canvas.translate(center.dx, center.dy);
          canvas.scale(
            (bounds.width + spread * 2) / bounds.width,
            (bounds.height + spread * 2) / bounds.height,
          );
          canvas.translate(-center.dx, -center.dy);
        }
        canvas.drawPath(
          path,
          Paint()
            ..color = shadow.color
            ..maskFilter = blur > 0
                ? MaskFilter.blur(BlurStyle.normal, blur / 2)
                : null,
        );
        canvas.restore();
      }
      canvas.drawPath(path, Paint()..color = color);
    }
    final tint = markColor;
    if (tint != null) {
      canvas.drawPath(path, Paint()..color = tint);
    }
    final side = border;
    if (side != null && side.width > 0 && raisedHeight == 0) {
      canvas.drawPath(
        path,
        Paint()
          ..color = side.color
          ..style = PaintingStyle.stroke
          ..strokeWidth = side.width,
      );
    }
    if (dividers.isNotEmpty && dividerWidth > 0) {
      final paint = Paint()
        ..color = dividerColor ?? const Color(0x33000000)
        ..style = PaintingStyle.stroke
        ..strokeWidth = dividerWidth
        ..strokeCap = StrokeCap.butt;
      for (final (start, end) in dividers) {
        canvas.drawLine(start, end, paint);
      }
    }
  }

  @override
  bool shouldRepaint(SectoredPlatePainter oldDelegate) =>
      !identical(path, oldDelegate.path) ||
      color != oldDelegate.color ||
      border != oldDelegate.border ||
      !listEquals(shadows, oldDelegate.shadows) ||
      scaleFactor != oldDelegate.scaleFactor ||
      !listEquals(dividers, oldDelegate.dividers) ||
      dividerWidth != oldDelegate.dividerWidth ||
      dividerColor != oldDelegate.dividerColor ||
      !listEquals(cutouts, oldDelegate.cutouts) ||
      origin != oldDelegate.origin ||
      raisedHeight != oldDelegate.raisedHeight ||
      markColor != oldDelegate.markColor;

  @override
  bool hitTest(Offset position) => false;
}

/// Paints a D-pad: a one-piece cross, or a disc for eight directions, that
/// tips towards the pressed side.
class DPadPainter extends CustomPainter {
  /// Creates a painter for a D-pad pushed by [push].
  const DPadPainter({
    required this.palette,
    required this.push,
    required this.isEightWay,
    required this.hasCenter,
    required this.centerRadius,
    required this.centerPress,
  });

  /// The sensor's colours.
  final SensorPalette palette;

  /// The pressed side, from the centre to a length of 1.
  final Offset push;

  /// Whether the pad is a disc with diagonals instead of a cross.
  final bool isEightWay;

  /// Whether the middle is a button of its own.
  final bool hasCenter;

  /// The radius of the middle button, as a fraction of the pad's.
  final double centerRadius;

  /// How far the middle button is pressed, from 0 to 1.
  final double centerPress;

  static Path _cross(double radius) {
    final arm = radius * 0.3;
    final reach = radius * 0.86;
    final corner = Radius.circular(radius * 0.11);
    return Path.combine(
      PathOperation.union,
      Path()..addRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(-arm, -reach, arm, reach),
          corner,
        ),
      ),
      Path()..addRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(-reach, -arm, reach, arm),
          corner,
        ),
      ),
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    final radius = math.min(size.width, size.height) / 2;
    if (radius <= 0) return;
    canvas
      ..save()
      ..translate(size.width / 2, size.height / 2);
    _paintRecess(
      canvas,
      Path()
        ..addOval(Rect.fromCircle(center: Offset.zero, radius: radius * 0.95)),
      palette.track,
      radius * 0.1,
    );

    // The pad rocks on its middle: the pressed side moves away from the eye.
    canvas.transform(
      (Matrix4.identity()
            ..setEntry(3, 2, 0.0022 * 60 / radius)
            ..rotateX(-push.dy * 0.2)
            ..rotateY(push.dx * 0.2))
          .storage,
    );
    final pad = isEightWay
        ? (Path()..addOval(
            Rect.fromCircle(center: Offset.zero, radius: radius * 0.84),
          ))
        : _cross(radius);
    // The pad is the shared sectored plate, raised: the same painter a
    // partitioned key group's plate uses, here in the sensor's colours.
    SectoredPlatePainter(
      path: pad,
      color: palette.control,
      raisedHeight: radius * 0.09,
    ).paint(canvas, size);
    _paintPush(canvas, pad, radius);
    _paintMarks(canvas, radius);
    _paintCentre(canvas, radius);
    canvas.restore();
  }

  void _paintPush(Canvas canvas, Path pad, double radius) {
    final strength = math.min(push.distance, 1.0);
    if (strength <= 0.01) return;
    final target = push / push.distance * radius * 0.82;
    final reach = radius * 0.95;
    canvas
      ..save()
      ..clipPath(pad)
      ..drawCircle(
        target,
        reach,
        Paint()
          ..shader = RadialGradient(
            colors: [
              palette.accent.withValues(alpha: strength),
              palette.accent.withValues(alpha: 0.85 * strength),
              palette.accent.withValues(alpha: 0),
            ],
            stops: const [0, 0.45, 1],
          ).createShader(Rect.fromCircle(center: target, radius: reach)),
      )
      ..restore();
  }

  void _paintMarks(Canvas canvas, double radius) {
    for (final direction in SensorDirection.values) {
      final axis = _axisOf(direction);
      final lit = (push.dx * axis.dx + push.dy * axis.dy).clamp(0.0, 1.0);
      _paintChevron(
        canvas,
        axis * radius * 0.64,
        axis,
        radius * 0.12,
        // A diagonal pushes each of its sides by 0.7, which lights both.
        Color.lerp(palette.mark, palette.onAccent, math.min(1, lit * 1.5))!,
      );
    }
    if (!isEightWay) return;
    for (final corner in const [
      Offset(1, 1),
      Offset(-1, 1),
      Offset(1, -1),
      Offset(-1, -1),
    ]) {
      final axis = corner / math.sqrt2;
      final lit = ((push.dx * axis.dx + push.dy * axis.dy - 0.75) * 4).clamp(
        0.0,
        1.0,
      );
      canvas.drawCircle(
        axis * radius * 0.64,
        radius * 0.04,
        Paint()..color = Color.lerp(palette.mark, palette.onAccent, lit)!,
      );
    }
  }

  void _paintCentre(Canvas canvas, double radius) {
    if (!hasCenter) {
      final dimple = Rect.fromCircle(
        center: Offset.zero,
        radius: radius * 0.16,
      );
      canvas.drawOval(
        dimple,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              _darken(palette.control, 0.12),
              _lighten(palette.control, 0.04),
            ],
          ).createShader(dimple),
      );
      return;
    }
    final button = radius * centerRadius;
    final circle = Path()
      ..addOval(Rect.fromCircle(center: Offset.zero, radius: button * 0.86));
    canvas.drawCircle(
      Offset.zero,
      button,
      Paint()..color = _darken(palette.control, 0.14),
    );
    SectoredPlatePainter(
      path: circle,
      color: Color.lerp(palette.control, palette.accent, centerPress)!,
      raisedHeight: radius * (0.05 - 0.03 * centerPress),
    ).paint(canvas, Size.zero);
  }

  @override
  bool shouldRepaint(DPadPainter oldDelegate) =>
      oldDelegate.push != push ||
      oldDelegate.centerPress != centerPress ||
      oldDelegate.palette != palette ||
      oldDelegate.isEightWay != isEightWay ||
      oldDelegate.hasCenter != hasCenter ||
      oldDelegate.centerRadius != centerRadius;
}

/// Paints a trigger: a grip that slides along a track and fills it.
class TriggerPainter extends CustomPainter {
  /// Creates a painter for a trigger at [value].
  const TriggerPainter({
    required this.outline,
    required this.palette,
    required this.value,
    required this.axis,
    required this.threshold,
    required this.thresholdPress,
    required this.press,
    required this.label,
    required this.labelStyle,
    required this.textScaler,
  });

  /// The edge of the sensor, which the track follows.
  final SensorOutline outline;

  /// The sensor's colours.
  final SensorPalette palette;

  /// The travel, from 0 to 1.
  final double value;

  /// The direction the grip slides.
  final Axis axis;

  /// Where the digital button presses, or null for none.
  final double? threshold;

  /// How far the digital button is shown pressed, from 0 to 1.
  final double thresholdPress;

  /// How far the trigger is touched, from 0 to 1.
  final double press;

  /// The text on the track, or null for none.
  final String? label;

  /// The style of [label], without a colour.
  final TextStyle labelStyle;

  /// Scales [label].
  final TextScaler textScaler;

  /// The rect between the positions [from] and [to] of the travel.
  Rect _span(Rect track, double from, double to) => switch (axis) {
    Axis.vertical => Rect.fromLTRB(
      track.left,
      track.bottom - track.height * to,
      track.right,
      track.bottom - track.height * from,
    ),
    Axis.horizontal => Rect.fromLTRB(
      track.left + track.width * from,
      track.top,
      track.left + track.width * to,
      track.bottom,
    ),
  };

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final inset = math.min(size.width, size.height) * 0.07;
    final inner = Size(size.width - 2 * inset, size.height - 2 * inset);
    if (inner.isEmpty) return;
    canvas
      ..save()
      ..translate(inset, inset);
    final track = Offset.zero & inner;
    final path = outline.pathFor(inner);
    final thickness = axis == Axis.vertical ? inner.width : inner.height;
    final length = axis == Axis.vertical ? inner.height : inner.width;
    final grip = math.min(thickness * 0.5, length * 0.3) / length;
    final at = value.clamp(0.0, 1.0) * (1 - grip);

    _paintRecess(canvas, path, palette.track, inner.shortestSide * 0.1);
    canvas
      ..save()
      ..clipPath(path);
    _paintText(canvas, track, thickness, palette.mark);
    final fill = _span(track, 0, at + grip / 2);
    if (value > 0) {
      canvas
        ..save()
        ..clipRect(fill)
        ..drawRect(
          fill,
          Paint()
            ..color = palette.accent.withValues(
              alpha: 0.72 + 0.28 * thresholdPress,
            ),
        );
      // The part of the label under the fill reads on the accent colour.
      _paintText(canvas, track, thickness, palette.onAccent);
      canvas.restore();
    }
    _paintThreshold(canvas, track, grip, thickness);
    canvas.restore();
    _paintGrip(canvas, _span(track, at, at + grip), inner);
    canvas.restore();
  }

  void _paintText(Canvas canvas, Rect track, double thickness, Color color) {
    final label = this.label;
    if (label == null || label.isEmpty) return;
    _paintLabel(
      canvas,
      label,
      labelStyle.copyWith(
        color: color,
        fontSize: math.min(thickness * 0.36, 18),
      ),
      textScaler,
      track.center,
      Size(track.width * 0.8, track.height * 0.5),
    );
  }

  /// Marks where the digital button presses, as a notch on both sides.
  void _paintThreshold(
    Canvas canvas,
    Rect track,
    double grip,
    double thickness,
  ) {
    final threshold = this.threshold;
    if (threshold == null) return;
    final line = _span(track, 0, threshold * (1 - grip) + grip / 2);
    final reach = thickness * 0.14;
    final paint = Paint()
      ..color = Color.lerp(palette.mark, palette.onAccent, thresholdPress)!
      ..strokeWidth = math.max(1.5, thickness * 0.04)
      ..strokeCap = StrokeCap.round;
    switch (axis) {
      case Axis.vertical:
        canvas
          ..drawLine(line.topLeft, line.topLeft.translate(reach, 0), paint)
          ..drawLine(line.topRight, line.topRight.translate(-reach, 0), paint);
      case Axis.horizontal:
        canvas
          ..drawLine(line.topRight, line.topRight.translate(0, reach), paint)
          ..drawLine(
            line.bottomRight,
            line.bottomRight.translate(0, -reach),
            paint,
          );
    }
  }

  void _paintGrip(Canvas canvas, Rect rect, Size track) {
    final unit = track.shortestSide;
    final gap = unit * (0.06 - 0.02 * press);
    final bar = rect.deflate(gap);
    if (bar.isEmpty) return;
    // At the ends of a pill the grip takes the rounding of the track.
    final room = outline
        .pathFor(Size(track.width - 2 * gap, track.height - 2 * gap))
        .shift(Offset(gap, gap));
    _paintRaised(
      canvas,
      Path.combine(
        PathOperation.intersect,
        room,
        Path()..addRRect(
          RRect.fromRectAndRadius(
            bar,
            Radius.circular(bar.shortestSide * 0.35),
          ),
        ),
      ),
      palette.control,
      unit * 0.07,
    );
    final line = Paint()
      ..color = Color.lerp(palette.mark, palette.accent, press)!
      ..strokeWidth = math.max(1.5, bar.shortestSide * 0.13)
      ..strokeCap = StrokeCap.round;
    final along = switch (axis) {
      Axis.vertical => Offset(bar.width * 0.18, 0),
      Axis.horizontal => Offset(0, bar.height * 0.18),
    };
    canvas.drawLine(bar.center - along, bar.center + along, line);
  }

  @override
  bool shouldRepaint(TriggerPainter oldDelegate) =>
      oldDelegate.value != value ||
      oldDelegate.press != press ||
      oldDelegate.thresholdPress != thresholdPress ||
      oldDelegate.axis != axis ||
      oldDelegate.threshold != threshold ||
      oldDelegate.outline != outline ||
      oldDelegate.palette != palette ||
      oldDelegate.label != label ||
      oldDelegate.labelStyle != labelStyle ||
      oldDelegate.textScaler != textScaler;
}

/// Paints a scroll wheel: a ridged barrel seen from the side.
class WheelPainter extends CustomPainter {
  /// Creates a painter for a wheel turned by [travel].
  const WheelPainter({
    required this.outline,
    required this.palette,
    required this.travel,
    required this.axis,
    required this.detentPixels,
    required this.press,
  });

  /// The edge of the sensor, which the barrel follows.
  final SensorOutline outline;

  /// The sensor's colours.
  final SensorPalette palette;

  /// The turn in detents, positive up or right.
  final double travel;

  /// The direction the wheel turns.
  final Axis axis;

  /// The finger travel of one detent, in logical pixels.
  final double detentPixels;

  /// How far the wheel is touched, from 0 to 1.
  final double press;

  /// The distance between ridges that reads well at any size.
  static const double _ridgePitch = 13;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final inset = math.min(size.width, size.height) * 0.08;
    final inner = Size(size.width - 2 * inset, size.height - 2 * inset);
    if (inner.isEmpty) return;
    canvas
      ..save()
      ..translate(inset, inset);
    final path = outline.pathFor(inner);
    final isVertical = axis == Axis.vertical;
    final barrel = Offset.zero & inner;
    canvas
      ..drawPath(path, Paint()..color = palette.control)
      ..save()
      ..clipPath(path);
    _paintRidges(canvas, inner);
    // The barrel curves away at both ends of its travel.
    final shade = _darken(palette.track, 0.45);
    canvas
      ..drawRect(
        barrel,
        Paint()
          ..shader = LinearGradient(
            begin: isVertical ? Alignment.topCenter : Alignment.centerLeft,
            end: isVertical ? Alignment.bottomCenter : Alignment.centerRight,
            colors: [
              shade.withValues(alpha: 0.5),
              shade.withValues(alpha: 0.12),
              shade.withValues(alpha: 0),
              shade.withValues(alpha: 0),
              shade.withValues(alpha: 0.12),
              shade.withValues(alpha: 0.5),
            ],
            stops: const [0, 0.22, 0.42, 0.58, 0.78, 1],
          ).createShader(barrel),
      )
      ..restore()
      ..drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = _black.withValues(alpha: 0.18),
      )
      ..restore();
  }

  void _paintRidges(Canvas canvas, Size size) {
    final isVertical = axis == Axis.vertical;
    final length = isVertical ? size.height : size.width;
    final width = isVertical ? size.width : size.height;
    final barrelRadius = length / 2;
    // The surface in the middle of the barrel moves with the finger, so one
    // detent of travel turns the ridges by detentPixels.
    final pitch = _ridgePitch;
    final turn = travel * detentPixels;
    final reach = barrelRadius * math.pi / 2;
    final first = ((-reach - turn) / pitch).ceil();
    final last = ((reach - turn) / pitch).floor();
    for (var i = first; i <= last; i++) {
      final angle = (i * pitch + turn) / barrelRadius;
      final facing = math.cos(angle);
      final along = math.sin(angle) * barrelRadius;
      final thickness = math.max(0.6, pitch * 0.34 * facing);
      final ridge = RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: isVertical
              ? Offset(size.width / 2, size.height / 2 - along)
              : Offset(size.width / 2 + along, size.height / 2),
          width: isVertical ? width * 0.66 : thickness,
          height: isVertical ? thickness : width * 0.66,
        ),
        Radius.circular(thickness / 2),
      );
      // The ridge under the finger's line lights up as it passes the middle.
      final middle = (1 - (along / (pitch * 1.6)).abs()).clamp(0.0, 1.0);
      final resting = Color.lerp(palette.control, palette.mark, 0.4)!;
      canvas
        ..drawRRect(
          ridge.shift(const Offset(0, 1)),
          Paint()..color = _white.withValues(alpha: 0.25 * facing),
        )
        ..drawRRect(
          ridge,
          Paint()
            ..color = Color.lerp(
              resting.withValues(alpha: 1),
              palette.accent,
              middle * press,
            )!,
        );
    }
  }

  @override
  bool shouldRepaint(WheelPainter oldDelegate) =>
      oldDelegate.travel != travel ||
      oldDelegate.press != press ||
      oldDelegate.axis != axis ||
      oldDelegate.detentPixels != detentPixels ||
      oldDelegate.outline != outline ||
      oldDelegate.palette != palette;
}

/// Paints a knob: a knurled cap, with an arc around it that shows its value.
class KnobPainter extends CustomPainter {
  /// Creates a painter for a knob turned to [angle].
  const KnobPainter({
    required this.palette,
    required this.angle,
    required this.sweep,
    required this.value,
    required this.origin,
    required this.tickCount,
    required this.press,
    required this.label,
    required this.labelStyle,
    required this.textScaler,
  });

  /// The sensor's colours.
  final SensorPalette palette;

  /// Where the mark of the cap points, in radians clockwise from the top.
  final double angle;

  /// The turn between the ends in radians, or null for an endless knob.
  final double? sweep;

  /// The value that the arc shows, from 0 to 1.
  final double value;

  /// The value where the filled arc starts.
  final double origin;

  /// The marks around the knob, or 0 for none.
  final int tickCount;

  /// How far the knob is touched, from 0 to 1.
  final double press;

  /// The text on the cap, or null for none.
  final String? label;

  /// The style of [label], without a colour.
  final TextStyle labelStyle;

  /// Scales [label].
  final TextScaler textScaler;

  /// The marks that still read as single marks.
  static const double _smallestTickGap = 5;

  static Offset _toward(double angle, double distance) =>
      Offset(math.sin(angle), -math.cos(angle)) * distance;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final radius = size.shortestSide / 2 * 0.92;
    canvas
      ..save()
      ..translate(size.width / 2, size.height / 2);
    _paintScale(canvas, radius);
    _paintCap(canvas, radius * (0.7 - 0.015 * press));
    canvas.restore();
  }

  void _paintScale(Canvas canvas, double radius) {
    final width = radius * 0.13;
    final ring = radius - width / 2;
    final sweep = this.sweep;
    if (sweep == null) {
      _paintTicks(canvas, ring, 2 * math.pi, tickCount, width);
      return;
    }
    final rect = Rect.fromCircle(center: Offset.zero, radius: ring);
    // An arc starts at the right, and a turn at the top.
    final start = -math.pi / 2 - sweep / 2;
    Paint stroke(Color color) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = width
      ..color = color;
    canvas.drawArc(rect, start, sweep, false, stroke(palette.track));
    if (value != origin) {
      canvas.drawArc(
        rect,
        start + sweep * math.min(value, origin),
        sweep * (value - origin).abs(),
        false,
        stroke(palette.accent),
      );
    }
    _paintTicks(canvas, ring, sweep, tickCount, width);
  }

  void _paintTicks(
    Canvas canvas,
    double ring,
    double span,
    int count,
    double width,
  ) {
    if (count < 1 || ring * span / count < _smallestTickGap) return;
    final isEndless = sweep == null;
    for (var i = 0; i <= (isEndless ? count - 1 : count); i++) {
      final at = isEndless ? span * i / count : span * (i / count - 0.5);
      final isFilled =
          !isEndless &&
          i / count >= math.min(value, origin) - 1e-6 &&
          i / count <= math.max(value, origin) + 1e-6 &&
          value != origin;
      canvas.drawCircle(
        _toward(at, ring),
        width * 0.17,
        Paint()..color = isFilled ? palette.onAccent : palette.mark,
      );
    }
  }

  void _paintCap(Canvas canvas, double radius) {
    final cap = Path();
    // The grip has notches around its edge, which show the turn.
    const notches = 30;
    const samples = notches * 8;
    for (var i = 0; i < samples; i++) {
      final wave = math.cos(2 * math.pi * i * notches / samples);
      final point = _toward(
        angle + 2 * math.pi * i / samples,
        radius * (0.975 + 0.025 * wave),
      );
      if (i == 0) {
        cap.moveTo(point.dx, point.dy);
      } else {
        cap.lineTo(point.dx, point.dy);
      }
    }
    cap.close();
    _paintRaised(canvas, cap, _darken(palette.control, 0.08), radius * 0.16);
    _paintRaised(
      canvas,
      Path()
        ..addOval(Rect.fromCircle(center: Offset.zero, radius: radius * 0.82)),
      palette.control,
      radius * 0.04,
    );
    final isEndless = sweep == null;
    // An endless knob has no position to read, so its mark is a dimple.
    final mark = Paint()
      ..color = isEndless
          ? Color.lerp(palette.mark, palette.accent, press)!
          : palette.accent
      ..strokeWidth = math.max(2, radius * 0.1)
      ..strokeCap = StrokeCap.round;
    if (isEndless) {
      canvas.drawCircle(_toward(angle, radius * 0.62), radius * 0.09, mark);
    } else {
      canvas.drawLine(
        _toward(angle, radius * 0.52),
        _toward(angle, radius * 0.74),
        mark,
      );
    }
    final label = this.label;
    if (label == null || label.isEmpty) return;
    _paintLabel(
      canvas,
      label,
      labelStyle.copyWith(
        color: palette.mark,
        fontSize: math.min(radius * 0.42, 16),
      ),
      textScaler,
      Offset.zero,
      Size(radius * 0.88, radius * 0.6),
    );
  }

  @override
  bool shouldRepaint(KnobPainter oldDelegate) =>
      oldDelegate.angle != angle ||
      oldDelegate.sweep != sweep ||
      oldDelegate.value != value ||
      oldDelegate.origin != origin ||
      oldDelegate.tickCount != tickCount ||
      oldDelegate.press != press ||
      oldDelegate.palette != palette ||
      oldDelegate.label != label ||
      oldDelegate.labelStyle != labelStyle ||
      oldDelegate.textScaler != textScaler;
}

/// Paints a slider: a cap on a narrow track with a scale beside it.
class SliderPainter extends CustomPainter {
  /// Creates a painter for a slider at [value].
  const SliderPainter({
    required this.palette,
    required this.axis,
    required this.value,
    required this.origin,
    required this.steps,
    required this.press,
    required this.label,
    required this.labelStyle,
    required this.textScaler,
  });

  /// The sensor's colours.
  final SensorPalette palette;

  /// The direction the cap slides.
  final Axis axis;

  /// The position of the cap, from 0 to 1.
  final double value;

  /// The value where the filled track starts.
  final double origin;

  /// The steps the value snaps to, or null for none.
  final int? steps;

  /// How far the slider is touched, from 0 to 1.
  final double press;

  /// The text at the low end, or null for none.
  final String? label;

  /// The style of [label], without a colour.
  final TextStyle labelStyle;

  /// Scales [label].
  final TextScaler textScaler;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final geometry = SliderGeometry(size, axis: axis, hasLabel: label != null);
    _paintScale(canvas, geometry);
    _paintTrack(canvas, geometry);
    _paintCap(canvas, geometry);
    _paintText(canvas, geometry);
  }

  Offset _across(double distance) => switch (axis) {
    Axis.vertical => Offset(distance, 0),
    Axis.horizontal => Offset(0, distance),
  };

  /// A rect around [a] and [b] that is [width] wide across the axis.
  Rect _band(Offset a, Offset b, double width) =>
      Rect.fromPoints(a, b).inflate(width / 2);

  void _paintScale(Canvas canvas, SliderGeometry geometry) {
    // Marks closer than this run together, so a fine scale shows tenths.
    final own = steps;
    final count = own != null && geometry.travel / own >= 6 ? own : 10;
    final near = geometry.thickness * 0.2;
    final far = geometry.thickness * 0.36;
    final paint = Paint()
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i <= count; i++) {
      final isLong = i == 0 || i == count || 2 * i == count;
      final reach = isLong ? far : (near + far) / 2;
      final center = geometry.centerAt(i / count);
      paint.color = palette.mark.withValues(
        alpha: palette.mark.a * (isLong ? 0.8 : 0.45),
      );
      for (final side in const [-1.0, 1.0]) {
        canvas.drawLine(
          center + _across(side * near),
          center + _across(side * reach),
          paint,
        );
      }
    }
  }

  void _paintTrack(Canvas canvas, SliderGeometry geometry) {
    final width = math.min(geometry.thickness * 0.13, 12.0);
    Path pill(Rect rect) =>
        Path()..addRRect(RRect.fromRectAndRadius(rect, Radius.circular(width)));
    _paintRecess(
      canvas,
      pill(_band(geometry.centerAt(0), geometry.centerAt(1), width)),
      palette.track,
      width * 0.5,
    );
    if (value == origin) return;
    canvas.drawPath(
      pill(_band(geometry.centerAt(origin), geometry.centerAt(value), width)),
      Paint()..color = palette.accent,
    );
  }

  void _paintCap(Canvas canvas, SliderGeometry geometry) {
    final along = geometry.capLength;
    final across = geometry.thickness * 0.7;
    final rect = Rect.fromCenter(
      center: geometry.centerAt(value),
      width: axis == Axis.vertical ? across : along,
      height: axis == Axis.vertical ? along : across,
    );
    _paintRaised(
      canvas,
      Path()..addRRect(
        RRect.fromRectAndRadius(
          rect,
          Radius.circular(rect.shortestSide * 0.28),
        ),
      ),
      palette.control,
      along * (0.2 - 0.06 * press),
    );
    final reach = _across(across * 0.32);
    canvas.drawLine(
      rect.center - reach,
      rect.center + reach,
      Paint()
        ..color = palette.accent
        ..strokeWidth = math.max(2, along * 0.1)
        ..strokeCap = StrokeCap.round,
    );
  }

  void _paintText(Canvas canvas, SliderGeometry geometry) {
    final label = this.label;
    if (label == null || label.isEmpty) return;
    _paintLabel(
      canvas,
      label,
      labelStyle.copyWith(
        color: palette.mark,
        fontSize: math.min(geometry.thickness * 0.28, 16),
      ),
      textScaler,
      geometry.labelCenter,
      axis == Axis.vertical
          ? Size(geometry.thickness * 0.85, geometry.labelLength)
          : Size(geometry.labelLength, geometry.thickness * 0.6),
    );
  }

  @override
  bool shouldRepaint(SliderPainter oldDelegate) =>
      oldDelegate.value != value ||
      oldDelegate.origin != origin ||
      oldDelegate.axis != axis ||
      oldDelegate.steps != steps ||
      oldDelegate.press != press ||
      oldDelegate.palette != palette ||
      oldDelegate.label != label ||
      oldDelegate.labelStyle != labelStyle ||
      oldDelegate.textScaler != textScaler;
}

/// Paints a pointing stick: a textured nub that leans with the finger.
class PointingStickPainter extends CustomPainter {
  /// Creates a painter for a nub that leans by [lean].
  const PointingStickPainter({
    required this.palette,
    required this.lean,
    required this.press,
    this.isFloating = false,
  });

  /// The sensor's colours.
  final SensorPalette palette;

  /// The lean, from the centre to a length of 1.
  final Offset lean;

  /// How far the nub is pressed, from 0 to 1.
  final double press;

  /// Whether the nub stands alone between cut keys, without a socket.
  final bool isFloating;

  @override
  void paint(Canvas canvas, Size size) {
    final centre = size.center(Offset.zero);
    final radius = math.min(size.width, size.height) / 2;
    if (radius <= 0) return;
    if (!isFloating) {
      _paintRecess(
        canvas,
        Path()..addOval(Rect.fromCircle(center: centre, radius: radius * 0.78)),
        palette.track,
        radius * 0.12,
      );
    }
    final nub = radius * (isFloating ? 0.9 : 0.52);
    canvas
      ..save()
      ..translate(
        centre.dx + lean.dx * radius * 0.2,
        centre.dy + lean.dy * radius * 0.2,
      );
    _paintRaised(
      canvas,
      Path()..addOval(Rect.fromCircle(center: Offset.zero, radius: nub)),
      _darken(palette.accent, 0.08 * press),
      radius * (0.16 - 0.06 * press),
    );
    final grain = Paint()..color = palette.onAccent.withValues(alpha: 0.4);
    final pitch = nub * 0.34;
    for (var row = -2; row <= 2; row++) {
      for (var column = -2; column <= 2; column++) {
        final dot = Offset(
          (column + (row.isOdd ? 0.5 : 0)) * pitch,
          row * pitch * 0.87,
        );
        if (dot.distance > nub * 0.72) continue;
        canvas.drawCircle(dot, nub * 0.065, grain);
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(PointingStickPainter oldDelegate) =>
      oldDelegate.lean != lean ||
      oldDelegate.press != press ||
      oldDelegate.isFloating != isFloating ||
      oldDelegate.palette != palette;
}

/// Paints the round arrow pad shown around a held pointing stick.
class PointingStickPadPainter extends CustomPainter {
  /// Creates a painter for the pad around a stick that leans by [lean].
  const PointingStickPadPainter({
    required this.palette,
    required this.surface,
    required this.push,
    required this.lean,
  });

  /// The sensor's colours.
  final SensorPalette palette;

  /// The colour of the pad, as other popups have.
  final Color surface;

  /// The held directions, from the centre to a length of 1.
  final Offset push;

  /// The finger, from the centre to a length of 1.
  final Offset lean;

  @override
  void paint(Canvas canvas, Size size) {
    final radius = math.min(size.width, size.height) / 2;
    if (radius <= 0) return;
    canvas
      ..save()
      ..translate(size.width / 2, size.height / 2);
    final disc = Path()
      ..addOval(Rect.fromCircle(center: Offset.zero, radius: radius));
    _paintRaised(canvas, disc, surface.withValues(alpha: 1), radius * 0.12);
    final strength = math.min(push.distance, 1.0);
    if (strength > 0.01) {
      final target = push / push.distance * radius;
      canvas
        ..save()
        ..clipPath(disc)
        ..drawCircle(
          target,
          radius,
          Paint()
            ..shader = RadialGradient(
              colors: [
                palette.accent.withValues(alpha: 0.55 * strength),
                palette.accent.withValues(alpha: 0),
              ],
            ).createShader(Rect.fromCircle(center: target, radius: radius)),
        )
        ..restore();
    }
    for (final direction in SensorDirection.values) {
      final axis = _axisOf(direction);
      final lit = (push.dx * axis.dx + push.dy * axis.dy).clamp(0.0, 1.0);
      _paintChevron(
        canvas,
        axis * radius * (0.76 + 0.04 * lit),
        axis,
        radius * 0.12,
        Color.lerp(palette.mark, palette.accent, math.min(1, lit * 1.5))!,
      );
    }
    _paintRaised(
      canvas,
      Path()..addOval(
        Rect.fromCircle(center: lean * radius * 0.24, radius: radius * 0.34),
      ),
      palette.accent,
      radius * 0.08,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(PointingStickPadPainter oldDelegate) =>
      oldDelegate.push != push ||
      oldDelegate.lean != lean ||
      oldDelegate.surface != surface ||
      oldDelegate.palette != palette;
}

/// How the button of a radial menu looks.
enum RadialMenuButtonStyle {
  /// A round button in the sensor's middle, with its items fanned out above it.
  fan,

  /// A round button that fills a sensor between keys.
  round,

  /// Only the icon, on a plate that looks like a key.
  key,
}

/// Paints the resting button of a radial menu.
class RadialMenuButtonPainter extends CustomPainter {
  /// Creates a painter for a menu of [itemCount] items.
  const RadialMenuButtonPainter({
    required this.palette,
    required this.style,
    required this.glyph,
    required this.iconColor,
    required this.labelStyle,
    required this.textScaler,
    required this.textDirection,
    required this.scaleFactor,
    required this.itemCount,
    required this.sweepAngle,
    required this.press,
  });

  /// The sensor's colours.
  final SensorPalette palette;

  /// How the button looks.
  final RadialMenuButtonStyle style;

  /// What the button shows: the icon, or else the label, or else three dots.
  final ({IconData? icon, String? label}) glyph;

  /// The colour of the resting glyph in [RadialMenuButtonStyle.key].
  final Color iconColor;

  /// The style of a label, without a colour or size.
  final TextStyle labelStyle;

  /// Scales a label.
  final TextScaler textScaler;

  /// Which way an icon that follows the text direction points.
  final TextDirection textDirection;

  /// The keyboard's scale.
  final double scaleFactor;

  /// How many items the menu has.
  final int itemCount;

  /// The angle the items spread over.
  final double sweepAngle;

  /// How far the button is pressed, from 0 to 1.
  final double press;

  @override
  void paint(Canvas canvas, Size size) {
    final radius = math.min(size.width, size.height) / 2;
    if (radius <= 0) return;
    final centre = size.center(Offset.zero);
    switch (style) {
      case RadialMenuButtonStyle.fan:
        final button = centre + Offset(0, radius * 0.22);
        _paintItems(canvas, button, radius);
        _paintButton(canvas, button, radius * (0.36 - 0.03 * press));
      case RadialMenuButtonStyle.round:
        _paintButton(canvas, centre, radius * (0.9 - 0.04 * press));
      case RadialMenuButtonStyle.key:
        _paintGlyph(
          canvas,
          centre,
          Color.lerp(iconColor, palette.accent, press)!,
          // As large as the icon of a key, unless the key is tiny.
          iconSize: math.min(20 * scaleFactor, radius * 1.4),
          labelBounds: size * 0.8,
        );
    }
  }

  void _paintItems(Canvas canvas, Offset button, double radius) {
    final color = Color.lerp(palette.mark, palette.accent, press)!;
    final dots = math.min(itemCount, 7);
    for (var i = 0; i < dots; i++) {
      final angle =
          -math.pi / 2 +
          (dots == 1 ? 0 : (i / (dots - 1) - 0.5) * math.min(sweepAngle, 5));
      canvas.drawCircle(
        button + Offset.fromDirection(angle, radius * (0.68 + 0.06 * press)),
        radius * 0.08,
        Paint()..color = color,
      );
    }
  }

  void _paintButton(Canvas canvas, Offset centre, double radius) {
    _paintRaised(
      canvas,
      Path()..addOval(Rect.fromCircle(center: centre, radius: radius)),
      Color.lerp(palette.control, palette.accent, press)!,
      radius * 0.2,
    );
    _paintGlyph(
      canvas,
      centre,
      Color.lerp(palette.mark, palette.onAccent, press)!,
      iconSize: radius * 1.2,
      labelBounds: Size(radius * 1.5, radius * 1.2),
    );
  }

  void _paintGlyph(
    Canvas canvas,
    Offset centre,
    Color color, {
    required double iconSize,
    required Size labelBounds,
  }) {
    final (:icon, :label) = glyph;
    if (icon != null) {
      _paintIcon(canvas, icon, centre, iconSize, color);
    } else if (label != null && label.isNotEmpty) {
      _paintLabel(
        canvas,
        label,
        labelStyle.copyWith(color: color, fontSize: iconSize * 0.8),
        textScaler,
        centre,
        labelBounds,
      );
    } else {
      final dots = Paint()..color = color;
      for (var i = -1; i <= 1; i++) {
        canvas.drawCircle(
          centre + Offset(i * iconSize * 0.3, 0),
          iconSize * 0.1,
          dots,
        );
      }
    }
  }

  void _paintIcon(
    Canvas canvas,
    IconData icon,
    Offset centre,
    double size,
    Color color,
  ) {
    canvas
      ..save()
      ..translate(centre.dx, centre.dy);
    if (icon.matchTextDirection && textDirection == TextDirection.rtl) {
      canvas.scale(-1, 1);
    }
    _paintLabel(
      canvas,
      String.fromCharCode(icon.codePoint),
      TextStyle(
        color: color,
        fontSize: size,
        height: 1,
        fontFamily: icon.fontFamily,
        package: icon.fontPackage,
        fontFamilyFallback: icon.fontFamilyFallback,
      ),
      TextScaler.noScaling,
      Offset.zero,
      Size.square(size),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(RadialMenuButtonPainter oldDelegate) =>
      oldDelegate.press != press ||
      oldDelegate.style != style ||
      oldDelegate.glyph != glyph ||
      oldDelegate.iconColor != iconColor ||
      oldDelegate.labelStyle != labelStyle ||
      oldDelegate.textScaler != textScaler ||
      oldDelegate.textDirection != textDirection ||
      oldDelegate.scaleFactor != scaleFactor ||
      oldDelegate.itemCount != itemCount ||
      oldDelegate.sweepAngle != sweepAngle ||
      oldDelegate.palette != palette;
}
