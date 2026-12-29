import 'dart:math' as math;
import 'dart:ui' as ui show Gradient, lerpDouble;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import '../copy_with.dart';
import '../layout/polygon_outline.dart';

/// The shadow drawn behind a flat keycap.
///
/// A minor release may add values: end a `switch` with a default case.
enum KeyShadowStyle {
  /// A thin, hard edge below the key, as on phone keyboards.
  keycapLip,

  /// A soft, blurred shadow.
  soft,

  /// No shadow.
  none,
}

/// Where a keycap's press is, and how the key looks around it.
///
/// The press amount is the one animation a key has: the same value that
/// sinks the key moves a sculpted cap's face. A style reads it to paint
/// the cap, never to lay anything out.
@immutable
final class KeycapState {
  /// Creates a keycap state.
  const KeycapState({
    this.press = 0,
    this.isActive = false,
    this.isHovered = false,
    this.isFocused = false,
    this.isMarked = false,
    this.focusScale = 1,
  });

  /// The resting state: no press, no highlight.
  static const KeycapState resting = KeycapState();

  /// How far the cap is pressed, from 0 to 1, already eased.
  final double press;

  /// Whether the key is doing something: held down, or toggled on.
  final bool isActive;

  /// Whether a pointer is over the key.
  final bool isHovered;

  /// Whether the key has focus.
  final bool isFocused;

  /// Whether a mark is on the key.
  final bool isMarked;

  /// How much the key is grown by focus, such as 1.05.
  final double focusScale;

  /// A copy with the given fields replaced.
  ///
  /// A field left out keeps its value, and null clears one that may be null.
  KeycapState Function({
    double press,
    bool isActive,
    bool isHovered,
    bool isFocused,
    bool isMarked,
    double focusScale,
  })
  get copyWith => _copyWith;

  KeycapState _copyWith({
    Object? press = unset,
    Object? isActive = unset,
    Object? isHovered = unset,
    Object? isFocused = unset,
    Object? isMarked = unset,
    Object? focusScale = unset,
  }) => KeycapState(
    press: given(press, this.press),
    isActive: given(isActive, this.isActive),
    isHovered: given(isHovered, this.isHovered),
    isFocused: given(isFocused, this.isFocused),
    isMarked: given(isMarked, this.isMarked),
    focusScale: given(focusScale, this.focusScale),
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is KeycapState &&
          other.press == press &&
          other.isActive == isActive &&
          other.isHovered == isHovered &&
          other.isFocused == isFocused &&
          other.isMarked == isMarked &&
          other.focusScale == focusScale;

  @override
  int get hashCode =>
      Object.hash(press, isActive, isHovered, isFocused, isMarked, focusScale);

  @override
  String toString() =>
      'KeycapState(press: $press, active: $isActive, hovered: $isHovered, '
      'focused: $isFocused, marked: $isMarked, focusScale: $focusScale)';
}

/// The colours a keycap is painted with, resolved from the theme, the
/// binding's style and its mark.
@immutable
final class KeycapColors {
  /// Creates the colours of a keycap.
  const KeycapColors({
    required this.key,
    required this.rim,
    required this.pressed,
    required this.legend,
  });

  /// The key's colour at rest.
  final Color key;

  /// The colour of the cap's side wall, under the face.
  final Color rim;

  /// The key's colour while it is pressed.
  final Color pressed;

  /// The colour of the legends printed on the cap.
  final Color legend;

  /// A copy with the given fields replaced.
  ///
  /// A field left out keeps its value, and null clears one that may be null.
  KeycapColors Function({Color key, Color rim, Color pressed, Color legend})
  get copyWith => _copyWith;

  KeycapColors _copyWith({
    Object? key = unset,
    Object? rim = unset,
    Object? pressed = unset,
    Object? legend = unset,
  }) => KeycapColors(
    key: given(key, this.key),
    rim: given(rim, this.rim),
    pressed: given(pressed, this.pressed),
    legend: given(legend, this.legend),
  );

  /// Interpolates between [a] and [b], for a theme animation.
  static KeycapColors? lerp(KeycapColors? a, KeycapColors? b, double t) {
    if (identical(a, b)) return a ?? b;
    final from = a;
    final to = b;
    if (from == null) return to;
    if (to == null) return from;
    return KeycapColors(
      key: Color.lerp(from.key, to.key, t)!,
      rim: Color.lerp(from.rim, to.rim, t)!,
      pressed: Color.lerp(from.pressed, to.pressed, t)!,
      legend: Color.lerp(from.legend, to.legend, t)!,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is KeycapColors &&
          other.key == key &&
          other.rim == rim &&
          other.pressed == pressed &&
          other.legend == legend;

  @override
  int get hashCode => Object.hash(key, rim, pressed, legend);
}

/// The resting geometry of a keycap: its outline, its top face, and where
/// legends are laid out.
///
/// Resolved once per key by size, shape and style, and reused while none of
/// them changes. Pressing never changes it: the pressed face is the resting
/// one moved by a paint transform.
@immutable
final class KeycapGeometry {
  /// Creates a keycap geometry.
  const KeycapGeometry({
    required this.outline,
    required this.face,
    required this.legendBounds,
    required this.frontLegendBounds,
  });

  /// The whole cap, as painted: the key's outline, cut by floating sensors.
  final Path outline;

  /// The top face, inside [outline]: the whole outline on a flat cap.
  final Path face;

  /// Where the legends of the top and middle rows are laid out.
  final Rect legendBounds;

  /// Where the front legends are laid out, below [face].
  final Rect frontLegendBounds;

  @override
  String toString() =>
      'KeycapGeometry(outline: ${outline.getBounds()}, '
      'face: ${face.getBounds()}, legendBounds: $legendBounds, '
      'frontLegendBounds: $frontLegendBounds)';
}

/// How a keycap is drawn.
///
/// The default is [KeycapStyle.flat], which keeps the phone keyboard's look.
/// [KeycapStyle.sculpted] draws a physical cap: a darker rim with a lit side
/// and a top face set into it.
///
/// Extend [CustomKeycap] to draw a cap of your own through the public
/// library, as `CustomKeyShape` does for shapes.
///
/// ```dart
/// const KeyboardTheme(...
///   keycap: KeycapStyle.sculpted(),
/// );
/// ```
///
/// A minor release may add subtypes: end a `switch` with a default case.
@immutable
sealed class KeycapStyle {
  /// Creates a keycap style.
  const KeycapStyle();

  /// A flat cap: the key's outline filled with its colour, with a shadow.
  const factory KeycapStyle.flat({
    KeyShadowStyle shadow,
    double elevation,
    Color? shadowColor,
  }) = FlatKeycap;

  /// A sculpted cap: a rim, lit sides and a top face set into them.
  const factory KeycapStyle.sculpted({
    double lightAngle,
    double rimWidth,
    double faceOffset,
    bool isDished,
    double pressDepth,
  }) = SculptedKeycap;

  /// The geometry of a cap with [outline], inside [bounds].
  ///
  /// The key widget resolves this once per size, shape and style and
  /// caches it; a style may be asked again whenever one of them changes.
  KeycapGeometry geometry(Path outline, Rect bounds) {
    final face = this.face(outline, KeycapState.resting);
    final faceBounds = face.getBounds();
    final legendBounds = faceBounds.isEmpty ? bounds : faceBounds;
    return KeycapGeometry(
      outline: outline,
      face: face,
      legendBounds: legendBounds,
      frontLegendBounds: Rect.fromLTRB(
        bounds.left,
        legendBounds.bottom,
        bounds.right,
        bounds.bottom,
      ),
    );
  }

  /// The top face, inside [outline], for [state].
  ///
  /// This is the face legends are laid out in, and the one a press moves.
  Path face(Path outline, KeycapState state);

  /// How far the face and its legends move when pressed by [press].
  ///
  /// Zero for a style whose face does not sink. The default is zero: a flat
  /// cap moves as a whole, with the key.
  Offset pressOffset(Size size, double press) => Offset.zero;

  /// Paints the cap in [outline], under the legends.
  ///
  /// [colors] are already resolved; [state] carries the eased press so a
  /// style can sink its face without a second animation.
  void paint(
    Canvas canvas,
    Path outline,
    KeycapState state,
    KeycapColors colors,
  );

  /// This style at [t] of the way to [other].
  ///
  /// Two styles of the same kind blend their fields; a custom style keeps
  /// its own and switches at the halfway point unless it overrides this.
  KeycapStyle lerpTo(KeycapStyle other, double t) => t < 0.5 ? this : other;

  /// Interpolates between [a] and [b], for a theme animation.
  static KeycapStyle lerp(KeycapStyle? a, KeycapStyle? b, double t) {
    if (identical(a, b)) return a ?? b ?? const FlatKeycap();
    final from = a ?? const FlatKeycap();
    final to = b ?? const FlatKeycap();
    return from.lerpTo(to, t);
  }

  /// This style with its lengths in pixels multiplied by [scaleFactor].
  ///
  /// The keyboard calls it once, with its own scale, before it draws the cap.
  /// Override it in a style that has such lengths, like the width of an edge.
  /// Fractions of the key need no scaling, so the default returns this style.
  KeycapStyle scaled(double scaleFactor) => this;
}

/// Stands for every [KeycapStyle] a later minor release may add.
///
/// It is never made and not exported, so a `switch` outside this package
/// can't name it and the compiler asks for a default case there. Inside the
/// package a `switch` names it, and the compiler goes on listing the places
/// that a new style has to be handled in.
@internal
abstract final class UnlistedKeycapStyle extends KeycapStyle {
  const UnlistedKeycapStyle._();
}

/// A flat keycap: the default, phone-keyboard look.
///
/// It fills the key's outline with the key colour and draws a drop shadow
/// behind it: a hard lip, a soft blur or none.
final class FlatKeycap extends KeycapStyle {
  /// Creates a flat keycap.
  const FlatKeycap({
    this.shadow = KeyShadowStyle.keycapLip,
    this.elevation = 1,
    this.shadowColor,
  }) : assert(elevation >= 0, 'elevation must not be negative');

  /// The kind of shadow behind the cap.
  final KeyShadowStyle shadow;

  /// How far the shadow reaches or blurs, before the keyboard's scale.
  final double elevation;

  /// The shadow's colour, at each style's own opacity. Null draws black.
  final Color? shadowColor;

  @override
  Path face(Path outline, KeycapState state) => outline;

  @override
  KeycapGeometry geometry(Path outline, Rect bounds) => KeycapGeometry(
    outline: outline,
    face: outline,
    // A flat cap keeps legends in the whole key, outline or not: a polygon
    // key's legends have always been laid out in its cell.
    legendBounds: bounds,
    frontLegendBounds: bounds,
  );

  @override
  void paint(
    Canvas canvas,
    Path outline,
    KeycapState state,
    KeycapColors colors,
  ) {
    canvas.drawPath(outline, Paint()..color = colors.key);
  }

  /// A copy with the given fields replaced.
  ///
  /// A field left out keeps its value, and null clears one that may be null.
  FlatKeycap Function({
    KeyShadowStyle shadow,
    double elevation,
    Color? shadowColor,
  })
  get copyWith => _copyWith;

  FlatKeycap _copyWith({
    Object? shadow = unset,
    Object? elevation = unset,
    Object? shadowColor = unset,
  }) => FlatKeycap(
    shadow: given(shadow, this.shadow),
    elevation: given(elevation, this.elevation),
    shadowColor: given(shadowColor, this.shadowColor),
  );

  @override
  KeycapStyle lerpTo(KeycapStyle other, double t) {
    if (other is! FlatKeycap) return t < 0.5 ? this : other;
    return FlatKeycap(
      shadow: t < 0.5 ? shadow : other.shadow,
      elevation: ui.lerpDouble(elevation, other.elevation, t)!,
      shadowColor: Color.lerp(shadowColor, other.shadowColor, t),
    );
  }

  @override
  KeycapStyle scaled(double scaleFactor) =>
      copyWith(elevation: elevation * scaleFactor);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is FlatKeycap &&
          other.shadow == shadow &&
          other.elevation == elevation &&
          other.shadowColor == shadowColor;

  @override
  int get hashCode => Object.hash(FlatKeycap, shadow, elevation, shadowColor);

  @override
  String toString() =>
      'KeycapStyle.flat(shadow: $shadow, elevation: $elevation, '
      'shadowColor: $shadowColor)';
}

/// A sculpted keycap: a physical cap with a rim, lit sides and a top face.
///
/// Everything is built from the key's outline, so rotated keys, polygon keys
/// and stepped KLE keys work. The face is the outline inset by [rimWidth] and
/// moved towards the back by [faceOffset]; the rim around it is filled with
/// the rim colour and lit from [lightAngle].
final class SculptedKeycap extends KeycapStyle {
  /// Creates a sculpted keycap.
  const SculptedKeycap({
    this.lightAngle = -25,
    this.rimWidth = 0.13,
    this.faceOffset = 0.05,
    this.isDished = true,
    this.pressDepth = 0.5,
  }) : assert(
         rimWidth > 0 && rimWidth < 0.5,
         'rimWidth is a fraction of the smaller side, from 0 up to 0.5',
       ),
       assert(
         faceOffset >= 0 && faceOffset < rimWidth,
         'faceOffset is a fraction of the smaller side, below rimWidth',
       ),
       assert(
         pressDepth >= 0 && pressDepth <= 1,
         'pressDepth goes from 0 (no sink) to 1 (the whole rim)',
       );

  /// Where the light comes from, in degrees clockwise from up.
  ///
  /// -25 lights the cap from above and a little to the left: the back
  /// wall catches the light, the front wall is in shade, as keycaps look
  /// on a desk.
  final double lightAngle;

  /// How wide the rim is, as a fraction of the key's smaller side.
  final double rimWidth;

  /// How far the face sits towards the back, as a fraction of the smaller
  /// side.
  ///
  /// The face moves up, so the back rim is narrower than the front one.
  final double faceOffset;

  /// Whether the face has a soft concave shading.
  final bool isDished;

  /// How far the face sinks when pressed, from 0 to 1.
  ///
  /// It is a share of [rimWidth]: at 1 the face sinks the whole rim, at the
  /// default of 0.5 it sinks half of it.
  final double pressDepth;

  /// The rim's width in pixels on a cap of [size].
  double rimFor(Size size) => rimWidth * size.shortestSide;

  /// How far the face sits towards the back, in pixels on a cap of [size].
  double faceShiftFor(Size size) => faceOffset * size.shortestSide;

  /// The last face inset from each outline, so a repaint does not work it
  /// out again.
  static final Expando<(double, double, Path)> _faces = Expando();

  /// The face of [outline] at rest, before it is moved or pressed.
  Path _restingFace(Path outline) {
    final cached = _faces[outline];
    if (cached != null && cached.$1 == rimWidth && cached.$2 == faceOffset) {
      return cached.$3;
    }
    final face = _insetFace(outline);
    _faces[outline] = (rimWidth, faceOffset, face);
    return face;
  }

  Path _insetFace(Path outline) {
    final bounds = outline.getBounds();
    if (bounds.isEmpty) return outline;
    final inset = rimFor(bounds.size);
    final shifted = _insetOutline(outline, inset);
    final face = shifted ?? _rectangleFace(bounds, inset);
    return face.shift(Offset(0, -faceShiftFor(bounds.size)));
  }

  /// The rectangle face a shape that cannot be inset falls back to.
  ///
  /// A thin or deeply concave outline leaves no valid inset. The cap then
  /// draws its face as a rounded rectangle inside the outline's bounds,
  /// with the same rim width, so it still reads as a keycap.
  Path _rectangleFace(Rect bounds, double inset) {
    final rect = bounds.deflate(inset);
    final safe = rect.width > 0 && rect.height > 0 ? rect : bounds;
    final radius = Radius.circular(
      math.min(safe.shortestSide * 0.2, math.max(1, inset)),
    );
    return Path()..addRRect(RRect.fromRectAndRadius(safe, radius));
  }

  @override
  Path face(Path outline, KeycapState state) => _restingFace(outline);

  @override
  Offset pressOffset(Size size, double press) =>
      Offset(0, pressDepth * press.clamp(0.0, 1.0) * rimFor(size));

  @override
  void paint(
    Canvas canvas,
    Path outline,
    KeycapState state,
    KeycapColors colors,
  ) {
    final bounds = outline.getBounds();
    if (bounds.isEmpty) return;
    final size = bounds.size;
    final press = state.press.clamp(0.0, 1.0);

    // The walls: the whole outline in the rim colour, lit along the light.
    // The back wall catches the light and the front wall falls into shade;
    // the face covers the middle.
    final light = _lightDirection;
    final reach = size.longestSide / 2;
    final litWall = Color.lerp(colors.key, colors.rim, 0.3)!;
    canvas.drawPath(
      outline,
      Paint()
        ..shader = ui.Gradient.linear(
          bounds.center + light * reach,
          bounds.center - light * reach,
          [litWall, colors.rim, _darken(colors.rim, 0.14)],
          const [0.0, 0.55, 1.0],
        ),
    );

    // The face, sunk by the press. The key's own motion already carries the
    // whole cap; this moves the face inside the rim.
    final face = _restingFace(outline).shift(pressOffset(size, press));
    final faceBounds = face.getBounds();
    if (faceBounds.isEmpty) return;
    final faceColor =
        Color.lerp(colors.key, colors.pressed, press) ?? colors.key;
    // The face's edge rounds over into the walls: a highlight along its back
    // edge and a shade along its front edge. Both are stops of the face's own
    // gradient, so a board of keys pays for one fill each and no clip.
    canvas.drawPath(
      face,
      Paint()
        ..shader = ui.Gradient.linear(
          faceBounds.topCenter,
          faceBounds.bottomCenter,
          [
            _lighten(faceColor, 0.3),
            _lighten(faceColor, 0.05),
            _darken(faceColor, 0.04),
            _darken(faceColor, 0.11),
          ],
          const [0.0, 0.07, 0.93, 1.0],
        ),
    );

    if (isDished) _paintDish(canvas, face, faceBounds);
  }

  /// The direction the light comes from, in the key's own coordinates.
  Offset get _lightDirection {
    final radians = lightAngle * math.pi / 180;
    return Offset(math.sin(radians), -math.cos(radians));
  }

  /// A soft concave shade on [face]: darker in the middle, a little lighter
  /// at the edges.
  void _paintDish(Canvas canvas, Path face, Rect bounds) {
    canvas.drawPath(
      face,
      Paint()
        ..shader = ui.Gradient.radial(
          bounds.center.translate(0, bounds.height * 0.06),
          bounds.longestSide * 0.7,
          const [Color(0x12000000), Color(0x00000000), Color(0x0AFFFFFF)],
          const [0.0, 0.6, 1.0],
        ),
    );
  }

  /// A copy with the given fields replaced.
  ///
  /// A field left out keeps its value, and null clears one that may be null.
  SculptedKeycap Function({
    double lightAngle,
    double rimWidth,
    double faceOffset,
    bool isDished,
    double pressDepth,
  })
  get copyWith => _copyWith;

  SculptedKeycap _copyWith({
    Object? lightAngle = unset,
    Object? rimWidth = unset,
    Object? faceOffset = unset,
    Object? isDished = unset,
    Object? pressDepth = unset,
  }) => SculptedKeycap(
    lightAngle: given(lightAngle, this.lightAngle),
    rimWidth: given(rimWidth, this.rimWidth),
    faceOffset: given(faceOffset, this.faceOffset),
    isDished: given(isDished, this.isDished),
    pressDepth: given(pressDepth, this.pressDepth),
  );

  @override
  KeycapStyle lerpTo(KeycapStyle other, double t) {
    if (other is! SculptedKeycap) return t < 0.5 ? this : other;
    return SculptedKeycap(
      lightAngle: ui.lerpDouble(lightAngle, other.lightAngle, t)!,
      rimWidth: ui.lerpDouble(rimWidth, other.rimWidth, t)!,
      faceOffset: ui.lerpDouble(faceOffset, other.faceOffset, t)!,
      isDished: t < 0.5 ? isDished : other.isDished,
      pressDepth: ui.lerpDouble(pressDepth, other.pressDepth, t)!,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SculptedKeycap &&
          other.lightAngle == lightAngle &&
          other.rimWidth == rimWidth &&
          other.faceOffset == faceOffset &&
          other.isDished == isDished &&
          other.pressDepth == pressDepth;

  @override
  int get hashCode => Object.hash(
    SculptedKeycap,
    lightAngle,
    rimWidth,
    faceOffset,
    isDished,
    pressDepth,
  );

  @override
  String toString() =>
      'KeycapStyle.sculpted(lightAngle: $lightAngle, rimWidth: $rimWidth, '
      'faceOffset: $faceOffset, isDished: $isDished, '
      'pressDepth: $pressDepth)';
}

/// The escape hatch: extend it to draw a keycap of your own.
///
/// A custom cap is usable through `flutter_layered_keyboard.dart` alone. It
/// inherits [KeycapStyle.lerpTo]'s halfway switch and [KeycapStyle.geometry]'s
/// face bounds; override them with its own fields and `copyWith`.
abstract base class CustomKeycap extends KeycapStyle {
  /// Creates a custom keycap.
  const CustomKeycap();
}

/// The outline of [path] inset by [inset], or null when it cannot be.
///
/// Each contour is flattened and inset with the polygon outline code keys
/// already use, so rounded and slanted outlines keep their shape. A contour
/// whose inset would cross itself or swallow a thin part gives up and the
/// caller falls back.
Path? _insetOutline(Path path, double inset) {
  if (inset <= 0) return path;
  final contours = _flattenPath(path);
  if (contours.isEmpty) return null;
  final result = Path()..fillType = path.fillType;
  for (final contour in contours) {
    final face = _insetContour(contour, inset);
    if (face == null) return null;
    result.addPath(face, Offset.zero);
  }
  return result;
}

/// [contour] inset by [inset], or null when it cannot be.
///
/// A rounded corner tighter than [inset] has no inset of its own: its
/// short flattened edges would be swallowed. Those edges are collapsed
/// first, each into the point where its neighbours meet, so the corner
/// becomes the sharp corner of its straight sides; the inset is then
/// rounded again.
Path? _insetContour(List<Offset> contour, double inset) {
  if (contour.length < 3) return null;
  if (insetPolygonIsValid(contour, inset)) {
    final points = insetPolygonPoints(contour, inset);
    if (points != null && points.length >= 3) {
      return Path()..addPolygon(points, true);
    }
  }
  final collapsed = _collapseSwallowedEdges(contour, inset);
  if (collapsed == null || !insetPolygonIsValid(collapsed, inset)) {
    return null;
  }
  final points = insetPolygonPoints(collapsed, inset);
  if (points == null || points.length < 3) return null;
  return roundedPolygonPath(points, inset * 0.6);
}

/// [points] with every edge its inset by [inset] would swallow replaced
/// by the point where the edges on either side meet, shortest first, or
/// null when too few points are left.
List<Offset>? _collapseSwallowedEdges(List<Offset> points, double inset) {
  final current = List.of(points);
  while (current.length >= 3) {
    final offset = insetPolygonPoints(current, inset);
    if (offset == null || offset.length != current.length) return null;
    final n = current.length;
    int? shortest;
    var shortestLength = double.infinity;
    for (var i = 0; i < n; i++) {
      final original = current[(i + 1) % n] - current[i];
      final moved = offset[(i + 1) % n] - offset[i];
      final isSwallowed = original.dx * moved.dx + original.dy * moved.dy <= 0;
      if (isSwallowed && original.distance < shortestLength) {
        shortestLength = original.distance;
        shortest = i;
      }
    }
    if (shortest == null) return current;
    final i = shortest;
    final meet = _lineIntersection(
      current[(i - 1 + n) % n],
      current[i],
      current[(i + 1) % n],
      current[(i + 2) % n],
    );
    final next = (i + 1) % n;
    if (meet == null) {
      current.removeAt(next);
    } else {
      current[i] = meet;
      current.removeAt(next);
    }
  }
  return null;
}

/// Where the line through [a] and [b] meets the line through [c] and
/// [d], or null when they are parallel.
Offset? _lineIntersection(Offset a, Offset b, Offset c, Offset d) {
  final r = b - a;
  final q = d - c;
  final denominator = r.dx * q.dy - r.dy * q.dx;
  if (denominator.abs() < 1e-9) return null;
  final t = ((c.dx - a.dx) * q.dy - (c.dy - a.dy) * q.dx) / denominator;
  return a + r * t;
}

/// [path]'s contours as dense point lists, ready for the polygon code.
List<List<Offset>> _flattenPath(Path path) {
  final contours = <List<Offset>>[];
  for (final metric in path.computeMetrics()) {
    final length = metric.length;
    if (length <= 0) continue;
    final steps = math.max(3, (length / math.max(0.5, length / 180)).ceil());
    final points = <Offset>[];
    for (var i = 0; i < steps; i++) {
      final tangent = metric.getTangentForOffset(length * i / steps);
      if (tangent == null) continue;
      final point = tangent.position;
      if (points.isEmpty || (points.last - point).distanceSquared > 1e-6) {
        points.add(point);
      }
    }
    if (points.length > 1 &&
        (points.first - points.last).distanceSquared <= 1e-6) {
      points.removeLast();
    }
    if (points.length >= 3) contours.add(points);
  }
  return contours;
}

Color _lighten(Color color, double amount) =>
    Color.lerp(color, const Color(0xFFFFFFFF), amount)!;

Color _darken(Color color, double amount) =>
    Color.lerp(color, const Color(0xFF000000), amount)!;
