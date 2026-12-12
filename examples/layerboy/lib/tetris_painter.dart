import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'play_frame.dart';
import 'tetris_engine.dart';

/// Paints a [TetrisEngine] board as LCD blocks.
class TetrisPainter extends CustomPainter {
  /// Creates a painter for [engine] as of [version].
  ///
  /// The version is copied in rather than read back from the mutable
  /// engine at repaint time, so [shouldRepaint] can tell frames apart.
  ///
  /// [fallProgress] (0..1) draws the falling piece gliding toward its
  /// next cell, and [lockProgress] (0..1) flashes a grounded piece as
  /// its lock delay runs out.
  const TetrisPainter(
    this.engine, {
    required this.version,
    required this.dark,
    required this.darker,
    required this.mid,
    this.fallProgress = 0,
    this.lockProgress = 0,
  });

  /// The game to draw.
  final TetrisEngine engine;

  /// The engine version when this painter was created.
  final int version;

  /// How far the falling piece is toward its next cell, 0..1.
  final double fallProgress;

  /// How far through the lock delay the piece is, 0..1.
  final double lockProgress;

  /// A dark LCD shade, for some settled pieces.
  final Color dark;

  /// The falling piece, borders and ghost color.
  final Color darker;

  /// A mid LCD shade, for the other settled pieces.
  final Color mid;

  @override
  void paint(Canvas canvas, Size size) {
    // The well fills the shared play frame exactly, in both axes.
    final innerWidth = size.width - playFrameInset * 2;
    final innerHeight = size.height - playFrameInset * 2;
    final cellW = innerWidth / engine.cols;
    final cellH = innerHeight / engine.rows;
    final cell = math.min(cellW, cellH);
    const origin = Offset(playFrameInset, playFrameInset);
    final radius = Radius.elliptical(cellW * 0.18, cellH * 0.18);

    Rect cellRect(int col, double row) => Rect.fromLTWH(
      origin.dx + col * cellW,
      origin.dy + row * cellH,
      cellW,
      cellH,
    ).deflate(cell * 0.06);

    // The well border.
    canvas.drawRect(
      Rect.fromLTWH(
        playFrameInset - 1,
        playFrameInset - 1,
        innerWidth + 2,
        innerHeight + 2,
      ),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = darker,
    );

    // Settled cells, shaded by piece kind.
    for (var row = 0; row < engine.rows; row++) {
      for (var col = 0; col < engine.cols; col++) {
        final piece = engine.cellAt(col, row);
        if (piece == null) continue;
        canvas.drawRRect(
          RRect.fromRectAndRadius(cellRect(col, row.toDouble()), radius),
          Paint()..color = _settledColor(piece),
        );
      }
    }

    if (!engine.isGameOver) {
      // The ghost, where the falling piece would land.
      final ghostPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = cell * 0.12
        ..color = darker.withValues(alpha: 0.55);
      for (final cellPos in engine.cells) {
        final ghostRow = cellPos.y + (engine.ghostY - engine.y);
        if (ghostRow == cellPos.y) continue;
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            cellRect(cellPos.x, ghostRow.toDouble()),
            radius,
          ),
          ghostPaint,
        );
      }

      // The falling piece in the darkest shade, gliding down by
      // [fallProgress] and flashing as its lock delay expires.
      final flashing = lockProgress > 0 && (lockProgress * 6).floor().isOdd;
      final fallingPaint = Paint()..color = flashing ? mid : darker;
      final glide = fallProgress.clamp(0.0, 1.0);
      for (final cellPos in engine.cells) {
        final row = cellPos.y + glide;
        if (row < 0) continue;
        canvas.drawRRect(
          RRect.fromRectAndRadius(cellRect(cellPos.x, row), radius),
          fallingPaint,
        );
      }
    }
  }

  Color _settledColor(Tetromino piece) => switch (piece) {
    Tetromino.i || Tetromino.j => darker,
    Tetromino.o || Tetromino.s || Tetromino.l => mid,
    Tetromino.t || Tetromino.z => dark,
  };

  @override
  bool shouldRepaint(TetrisPainter oldDelegate) =>
      oldDelegate.engine != engine ||
      oldDelegate.version != version ||
      oldDelegate.fallProgress != fallProgress ||
      oldDelegate.lockProgress != lockProgress ||
      oldDelegate.dark != dark ||
      oldDelegate.darker != darker ||
      oldDelegate.mid != mid;
}
