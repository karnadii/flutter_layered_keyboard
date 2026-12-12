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
  /// next cell in whole-pixel steps, and [lockProgress] (0..1)
  /// flashes a grounded piece as its lock delay runs out.
  const TetrisPainter(
    this.engine, {
    required this.version,
    required this.dark,
    required this.darker,
    required this.mid,
    this.fallProgress = 0,
    this.lockProgress = 0,
    this.light,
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

  /// The paper color block centers are lightened toward, or null to
  /// lighten toward [mid] instead.
  final Color? light;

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

    /// The block outline: [outer] with its four corners cut by one
    /// pixel, so cells read as bevelled blocks, not plain squares.
    Path cutPath(Rect outer) {
      final cut = grid.pixel;
      return Path()
        ..moveTo(outer.left + cut, outer.top)
        ..lineTo(outer.right - cut, outer.top)
        ..lineTo(outer.right, outer.top + cut)
        ..lineTo(outer.right, outer.bottom - cut)
        ..lineTo(outer.right - cut, outer.bottom)
        ..lineTo(outer.left + cut, outer.bottom)
        ..lineTo(outer.left, outer.bottom - cut)
        ..lineTo(outer.left, outer.top + cut)
        ..close();
    }

    /// A bevelled block: cut corners, a light top-left edge, a dark
    /// bottom-right edge and a lighter center panel.
    void block(Rect outer, Color base) {
      canvas.drawPath(
        cutPath(outer),
        Paint()
          ..isAntiAlias = false
          ..color = base,
      );
      final highlight = base == darker
          ? dark
          : base == dark
          ? mid
          : (light ?? mid);
      final shadow = base == mid ? dark : darker;
      final cut = grid.pixel;
      fill(
        Rect.fromLTRB(
          outer.left + cut,
          outer.top,
          outer.right - cut,
          outer.top + cut,
        ),
        highlight,
      );
      fill(
        Rect.fromLTRB(
          outer.left,
          outer.top + cut,
          outer.left + cut,
          outer.bottom - cut,
        ),
        highlight,
      );
      fill(
        Rect.fromLTRB(
          outer.left + cut,
          outer.bottom - cut,
          outer.right - cut,
          outer.bottom,
        ),
        shadow,
      );
      fill(
        Rect.fromLTRB(
          outer.right - cut,
          outer.top + cut,
          outer.right,
          outer.bottom - cut,
        ),
        shadow,
      );
      if (outer.width > grid.pixel * 5) {
        fill(
          grid.insetRect(outer, 2),
          Color.lerp(base, light ?? mid, 0.35) ?? base,
        );
      }
    }

    // Settled cells as bevelled blocks, shaded by piece kind.
    for (var row = 0; row < engine.rows; row++) {
      for (var col = 0; col < engine.cols; col++) {
        final piece = engine.cellAt(col, row);
        if (piece == null) continue;
        block(at(col, row.toDouble()), _settledColor(piece));
      }
    }

    if (!engine.isGameOver) {
      // The ghost: a one-pixel bevelled outline where the piece
      // would land.
      final ghostPaint = Paint()
        ..isAntiAlias = false
        ..color = darker.withValues(alpha: 0.55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = grid.pixel;
      for (final cellPos in engine.cells) {
        final ghostRow = cellPos.y + (engine.ghostY - engine.y);
        if (ghostRow == cellPos.y) continue;
        final outer = at(cellPos.x, ghostRow.toDouble());
        canvas.drawPath(cutPath(outer), ghostPaint);
      }

      final glide = fallProgress.clamp(0.0, 1.0);

      // The falling piece itself, flashing as its lock delay expires.
      final flashing = lockProgress > 0 && (lockProgress * 6).floor().isOdd;
      final fallingColor = flashing ? mid : darker;
      for (final cellPos in engine.cells) {
        final row = cellPos.y + glide;
        if (row < 0) continue;
        block(at(cellPos.x, row), fallingColor);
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
      oldDelegate.mid != mid ||
      oldDelegate.light != light;
}
