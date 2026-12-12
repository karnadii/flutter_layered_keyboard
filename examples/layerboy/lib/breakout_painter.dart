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

    // Bricks and paddle use unrounded field mapping: every
    // brick stays exactly the same width as it moves through the
    // pixel grid, instead of gaining or losing a pixel by position.
    final innerLeft = grid.x(grid.innerX0);
    final innerTop = grid.y(grid.innerY0);
    final innerWidth = innerCols * grid.pixel;
    final innerHeight = innerRows * grid.pixel;
    Rect spanDp(double x0, double x1, double y0, double y1) => Rect.fromLTRB(
      innerLeft + (x0 / BreakoutEngine.fieldWidth) * innerWidth,
      innerTop + (y0 / BreakoutEngine.fieldHeight) * innerHeight,
      innerLeft + (x1 / BreakoutEngine.fieldWidth) * innerWidth,
      innerTop + (y1 / BreakoutEngine.fieldHeight) * innerHeight,
    );

    void fill(Rect rect, Color color) => canvas.drawRect(
      rect,
      Paint()
        ..isAntiAlias = false
        ..color = color,
    );

    /// A bevelled block: [rect] with its corners cut by [cutPx]
    /// whole pixels, a light top strip and a dark bottom strip, so
    /// bricks and the paddle read as moulded tiles, not squares.
    void beveled(Rect rect, Color base, {int cutPx = 1}) {
      final cut = cutPx * grid.pixel;
      // Stacked virtual-pixel rows, so the bevel steps in whole
      // pixels instead of gliding along a diagonal.
      final rowsPx = (rect.height / grid.pixel).round();
      final cutRows = cutPx.clamp(1, rowsPx ~/ 2);
      for (var r = 0; r < rowsPx; r++) {
        final double inset = r < cutRows
            ? (cutRows - r) * grid.pixel
            : r >= rowsPx - cutRows
            ? (r - (rowsPx - cutRows) + 1) * grid.pixel
            : 0;
        fill(
          Rect.fromLTRB(
            rect.left + inset,
            rect.top + r * grid.pixel,
            rect.right - inset,
            math.min(rect.top + (r + 1) * grid.pixel, rect.bottom),
          ),
          base,
        );
      }
      fill(
        Rect.fromLTRB(
          rect.left + cut,
          rect.top,
          rect.right - cut,
          rect.top + grid.pixel,
        ),
        const Color(0xFFFFFFFF).withValues(alpha: 0.20),
      );
      fill(
        Rect.fromLTRB(
          rect.left + cut,
          rect.bottom - grid.pixel,
          rect.right - cut,
          rect.bottom,
        ),
        const Color(0xFF000000).withValues(alpha: 0.20),
      );
    }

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

    // Bricks, shaded by row in mirrored bands (dark edges, light
    // center rows) so a dozen rows circle through the shades.
    final rowColors = [darker, dark, mid, dark, darker, dark, mid, dark];
    for (var row = 0; row < BreakoutEngine.brickRows; row++) {
      final color = rowColors[row % rowColors.length];
      for (var col = 0; col < BreakoutEngine.brickCols; col++) {
        if (!engine.brickAt(col, row)) continue;
        beveled(
          spanDp(
            BreakoutEngine.brickLeft(col),
            BreakoutEngine.brickLeft(col) + BreakoutEngine.brickWidth,
            BreakoutEngine.brickTopOf(row),
            BreakoutEngine.brickTopOf(row) + BreakoutEngine.brickHeight,
          ),
          color,
        );
      }
    }

    // Paddle, with deeper corner cuts so its ends curve away.
    final halfPaddle = engine.effectivePaddleWidth / 2;
    beveled(
      spanDp(
        engine.paddleX - halfPaddle,
        engine.paddleX + halfPaddle,
        BreakoutEngine.paddleY,
        BreakoutEngine.paddleY + BreakoutEngine.paddleHeight,
      ),
      darker,
      cutPx: 2,
    );

    // Ball: a fixed pixel diameter wherever it travels.
    final diameterPx =
        ((BreakoutEngine.ballRadius * 2 / BreakoutEngine.fieldWidth) *
                innerCols)
            .round()
            .clamp(4, 9);
    final radiusPx = math.max(2, diameterPx ~/ 2);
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
