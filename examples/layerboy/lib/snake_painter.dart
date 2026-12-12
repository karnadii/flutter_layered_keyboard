import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'play_frame.dart';
import 'snake_engine.dart';

/// Paints a [SnakeEngine] board as LCD pixels on the shared grid.
class SnakePainter extends CustomPainter {
  /// Creates a painter for [engine] as of [tickCount].
  ///
  /// The tick is copied into the painter rather than read back from the
  /// engine in [shouldRepaint]: the engine is one mutable object shared
  /// by the old and new painters, so comparing through it would always
  /// read equal and the board would never repaint.
  ///
  /// [progress] is how far the snake has travelled from its previous
  /// cells toward its current ones, 0..1, so motion glides between
  /// ticks in whole-pixel steps. [light] is the paper color for the
  /// head's eyes; when it is null the head is painted plain.
  const SnakePainter(
    this.engine, {
    required this.tickCount,
    required this.dark,
    required this.darker,
    this.progress = 0,
    this.light,
  });

  /// The game to draw.
  final SnakeEngine engine;

  /// The engine's tick when this painter was created.
  final int tickCount;

  /// How far from the previous cells to the current ones, 0..1.
  final double progress;

  /// The snake's body color.
  final Color dark;

  /// The head, food and border color.
  final Color darker;

  /// The paper color for the head's eyes, or null for a plain head.
  final Color? light;

  @override
  void paint(Canvas canvas, Size size) {
    final grid = PixelGrid(size);
    grid.drawBorder(canvas, darker);
    final t = progress.clamp(0.0, 1.0);

    final previous = engine.previousBody;

    /// Segment [i]'s drawn cell at glide [at]: its fractional cell
    /// position snapped to whole LCD pixels.
    ({double fx, double fy}) glide(int i, double at) {
      final current = engine.body[i];
      if (previous.isEmpty) {
        return (fx: current.x.toDouble(), fy: current.y.toDouble());
      }
      final from = previous[math.min(i, previous.length - 1)];
      return (
        fx: from.x + (current.x - from.x) * at,
        fy: from.y + (current.y - from.y) * at,
      );
    }

    Rect segAt(int i, double at) {
      final pos = glide(i, at);
      return grid.rect(
        grid.boundaryX(pos.fx, engine.cols),
        grid.boundaryY(pos.fy, engine.rows),
        grid.boundaryX(pos.fx + 1, engine.cols),
        grid.boundaryY(pos.fy + 1, engine.rows),
      );
    }

    void fill(Rect rect, Color color) => canvas.drawRect(
      rect,
      Paint()
        ..isAntiAlias = false
        ..color = color,
    );

    // A square filled with a pixel radius: stacked virtual-pixel
    // rows whose corner insets step down one pixel per row, so the
    // corners are filleted in chunky pixels, never a smooth arc.
    void pixelRoundedRect(Rect rect, Color color, int cutRows) {
      final px = grid.pixel;
      final rowsPx = (rect.height / px).round();
      final colsPx = (rect.width / px).round();
      final cut = cutRows.clamp(0, math.min(rowsPx, colsPx) ~/ 2);
      for (var r = 0; r < rowsPx; r++) {
        final edge = math.min(r, rowsPx - 1 - r);
        final inset = edge < cut ? (cut - edge) * px : 0.0;
        fill(
          Rect.fromLTRB(
            rect.left + inset,
            rect.top + r * px,
            rect.right - inset,
            math.min(rect.top + (r + 1) * px, rect.bottom),
          ),
          color,
        );
      }
    }

    // Body segments as pixel-rounded squares, tail first.
    for (var i = engine.body.length - 1; i >= 1; i--) {
      pixelRoundedRect(grid.insetRect(segAt(i, t), 1), dark, 2);
    }

    // The head fills its cell with a deeper pixel radius, two
    // paper pixel eyes toward the way it travels.
    pixelRoundedRect(segAt(0, t), darker, 3);
    final eyeColor = light;
    if (eyeColor != null) {
      final headPos = glide(0, t);
      final hx0 = grid.boundaryX(headPos.fx, engine.cols);
      final hx1 = grid.boundaryX(headPos.fx + 1, engine.cols);
      final hy0 = grid.boundaryY(headPos.fy, engine.rows);
      final hy1 = grid.boundaryY(headPos.fy + 1, engine.rows);
      final cellPxX = hx1 - hx0;
      final cellPxY = hy1 - hy0;
      final eye = math.max(1, (math.min(cellPxX, cellPxY) * 0.2).round());
      final dir = engine.direction;
      final cx = (hx0 + hx1) / 2 + dir.dx * cellPxX * 0.2;
      final cy = (hy0 + hy1) / 2 + dir.dy * cellPxY * 0.2;
      final sideX = -dir.dy * cellPxX * 0.18;
      final sideY = dir.dx * cellPxY * 0.18;
      for (final sign in [1, -1]) {
        final ex = (cx + sign * sideX).round();
        final ey = (cy + sign * sideY).round();
        fill(
          grid.rect(
            ex - eye ~/ 2,
            ey - eye ~/ 2,
            ex - eye ~/ 2 + eye,
            ey - eye ~/ 2 + eye,
          ),
          eyeColor,
        );
      }
    }

    // The food is a small pixel-rounded square that swells a
    // pixel mid-tick, then settles: stepped, like everything else
    // on this panel.
    final pulseStep = (t * 3).floor().clamp(0, 2);
    final foodInset = pulseStep == 1 ? 1 : 2;
    final foodCell = grid.cellRect(
      engine.food.x,
      engine.food.y,
      engine.cols,
      engine.rows,
    );
    pixelRoundedRect(grid.insetRect(foodCell, foodInset), darker, 2);
  }

  @override
  bool shouldRepaint(SnakePainter oldDelegate) =>
      oldDelegate.engine != engine ||
      oldDelegate.tickCount != tickCount ||
      oldDelegate.progress != progress ||
      oldDelegate.dark != dark ||
      oldDelegate.darker != darker ||
      oldDelegate.light != light;
}
