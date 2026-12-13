import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../layout/key_cutout.dart';
import '../layout/key_group.dart';
import '../theme/keyboard_theme.dart';

/// The plate of one key group, drawn behind its members.
///
/// Paint only: it takes no touches, and a floating sensor's bites are cut
/// out of it like a keycap's.
///
/// Internal: built by `KeyboardBody`, not exported from the main library.
@internal
class KeyGroupPlate extends StatelessWidget {
  /// Creates the plate widget for [geometry].
  const KeyGroupPlate({
    super.key,
    required this.geometry,
    required this.theme,
    required this.scaleFactor,
  });

  /// Where the group is, plate path included.
  final KeyGroupGeometry geometry;

  /// The keyboard's theme, already scaled.
  final KeyboardTheme theme;

  /// The keyboard's scale factor.
  final double scaleFactor;

  @override
  Widget build(BuildContext context) {
    final effective = theme.effectiveKeyGroup;
    final style = geometry.plateStyle;
    final path = geometry.platePath!;
    Widget plate = CustomPaint(
      painter: _KeyGroupPlatePainter(
        path: path,
        color: style?.color ?? effective.plateColor ?? theme.keyColor,
        border: style?.border ?? effective.plateBorder,
        shadows: style?.shadow ?? effective.plateShadows ?? const <BoxShadow>[],
        scaleFactor: scaleFactor,
        dividers: geometry.sectorDividers,
        dividerWidth: geometry.dividerWidth,
        dividerColor:
            effective.sectorDividerColor ??
            theme.textColor.withValues(alpha: 0.2),
        cutouts: geometry.cutouts,
      ),
    );
    final label = geometry.semanticLabel;
    if (label != null) {
      plate = Semantics(container: true, label: label, child: plate);
    }
    return plate;
  }
}

/// Paints a group plate: its shadows, fill and border, the sector dividers
/// of a partitioned group, and the bites floating sensors take out of it.
class _KeyGroupPlatePainter extends CustomPainter {
  _KeyGroupPlatePainter({
    required this.path,
    required this.color,
    required this.border,
    required this.shadows,
    required this.scaleFactor,
    required this.dividers,
    required this.dividerWidth,
    required this.dividerColor,
    required this.cutouts,
  });

  final Path path;
  final Color color;
  final BorderSide? border;
  final List<BoxShadow> shadows;
  final double scaleFactor;
  final List<(Offset, Offset)> dividers;
  final double dividerWidth;
  final Color dividerColor;
  final List<KeyCutout> cutouts;

  @override
  void paint(Canvas canvas, Size size) {
    final bounds = path.getBounds();
    if (bounds.isEmpty) return;
    if (cutouts.isEmpty) {
      canvas.save();
      canvas.translate(-bounds.left, -bounds.top);
      _drawPlate(canvas, bounds);
      canvas.restore();
      return;
    }
    // Cut on an isolated layer, so the bites show whatever is under the
    // plate instead of erasing through to nothing.
    canvas.saveLayer(bounds.inflate(32), Paint());
    canvas.translate(-bounds.left, -bounds.top);
    _drawPlate(canvas, bounds);
    final erase = Paint()..blendMode = BlendMode.dstOut;
    for (final cutout in cutouts) {
      canvas.drawCircle(cutout.center, cutout.radius, erase);
    }
    canvas.restore();
  }

  void _drawPlate(Canvas canvas, Rect bounds) {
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
    final side = border;
    if (side != null && side.width > 0) {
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
        ..color = dividerColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = dividerWidth
        ..strokeCap = StrokeCap.butt;
      for (final (start, end) in dividers) {
        canvas.drawLine(start, end, paint);
      }
    }
  }

  @override
  bool shouldRepaint(_KeyGroupPlatePainter oldDelegate) =>
      !identical(path, oldDelegate.path) ||
      color != oldDelegate.color ||
      border != oldDelegate.border ||
      !listEquals(shadows, oldDelegate.shadows) ||
      scaleFactor != oldDelegate.scaleFactor ||
      !listEquals(dividers, oldDelegate.dividers) ||
      dividerWidth != oldDelegate.dividerWidth ||
      dividerColor != oldDelegate.dividerColor ||
      !listEquals(cutouts, oldDelegate.cutouts);

  @override
  bool hitTest(Offset position) => false;
}
