import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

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
    final cell = math.min(size.width / engine.cols, size.height / engine.rows);
    final origin = Offset(
      (size.width - cell * engine.cols) / 2,
      (size.height - cell * engine.rows) / 2,
    );

    Rect cellRect(SnakeCell c) => Rect.fromLTWH(
      origin.dx + c.x * cell,
      origin.dy + c.y * cell,
      cell,
      cell,
    );

    final border = Rect.fromLTWH(
      origin.dx - 1.5,
      origin.dy - 1.5,
      cell * engine.cols + 3,
      cell * engine.rows + 3,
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
    final foodCenter = cellRect(engine.food).center;
    if (engine.tickCount.isEven) {
      canvas.drawCircle(foodCenter, cell * 0.3, Paint()..color = darker);
    } else {
      canvas.drawCircle(
        foodCenter,
        cell * 0.3,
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
