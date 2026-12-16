import 'dart:math' show max, min;

import 'package:flutter/widgets.dart';

import '../models/key_alternate.dart';

/// Utility to calculate geometry for keyboard popups.
///
/// Handles calculating sizes, row/column layout, and screen-relative
/// positioning for press and alternate key popups. The grid auto-arranges based
/// on screen dimensions, available space, and item count for optimal UX.
///
/// The pivot item (default index `0` or [pivotIndex]) is placed directly above
/// the pressed key whenever possible, with the popup clamped to screen bounds.
/// The remaining alternates populate outwards from the pivot.
class PopupGeometry {
  /// Creates a [PopupGeometry] for the given key and screen constraints.
  PopupGeometry({
    required this.keySize,
    required this.keyGlobalOffset,
    required this.screenWidth,
    required this.screenHeight,
    required this.itemCount,
    this.scaleFactor = 1.0,
    this.pivotIndex = 0,
    this.topInset = 0.0,
    this.gapAboveKey = defaultGap,
    this.orientation = AlternatePopupOrientation.horizontal,
    this.itemScale = defaultItemScale,
    this.minItemSize = defaultMinItemSize,
    this.padding = defaultPadding,
    this.screenMargin = defaultScreenMargin,
  });

  /// Gap between the key and the popup, before scaling.
  final double gapAboveKey;

  /// The size of the key that triggered the popup.
  final Size keySize;

  /// The offset of the key's top-left corner relative to the popup host.
  final Offset keyGlobalOffset;

  /// The width of the popup host space, used for clamping.
  final double screenWidth;

  /// The height of the popup host space, used for vertical bounds.
  final double screenHeight;

  /// The number of alternate items to display.
  final int itemCount;

  /// Scale factor from the keyboard for responsive sizing.
  final double scaleFactor;

  /// The index of the alternate that should be placed directly above the key.
  final int pivotIndex;

  /// The top safe-area inset of the popup's coordinate space.
  final double topInset;

  /// Whether items form a row grid or a single column.
  final AlternatePopupOrientation orientation;

  /// Whether items are arranged in one column.
  bool get isVertical => orientation == AlternatePopupOrientation.vertical;

  /// How large a popup item is, as a share of its key's height,
  /// before clamping to the space around the key.
  final double itemScale;

  /// The smallest popup item, before scaling.
  final double minItemSize;

  /// Padding inside the popup around its items, before scaling.
  final double padding;

  /// Margin kept between the popup and the screen edges, unscaled.
  final double screenMargin;

  /// Screen margin when the theme sets none.
  static const double defaultScreenMargin = 8.0;

  /// Gap between a key and its popup when the theme sets none.
  static const double defaultGap = 6.0;

  /// Item scale when the theme sets none.
  static const double defaultItemScale = 1.1;

  /// Minimum tappable item size when the theme sets none (40 px
  /// touch target floor).
  static const double defaultMinItemSize = 40.0;

  /// Popup padding when the theme sets none.
  static const double defaultPadding = 10.0;

  _Layout? _cachedLayout;
  List<int>? _cachedItemOrder;

  /// Padding inside the popup around the items.
  double get popupPadding => padding * scaleFactor;

  /// The corner radius that follows the round highlight of a corner item.
  ///
  /// It is half the height of a popup with one row, so a single item sits in a
  /// true circle and a row of them in a pill.
  double get cornerRadius => itemSize / 2 + popupPadding;

  /// The bounds of the popup, relative to the popup host.
  Rect get popupRect =>
      Rect.fromLTWH(leftPosition, topPosition, popupWidth, popupHeight);

  /// The part of [popupRect] around item [index] alone, padding included.
  ///
  /// A popup grows out of it, as if the press preview stretched to make room
  /// for the other items.
  Rect rectAround(int index) {
    final cell = itemOrder.indexOf(index);
    if (cell < 0 || itemsPerRow == 0) return popupRect;
    final extent = itemSize + popupPadding * 2;
    return Rect.fromLTWH(
      leftPosition + (cell % itemsPerRow) * itemSize,
      topPosition + (cell ~/ itemsPerRow) * itemSize,
      extent,
      extent,
    );
  }

  double get _preferredItemSize => keySize.height * itemScale;

  double get _availableWidth => screenWidth - 2 * screenMargin;

  double get _spaceAboveKey =>
      keyGlobalOffset.dy - gapAboveKey * scaleFactor - screenMargin - topInset;

  double get _spaceBelowKey =>
      screenHeight -
      (keyGlobalOffset.dy + keySize.height) -
      gapAboveKey * scaleFactor -
      screenMargin;

  double get _availableHeight => _spaceAboveKey;

  _Layout get _layout => _cachedLayout ??= _computeLayout();

  _Layout _computeLayout() {
    if (itemCount <= 0) {
      return _Layout(rows: 0, cols: 0, itemSize: _preferredItemSize);
    }

    if (itemCount == 1) {
      return _Layout(rows: 1, cols: 1, itemSize: _preferredItemSize);
    }

    if (isVertical) return _computeVerticalLayout();

    final preferredSize = _preferredItemSize;

    // First try the preferred item size, adding rows as needed.
    for (var rows = 1; rows <= itemCount && rows <= 6; rows++) {
      final cols = (itemCount / rows).ceil();
      final totalW = cols * preferredSize + 2 * popupPadding;
      final totalH = rows * preferredSize + 2 * popupPadding;

      if (totalW <= _availableWidth && totalH <= _availableHeight) {
        return _Layout(rows: rows, cols: cols, itemSize: preferredSize);
      }
    }

    // Otherwise pick the best layout and shrink the items.
    _Layout? best;
    var bestScore = double.infinity;

    for (var rows = 1; rows <= itemCount && rows <= 6; rows++) {
      final cols = (itemCount / rows).ceil();
      final maxItemW = (_availableWidth - 2 * popupPadding) / cols;
      final maxItemH = (_availableHeight - 2 * popupPadding) / rows;
      final itemSize = min(min(maxItemW, maxItemH), preferredSize);

      if (itemSize < minItemSize * scaleFactor) continue;

      final score = rows * 100.0 + (preferredSize - itemSize) * 10.0;
      if (score < bestScore) {
        bestScore = score;
        best = _Layout(rows: rows, cols: cols, itemSize: itemSize);
      }
    }

    if (best != null) return best;

    // As a last resort wrap at the smallest tappable size.
    final minSize = minItemSize * scaleFactor;
    final usableWidth = _availableWidth - 2 * popupPadding;
    final maxCols = usableWidth <= 0
        ? 1
        : ((usableWidth / minSize).floor().clamp(1, itemCount));
    final cols = maxCols.clamp(1, itemCount);
    final rows = (itemCount / cols).ceil().clamp(1, itemCount);
    return _Layout(rows: rows, cols: cols, itemSize: minSize);
  }

  _Layout _computeVerticalLayout() {
    final preferred = _preferredItemSize;
    final widest = _availableWidth - 2 * popupPadding;
    final tallest = max(_spaceAboveKey, _spaceBelowKey) - 2 * popupPadding;
    final fit = min(widest, tallest / itemCount);
    final comfortable = min(preferred, fit);
    final itemSize = comfortable >= minItemSize * scaleFactor
        ? comfortable
        // A column cannot wrap, so staying on screen wins over the touch
        // target floor.
        : max(1.0, fit);
    return _Layout(rows: itemCount, cols: 1, itemSize: itemSize);
  }

  /// The size of an individual item in the popup.
  double get itemSize => _layout.itemSize;

  /// The number of rows in the popup.
  int get rowCount => _layout.rows;

  /// The number of items per row (columns).
  int get itemsPerRow => _layout.cols;

  /// Total width of the popup.
  double get popupWidth => (itemSize * itemsPerRow) + (popupPadding * 2);

  /// Total height of the popup.
  double get popupHeight => (itemSize * rowCount) + (popupPadding * 2);

  /// Left position of the popup, attempting to center the ideal pivot column
  /// over the key and clamped to screen bounds.
  double get leftPosition {
    if (itemsPerRow == 0) return screenMargin;
    if (popupWidth >= screenWidth - screenMargin) return screenMargin;
    final upper = screenWidth - popupWidth - screenMargin;
    if (upper <= screenMargin) return screenMargin;
    final keyCenterX = keyGlobalOffset.dx + keySize.width / 2;

    final nx = keyCenterX / screenWidth;
    final stretchedNx = ((nx - 0.5) * 2.0 + 0.5).clamp(0.0, 1.0);

    final idealPivotCol = (stretchedNx * (itemsPerRow - 1)).round();

    final idealLeft =
        keyCenterX - popupPadding - idealPivotCol * itemSize - itemSize / 2;

    return idealLeft.clamp(screenMargin, upper);
  }

  /// The column index directly above the key center after positioning.
  int get pivotCol {
    if (itemCount <= 0 || itemsPerRow == 0) return 0;

    final keyCenterX = keyGlobalOffset.dx + keySize.width / 2;
    final pos = leftPosition;
    final col = ((keyCenterX - pos - popupPadding) / itemSize).floor();
    return col.clamp(0, itemsPerRow - 1);
  }

  /// Flattened display order of alternate indices populated outward from the
  /// pivot cell.
  List<int> get itemOrder => _cachedItemOrder ??= _computeItemOrder();

  List<int> _computeItemOrder() {
    if (itemCount <= 0) return const [];
    if (itemCount == 1) return const [0];
    if (isVertical) return _computeVerticalItemOrder();

    final rows = rowCount;
    final cols = itemsPerRow;
    final pivot = pivotCol;
    final totalCells = rows * cols;

    final grid = List.filled(totalCells, -1);

    final pivotR = rows - 1;
    final pivotC = pivot;

    final cells = <_Cell>[];
    for (var r = 0; r < rows; r++) {
      for (var c = 0; c < cols; c++) {
        cells.add(_Cell(r, c));
      }
    }

    cells.sort((a, b) {
      final dyA = pivotR - a.r;
      final dyB = pivotR - b.r;
      if (dyA != dyB) return dyA.compareTo(dyB);

      final dxA = (a.c - pivotC).abs();
      final dxB = (b.c - pivotC).abs();
      if (dxA != dxB) return dxA.compareTo(dxB);

      if (a.c > pivotC && b.c < pivotC) return -1;
      if (a.c < pivotC && b.c > pivotC) return 1;

      return 0;
    });

    final validPivotIndex = pivotIndex.clamp(0, itemCount - 1);
    final remainingIndices = List.generate(itemCount, (i) => i)
      ..remove(validPivotIndex);

    grid[cells[0].r * cols + cells[0].c] = validPivotIndex;

    for (var i = 1; i < cells.length; i++) {
      if (i - 1 < remainingIndices.length) {
        grid[cells[i].r * cols + cells[i].c] = remainingIndices[i - 1];
      }
    }

    return grid;
  }

  List<int> _computeVerticalItemOrder() {
    final pivot = pivotIndex.clamp(0, itemCount - 1);
    final nearestFirst = <int>[
      pivot,
      for (var i = 0; i < itemCount; i++)
        if (i != pivot) i,
    ];
    // Rows run top to bottom. Opening below puts the nearest choice in the
    // first row; opening above puts it in the last one.
    return _opensBelow ? nearestFirst : nearestFirst.reversed.toList();
  }

  /// Whether a vertical popup opens below its key.
  ///
  /// Matches [topPosition]: a vertical popup opens above when it fits there,
  /// otherwise below when it fits below or below is roomier than above.
  bool get _opensBelow =>
      isVertical &&
      popupHeight > _spaceAboveKey &&
      (popupHeight <= _spaceBelowKey || _spaceBelowKey > _spaceAboveKey);

  /// Top position of the popup above the key, clamped to stay below [topInset].
  ///
  /// A vertical popup opens above the key and grows upward. When it does not
  /// fit there, it opens below instead, and when neither side has room it takes
  /// the roomier one, clamped inside the host.
  double get topPosition {
    final gap = gapAboveKey * scaleFactor;
    final minTop = max(screenMargin, topInset + screenMargin);
    if (isVertical) {
      final maxTop = max(minTop, screenHeight - popupHeight - screenMargin);
      final target = _opensBelow
          ? keyGlobalOffset.dy + keySize.height + gap
          : keyGlobalOffset.dy - popupHeight - gap;
      return target.clamp(minTop, maxTop);
    }
    final top = keyGlobalOffset.dy - popupHeight - gap;
    return top < minTop ? minTop : top;
  }

  /// Calculates which alternate item index is highlighted for a pointer
  /// [localPosition] relative to the triggering key's top-left corner.
  ///
  /// [current] is the item highlighted so far, or -1. It stays highlighted
  /// until the pointer is clearly inside another item, so a finger resting on
  /// the line between two items does not flicker between them.
  int computeHighlightedIndex(Offset localPosition, {int current = -1}) {
    if (itemCount == 0) return -1;

    final double finalPopupLeft = leftPosition - keyGlobalOffset.dx;
    final double finalPopupTop = topPosition - keyGlobalOffset.dy;

    final adjustedX = localPosition.dx - finalPopupLeft;
    final adjustedY = localPosition.dy - finalPopupTop;

    // Far enough sideways or above to mean "none of these". Below, the finger
    // may still be anywhere on the key it pressed, or just past it.
    final belowKey = keySize.height - finalPopupTop + 24 * scaleFactor;
    if (adjustedX < -itemSize ||
        adjustedX > popupWidth + itemSize ||
        adjustedY < -40 * scaleFactor ||
        adjustedY > max(popupHeight + 60 * scaleFactor, belowKey)) {
      return -1;
    }

    // The position in cells, held inside the grid.
    final x = ((adjustedX - popupPadding) / itemSize).clamp(
      0.0,
      itemsPerRow.toDouble(),
    );
    final y = ((adjustedY - popupPadding) / itemSize).clamp(
      0.0,
      rowCount.toDouble(),
    );
    final order = itemOrder;

    final currentCell = current < 0 ? -1 : order.indexOf(current);
    if (currentCell >= 0 &&
        _distanceToCell(x, y, currentCell) <= _highlightSlack) {
      return current;
    }

    var nearest = -1;
    var best = double.infinity;
    for (var cell = 0; cell < order.length; cell++) {
      final distance = _distanceToCell(x, y, cell);
      // A position on a shared edge belongs to the later cell.
      if (distance <= best) {
        best = distance;
        nearest = order[cell];
      }
    }
    return nearest;
  }

  /// How far the pointer may leave the highlighted item, in cells, before
  /// another one takes over.
  static const double _highlightSlack = 0.15;

  /// How far ([x], [y]), in cells, is from [cell] along its worse axis.
  double _distanceToCell(double x, double y, int cell) {
    final column = cell % itemsPerRow;
    final row = cell ~/ itemsPerRow;
    final dx = max(max(column - x, x - column - 1), 0.0);
    final dy = max(max(row - y, y - row - 1), 0.0);
    return max(dx, dy);
  }
}

class _Layout {
  const _Layout({
    required this.rows,
    required this.cols,
    required this.itemSize,
  });

  final int rows;
  final int cols;
  final double itemSize;
}

class _Cell {
  const _Cell(this.r, this.c);
  final int r;
  final int c;
}
