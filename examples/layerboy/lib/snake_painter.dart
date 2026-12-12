import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'play_frame.dart';
import 'snake_engine.dart';

/// Paints a [SnakeEngine] board as squares on the LCD.
class SnakePainter extends CustomPainter {
  /// Creates a painter for [engine] as of [tickCount].
  ///
  /// The tick is copied into the painter rather than read back from the
  /// engine in [shouldRepaint]: the engine is one mutable object shared
  /// by the old and new painters, so comparing through it would always
  /// read equal and the board would never repaint.
  const SnakePainter(
    this.engine, {
    required this.tickCount,
    required this.dark,
    required this.darker,
  });

  /// The game to draw.
  final SnakeEngine engine;

  /// The engine's tick when this painter was created.
  final int tickCount;

  /// The snake's body color.
  final Color dark;

  /// The head, food and border color.
  final Color darker;

  @override
  void paint(Canvas canvas, Size size) {
    // The board fills the shared play frame exactly, in both axes.
    final innerWidth = size.width - playFrameInset * 2;
    final innerHeight = size.height - playFrameInset * 2;
    final cellW = innerWidth / engine.cols;
    final cellH = innerHeight / engine.rows;
    final cell = math.min(cellW, cellH);
    final origin = const Offset(playFrameInset, playFrameInset);

    Rect cellRect(SnakeCell c) => Rect.fromLTWH(
      origin.dx + c.x * cellW,
      origin.dy + c.y * cellH,
      cellW,
      cellH,
    );

    final border = Rect.fromLTWH(
      playFrameInset - 1,
      playFrameInset - 1,
      innerWidth + 2,
      innerHeight + 2,
    );
    canvas.drawRect(
      border,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = darker,
    );

    final bodyPaint = Paint()..color = dark;
    final radius = Radius.circular(cell * 0.22);
    for (final segment in engine.body) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(cellRect(segment).deflate(cell * 0.1), radius),
        bodyPaint,
      );
    }
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        cellRect(engine.head).deflate(cell * 0.04),
        radius,
      ),
      Paint()..color = darker,
    );

    // The food blinks on alternate ticks, like the real thing blinking
    // between frames.
    final foodRect = cellRect(engine.food).deflate(cell * 0.2);
    if (engine.tickCount.isEven) {
      canvas.drawOval(foodRect, Paint()..color = darker);
    } else {
      canvas.drawOval(
        foodRect,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = cell * 0.14
          ..color = darker,
      );
    }
  }

  @override
  bool shouldRepaint(SnakePainter oldDelegate) =>
      oldDelegate.engine != engine ||
      oldDelegate.tickCount != tickCount ||
      oldDelegate.dark != dark ||
      oldDelegate.darker != darker;
}
