import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'breakout_engine.dart';
import 'play_frame.dart';

/// Paints a [BreakoutEngine] field as LCD pixels on the shared grid.
class BreakoutPainter extends CustomPainter {
  /// Creates a painter for [engine] as of [frame].
  ///
  /// The frame number is copied in rather than read back from a mutable
  /// source at repaint time, so [shouldRepaint] can tell frames apart.
  const BreakoutPainter(
    this.engine, {
    required this.frame,
    required this.dark,
    required this.darker,
    required this.mid,
  });

  /// The game to draw.
  final BreakoutEngine engine;

  /// The frame counter when this painter was created.
  final int frame;

  /// A mid LCD shade, for some bricks.
  final Color mid;

  /// The ball, paddle and border color.
  final Color darker;

  /// A dark LCD shade, for bricks.
  final Color dark;

  @override
  void paint(Canvas canvas, Size size) {
    final grid = PixelGrid(size);
    grid.drawBorder(canvas, darker);

    final innerCols = grid.innerX1 - grid.innerX0;
    final innerRows = grid.innerY1 - grid.innerY0;

    /// Field coordinates snapped to whole pixels.
    int pxX(double fieldX) =>
        grid.innerX0 +
        ((fieldX / BreakoutEngine.fieldWidth) * innerCols).round();
    int pxY(double fieldY) =>
        grid.innerY0 +
        ((fieldY / BreakoutEngine.fieldHeight) * innerRows).round();

    Rect span(double x0, double x1, double y0, double y1) =>
        grid.rect(pxX(x0), pxY(y0), pxX(x1), pxY(y1));

    void fill(Rect rect, Color color) => canvas.drawRect(
      rect,
      Paint()
        ..isAntiAlias = false
        ..color = color,
    );

    /// A pixel ball: whole-pixel rows narrowing toward the poles.
    void pixelBall(int cx, int cy, int radius, Color color) {
      final paint = Paint()
        ..isAntiAlias = false
        ..color = color;
      for (var dy = -radius; dy <= radius; dy++) {
        final half = math.sqrt(radius * radius - dy * dy).floor();
        canvas.drawRect(
          grid.rect(cx - half, cy + dy, cx + half + 1, cy + dy + 1),
          paint,
        );
      }
    }

    // Bricks, shaded by row, filling their snapped spans.
    final rowColors = [darker, dark, mid, dark, darker];
    for (var row = 0; row < BreakoutEngine.brickRows; row++) {
      final color = rowColors[row % rowColors.length];
      for (var col = 0; col < BreakoutEngine.brickCols; col++) {
        if (!engine.brickAt(col, row)) continue;
        fill(
          span(
            BreakoutEngine.brickLeft(col),
            BreakoutEngine.brickLeft(col) + BreakoutEngine.brickWidth,
            BreakoutEngine.brickTopOf(row),
            BreakoutEngine.brickTopOf(row) + BreakoutEngine.brickHeight,
          ),
          color,
        );
      }
    }

    // Paddle.
    final halfPaddle = engine.effectivePaddleWidth / 2;
    fill(
      span(
        engine.paddleX - halfPaddle,
        engine.paddleX + halfPaddle,
        BreakoutEngine.paddleY,
        BreakoutEngine.paddleY + BreakoutEngine.paddleHeight,
      ),
      darker,
    );

    // The ball's trail: fading pixel echoes dragging behind it,
    // half ball, half LCD shadow.
    final diameterPx =
        (pxX(engine.ballX + BreakoutEngine.ballRadius) -
                pxX(engine.ballX - BreakoutEngine.ballRadius))
            .clamp(4, 9);
    final radiusPx = math.max(2, diameterPx ~/ 2);
    final trail = engine.trail;
    for (var i = 0; i < trail.length; i++) {
      final point = trail[i];
      final fade = (i + 1) / (trail.length + 1);
      final trailRadius = math.max(1, (radiusPx * (0.45 + 0.5 * fade)).round());
      pixelBall(
        pxX(point.x),
        pxY(point.y),
        trailRadius,
        darker.withValues(alpha: 0.32 * fade),
      );
    }

    // Ball.
    pixelBall(pxX(engine.ballX), pxY(engine.ballY), radiusPx, darker);
  }

  @override
  bool shouldRepaint(BreakoutPainter oldDelegate) =>
      oldDelegate.engine != engine ||
      oldDelegate.frame != frame ||
      oldDelegate.dark != dark ||
      oldDelegate.darker != darker ||
      oldDelegate.mid != mid;
}
