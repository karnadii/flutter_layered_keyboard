import 'package:material_ui/material_ui.dart'
    show Canvas, Color, Paint, Rect, Size;

/// The shared inset of every game's field border inside the play area.
///
/// All three painters frame their fields at this inset, so the border
/// sits at the same place whichever cartridge is inserted.
const double playFrameInset = 6;

/// How many virtual pixels the LCD is wide: the DMG's 160 columns.
const int lcdPixelColumns = 160;

/// The LCD's pixel grid over a play area of [size].
///
/// The screen is decided as [lcdPixelColumns] by [rows] virtual
/// pixels, each a square of [pixel] logical pixels on the device.
/// Painters draw only on whole-pixel boundaries with antialiasing
/// off, so shapes land as chunky blocks and glide in whole-pixel
/// steps instead of smearing smoothly — the low-resolution panel
/// the pixel font was drawn for.
class PixelGrid {
  /// Creates the grid for a play area of [size].
  const PixelGrid(this.size);

  /// The play area being pixelated.
  final Size size;

  /// The virtual columns across the play area.
  int get columns => lcdPixelColumns;

  /// The size of one virtual pixel, in logical pixels.
  double get pixel => size.width / columns;

  /// The virtual rows down the play area.
  int get rows => (size.height / pixel).round();

  /// The play-frame inset in whole pixels.
  int get insetPx => (playFrameInset / pixel).round();

  /// The first inner pixel column, inside the border.
  int get innerX0 => insetPx;

  /// The inner pixel column just past the right edge.
  int get innerX1 => columns - insetPx;

  /// The first inner pixel row, inside the border.
  int get innerY0 => insetPx;

  /// The inner pixel row just past the bottom edge.
  int get innerY1 => rows - insetPx;

  /// The logical x of pixel column [px].
  double x(int px) => px * pixel;

  /// The logical y of pixel row [py].
  double y(int py) => py * pixel;

  /// The rect from pixel ([x0], [y0]) to ([x1], [y1]), exclusive.
  Rect rect(int x0, int y0, int x1, int y1) =>
      Rect.fromLTRB(x(x0), y(y0), x(x1), y(y1));

  /// The pixel column where cell [index] of [cells] starts across
  /// the inner width, distributing whole pixels as evenly as they
  /// fall so the field still fills the frame exactly.
  int boundaryX(num index, int cells) =>
      innerX0 + (((innerX1 - innerX0) * index) / cells).round();

  /// The pixel row where cell [index] of [cells] starts down the
  /// inner height; [index] may be fractional for gliding pieces.
  int boundaryY(num index, int cells) =>
      innerY0 + (((innerY1 - innerY0) * index) / cells).round();

  /// The rect of cell ([col], [row]) of a [cols] by [rows] field.
  Rect cellRect(int col, int row, int cols, int rows) => rect(
    boundaryX(col, cols),
    boundaryY(row, rows),
    boundaryX(col + 1, cols),
    boundaryY(row + 1, rows),
  );

  /// [rect] shrunk by [px] whole pixels on every side.
  Rect insetRect(Rect rect, int px) => Rect.fromLTRB(
    rect.left + px * pixel,
    rect.top + px * pixel,
    rect.right - px * pixel,
    rect.bottom - px * pixel,
  );

  /// Draws the one-pixel field border shared by every game: a ring
  /// one virtual pixel thick just outside the inner field.
  void drawBorder(Canvas canvas, Color color) {
    final paint = Paint()
      ..isAntiAlias = false
      ..color = color;
    final x0 = innerX0 - 1;
    final y0 = innerY0 - 1;
    final x1 = innerX1 + 1;
    final y1 = innerY1 + 1;
    canvas.drawRect(rect(x0, y0, x1, y0 + 1), paint);
    canvas.drawRect(rect(x0, y1 - 1, x1, y1), paint);
    canvas.drawRect(rect(x0, y0 + 1, x0 + 1, y1 - 1), paint);
    canvas.drawRect(rect(x1 - 1, y0 + 1, x1, y1 - 1), paint);
  }
}
