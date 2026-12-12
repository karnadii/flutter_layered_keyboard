import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'breakout_engine.dart';
import 'play_frame.dart';

/// Paints a [BreakoutEngine] field as LCD shapes.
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

  /// A mid LCD shade, for the paddle and some bricks.
  final Color mid;

  /// The ball and border color.
  final Color darker;

  /// A dark LCD shade, for bricks.
  final Color dark;

  @override
  void paint(Canvas canvas, Size size) {
    // The field fills the shared play frame exactly, in both axes.
    final innerWidth = size.width - playFrameInset * 2;
    final innerHeight = size.height - playFrameInset * 2;
    final scaleX = innerWidth / BreakoutEngine.fieldWidth;
    final scaleY = innerHeight / BreakoutEngine.fieldHeight;
    final scale = math.min(scaleX, scaleY);
    const origin = Offset(playFrameInset, playFrameInset);

    Offset toPx(double x, double y) =>
        Offset(origin.dx + x * scaleX, origin.dy + y * scaleY);

    // The full field border; crossing the bottom line loses the ball.
    final wallPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = darker;
    final topLeft = toPx(0, 0);
    final bottomLeft = toPx(0, BreakoutEngine.fieldHeight);
    final topRight = toPx(BreakoutEngine.fieldWidth, 0);
    final bottomRight = toPx(
      BreakoutEngine.fieldWidth,
      BreakoutEngine.fieldHeight,
    );
    canvas.drawLine(topLeft, bottomLeft, wallPaint);
    canvas.drawLine(topLeft, topRight, wallPaint);
    canvas.drawLine(topRight, bottomRight, wallPaint);
    canvas.drawLine(bottomLeft, bottomRight, wallPaint);

    // Bricks, shaded by row in the four LCD greens.
    final rowColors = [darker, dark, mid, dark, darker];
    final radius = Radius.elliptical(2 * scaleX, 2 * scaleY);
    for (var row = 0; row < BreakoutEngine.brickRows; row++) {
      final paint = Paint()..color = rowColors[row];
      for (var col = 0; col < BreakoutEngine.brickCols; col++) {
        if (!engine.brickAt(col, row)) continue;
        final rect = Rect.fromLTWH(
          origin.dx + BreakoutEngine.brickLeft(col) * scaleX,
          origin.dy + BreakoutEngine.brickTopOf(row) * scaleY,
          BreakoutEngine.brickWidth * scaleX,
          BreakoutEngine.brickHeight * scaleY,
        ).deflate(0.6 * scale);
        canvas.drawRRect(RRect.fromRectAndRadius(rect, radius), paint);
      }
    }

    // Paddle.
    final paddleRect = Rect.fromLTWH(
      origin.dx + (engine.paddleX - engine.effectivePaddleWidth / 2) * scaleX,
      origin.dy + BreakoutEngine.paddleY * scaleY,
      engine.effectivePaddleWidth * scaleX,
      BreakoutEngine.paddleHeight * scaleY,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(paddleRect, radius),
      Paint()..color = darker,
    );

    // The ball's trail: a fading echo of its last few positions.
    final trail = engine.trail;
    for (var i = 0; i < trail.length; i++) {
      final point = trail[i];
      final fade = (i + 1) / (trail.length + 1);
      canvas.drawOval(
        Rect.fromCenter(
          center: toPx(point.x, point.y),
          width: BreakoutEngine.ballRadius * 2 * scaleX * (0.55 + 0.4 * fade),
          height: BreakoutEngine.ballRadius * 2 * scaleY * (0.55 + 0.4 * fade),
        ),
        Paint()..color = darker.withValues(alpha: 0.3 * fade),
      );
    }

    // Ball.
    canvas.drawOval(
      Rect.fromCenter(
        center: toPx(engine.ballX, engine.ballY),
        width: BreakoutEngine.ballRadius * 2 * scaleX,
        height: BreakoutEngine.ballRadius * 2 * scaleY,
      ),
      Paint()..color = darker,
    );
  }

  @override
  bool shouldRepaint(BreakoutPainter oldDelegate) =>
      oldDelegate.engine != engine ||
      oldDelegate.frame != frame ||
      oldDelegate.dark != dark ||
      oldDelegate.darker != darker ||
      oldDelegate.mid != mid;
}
