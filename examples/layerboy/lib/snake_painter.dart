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
  ///
  /// [progress] is how far the snake has travelled from its previous
  /// cells toward its current ones, 0..1, so motion glides between
  /// ticks. [light] is the paper color for the head's eyes; when it is
  /// null the head is painted plain.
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
    // The board fills the shared play frame exactly, in both axes.
    final innerWidth = size.width - playFrameInset * 2;
    final innerHeight = size.height - playFrameInset * 2;
    final cellW = innerWidth / engine.cols;
    final cellH = innerHeight / engine.rows;
    final cell = math.min(cellW, cellH);
    final origin = const Offset(playFrameInset, playFrameInset);
    final t = progress.clamp(0.0, 1.0);

    // Each segment's drawn position, gliding from the cell it came
    // from. When the snake grows, the new tail segment stays where the
    // old tail was, so it appears to grow out of it.
    final previous = engine.previousBody;
    ({double x, double y}) drawn(int i) {
      final current = engine.body[i];
      if (previous.isEmpty) {
        return (x: current.x.toDouble(), y: current.y.toDouble());
      }
      final from = previous[math.min(i, previous.length - 1)];
      return (
        x: from.x + (current.x - from.x) * t,
        y: from.y + (current.y - from.y) * t,
      );
    }

    Rect cellRect(({double x, double y}) c) => Rect.fromLTWH(
      origin.dx + c.x * cellW,
      origin.dy + c.y * cellH,
      cellW,
      cellH,
    );

    Rect at(int i) => cellRect(drawn(i));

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
    final radius = Radius.elliptical(cellW * 0.22, cellH * 0.22);
    for (var i = engine.body.length - 1; i >= 1; i--) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(at(i).deflate(cell * 0.1), radius),
        bodyPaint,
      );
    }

    final headPos = drawn(0);
    final headRect = at(0).deflate(cell * 0.04);
    canvas.drawRRect(
      RRect.fromRectAndRadius(headRect, radius),
      Paint()..color = darker,
    );

    // Two paper eyes on the head, toward the way it travels.
    final eyeColor = light;
    if (eyeColor != null) {
      final center = Offset(
        origin.dx + (headPos.x + 0.5) * cellW,
        origin.dy + (headPos.y + 0.5) * cellH,
      );
      final dir = engine.direction;
      final forward = Offset(dir.dx * cellW * 0.16, dir.dy * cellH * 0.16);
      final side = Offset(-dir.dy * cellW * 0.17, dir.dx * cellH * 0.17);
      final eyePaint = Paint()..color = eyeColor;
      final eyeRadius = cell * 0.075;
      canvas.drawCircle(center + forward + side, eyeRadius, eyePaint);
      canvas.drawCircle(center + forward - side, eyeRadius, eyePaint);
    }

    // The food pulses gently as the snake approaches it: it swells a
    // little over each tick, then settles when the tick lands.
    final foodPulse = 0.24 - 0.05 * t;
    final foodRect = Rect.fromLTWH(
      origin.dx + engine.food.x * cellW,
      origin.dy + engine.food.y * cellH,
      cellW,
      cellH,
    ).deflate(cell * foodPulse);
    canvas.drawOval(foodRect, Paint()..color = darker);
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
