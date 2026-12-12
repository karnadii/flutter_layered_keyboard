import 'package:material_ui/material_ui.dart';

import 'play_frame.dart';
import 'tetris_engine.dart';

/// Paints a [TetrisEngine] board as LCD pixels on the shared grid.
class TetrisPainter extends CustomPainter {
  /// Creates a painter for [engine] as of [version].
  ///
  /// The version is copied in rather than read back from the mutable
  /// engine at repaint time, so [shouldRepaint] can tell frames apart.
  ///
  /// [fallProgress] (0..1) draws the falling piece gliding toward its
  /// next cell in whole-pixel steps, trailing ghost shadows above
  /// it, and [lockProgress] (0..1) flashes a grounded piece as its
  /// lock delay runs out.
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
    final grid = PixelGrid(size);
    grid.drawBorder(canvas, darker);

    void fill(Rect rect, Color color) => canvas.drawRect(
      rect,
      Paint()
        ..isAntiAlias = false
        ..color = color,
    );

    /// A cell rect at fractional [row], inset one pixel for the
    /// blocky gap between cells.
    Rect at(int col, double row) => grid.insetRect(
      grid.rect(
        grid.boundaryX(col, engine.cols),
        grid.boundaryY(row, engine.rows),
        grid.boundaryX(col + 1, engine.cols),
        grid.boundaryY(row + 1, engine.rows),
      ),
      1,
    );

    // Settled cells as pixel blocks, shaded by piece kind.
    for (var row = 0; row < engine.rows; row++) {
      for (var col = 0; col < engine.cols; col++) {
        final piece = engine.cellAt(col, row);
        if (piece == null) continue;
        fill(at(col, row.toDouble()), _settledColor(piece));
      }
    }

    if (!engine.isGameOver) {
      // The ghost: a one-pixel outline where the piece would land.
      final ghostPaint = Paint()
        ..isAntiAlias = false
        ..color = darker.withValues(alpha: 0.55);
      for (final cellPos in engine.cells) {
        final ghostRow = cellPos.y + (engine.ghostY - engine.y);
        if (ghostRow == cellPos.y) continue;
        final outer = at(cellPos.x, ghostRow.toDouble());
        canvas.drawRect(
          Rect.fromLTRB(
            outer.left,
            outer.top,
            outer.right,
            outer.top + grid.pixel,
          ),
          ghostPaint,
        );
        canvas.drawRect(
          Rect.fromLTRB(
            outer.left,
            outer.bottom - grid.pixel,
            outer.right,
            outer.bottom,
          ),
          ghostPaint,
        );
        canvas.drawRect(
          Rect.fromLTRB(
            outer.left,
            outer.top,
            outer.left + grid.pixel,
            outer.bottom,
          ),
          ghostPaint,
        );
        canvas.drawRect(
          Rect.fromLTRB(
            outer.right - grid.pixel,
            outer.top,
            outer.right,
            outer.bottom,
          ),
          ghostPaint,
        );
      }

      final glide = fallProgress.clamp(0.0, 1.0);

      // The falling piece drags two fading shadows above it, the
      // lag of a panel still clearing the cells it just left.
      for (final (offset, alpha) in [(1.0, 0.13), (0.5, 0.24)]) {
        if (glide == 0) break;
        for (final cellPos in engine.cells) {
          final row = cellPos.y + glide - offset;
          if (row < 0) continue;
          fill(at(cellPos.x, row), darker.withValues(alpha: alpha));
        }
      }

      // The falling piece itself, flashing as its lock delay expires.
      final flashing = lockProgress > 0 && (lockProgress * 6).floor().isOdd;
      final fallingColor = flashing ? mid : darker;
      for (final cellPos in engine.cells) {
        final row = cellPos.y + glide;
        if (row < 0) continue;
        fill(at(cellPos.x, row), fallingColor);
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
