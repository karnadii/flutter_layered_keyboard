import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'game2048_engine.dart';
import 'play_frame.dart';

/// Paints a [Game2048Engine] board as pixel-rounded tiles on the
/// shared grid, the square board centered in the shared frame.
class Game2048Painter extends CustomPainter {
  /// Creates a painter for [engine] as of [version].
  const Game2048Painter(
    this.engine, {
    required this.version,
    required this.dark,
    required this.darker,
    required this.mid,
    required this.light,
  });

  /// The game to draw.
  final Game2048Engine engine;

  /// The engine version when this painter was created.
  final int version;

  /// A dark LCD shade, for 4 tiles.
  final Color dark;

  /// The darkest shade, for 8+ tiles, borders and low-tile text.
  final Color darker;

  /// A mid LCD shade, for 2 tiles and empty cells.
  final Color mid;

  /// The paper color, for text on dark tiles.
  final Color light;

  @override
  void paint(Canvas canvas, Size size) {
    final grid = PixelGrid(size);
    grid.drawBorder(canvas, darker);

    final innerWidth = (grid.innerX1 - grid.innerX0) * grid.pixel;
    final innerHeight = (grid.innerY1 - grid.innerY0) * grid.pixel;
    final cell = math.min(innerWidth / engine.size, innerHeight / engine.size);
    final boardX = grid.x(grid.innerX0) + (innerWidth - cell * engine.size) / 2;
    final boardY =
        grid.y(grid.innerY0) + (innerHeight - cell * engine.size) / 2;

    void fill(Rect rect, Color color) => canvas.drawRect(
      rect,
      Paint()
        ..isAntiAlias = false
        ..color = color,
    );

    /// A pixel-rounded square: stacked virtual-pixel rows whose
    /// corner insets step down, never a smooth arc.
    void pixelRoundedRect(Rect rect, Color color) {
      final px = grid.pixel;
      final rowsPx = (rect.height / px).round();
      final colsPx = (rect.width / px).round();
      final cut = (math.min(rowsPx, colsPx) * 0.22).round().clamp(
        1,
        math.min(rowsPx, colsPx) ~/ 2,
      );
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

    for (var row = 0; row < engine.size; row++) {
      for (var col = 0; col < engine.size; col++) {
        final value = engine.at(col, row);
        final rect = Rect.fromLTWH(
          boardX + col * cell,
          boardY + row * cell,
          cell,
          cell,
        ).deflate(cell * 0.045);
        if (value == 0) {
          pixelRoundedRect(rect, mid.withValues(alpha: 0.28));
          continue;
        }
        final exponent = value.bitLength - 1;
        final tileColor = exponent <= 1
            ? mid
            : exponent == 2
            ? dark
            : darker;
        pixelRoundedRect(rect, tileColor);

        final digits = value.toString().length;
        final fontSize =
            cell *
            switch (digits) {
              1 => 0.44,
              2 => 0.36,
              3 => 0.28,
              _ => 0.21,
            };
        final painter = TextPainter(
          text: TextSpan(
            text: '$value',
            style: TextStyle(
              fontFamily: 'PressStart2P',
              fontSize: fontSize,
              color: exponent <= 1 ? darker : light,
            ),
          ),
          textDirection: TextDirection.ltr,
          textAlign: TextAlign.center,
        )..layout(maxWidth: cell);
        painter.paint(
          canvas,
          Offset(
            boardX + col * cell + (cell - painter.width) / 2,
            boardY + row * cell + (cell - painter.height) / 2,
          ),
        );
      }
    }
  }

  @override
  bool shouldRepaint(Game2048Painter oldDelegate) =>
      oldDelegate.engine != engine ||
      oldDelegate.version != version ||
      oldDelegate.dark != dark ||
      oldDelegate.darker != darker ||
      oldDelegate.mid != mid ||
      oldDelegate.light != light;
}
