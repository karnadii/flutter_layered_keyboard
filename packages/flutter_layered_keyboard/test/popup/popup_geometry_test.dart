import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_layered_keyboard/src/popup/popup_geometry.dart';

void main() {
  group('PopupGeometry', () {
    // Standard phone-like screen and key dimensions.
    const screenWidth = 400.0;
    const screenHeight = 800.0;
    const keySize = Size(36.0, 52.0);
    // Key at bottom-center of screen.
    const keyOffset = Offset(182.0, 700.0);
    const scaleFactor = 1.0;

    PopupGeometry makeGeometry({
      int itemCount = 5,
      Size size = keySize,
      Offset offset = keyOffset,
      double sWidth = screenWidth,
      double sHeight = screenHeight,
      double scale = scaleFactor,
      double topInset = 0.0,
    }) {
      return PopupGeometry(
        keySize: size,
        keyGlobalOffset: offset,
        screenWidth: sWidth,
        screenHeight: sHeight,
        itemCount: itemCount,
        scaleFactor: scale,
        topInset: topInset,
      );
    }

    group('grid layout', () {
      test('single item uses 1×1 grid', () {
        final g = makeGeometry(itemCount: 1);
        expect(g.rowCount, 1);
        expect(g.itemsPerRow, 1);
      });

      test('few items fit in single row', () {
        final g = makeGeometry(itemCount: 5);
        expect(g.rowCount, 1);
        expect(g.itemsPerRow, 5);
      });

      test('many items use multiple rows', () {
        final g = makeGeometry(itemCount: 12);
        expect(g.rowCount, greaterThan(1));
        expect(g.rowCount * g.itemsPerRow, greaterThanOrEqualTo(12));
      });

      test('items per row does not exceed screen width', () {
        final g = makeGeometry(itemCount: 20);
        expect(g.popupWidth, lessThanOrEqualTo(screenWidth - 2 * 8));
      });

      test('popup height does not exceed available space above key', () {
        final g = makeGeometry(itemCount: 20);
        final availableHeight = keyOffset.dy - 6.0 - 8.0;
        expect(g.popupHeight, lessThanOrEqualTo(availableHeight));
      });

      test('few items on wide screen use single row', () {
        final g = makeGeometry(itemCount: 8, sWidth: 1200.0);
        expect(g.rowCount, 1);
        expect(g.itemsPerRow, 8);
      });

      test('zero items produces zero grid', () {
        final g = makeGeometry(itemCount: 0);
        expect(g.rowCount, 0);
        expect(g.itemsPerRow, 0);
      });
    });

    group('item size', () {
      test('preferred item size is key height × 1.1', () {
        final g = makeGeometry(itemCount: 3);
        // Plenty of space, should use preferred size.
        expect(g.itemSize, closeTo(52.0 * 1.1, 0.01));
      });

      test('item size shrinks when items exceed screen width', () {
        // Very narrow screen, many items.
        final g = makeGeometry(itemCount: 15, sWidth: 200.0);
        final maxPossibleWidth = 200.0 - 2 * 8 - 2 * 10.0;
        expect(
          g.itemsPerRow * g.itemSize,
          lessThanOrEqualTo(maxPossibleWidth + 0.01),
        );
      });

      test('item size respects scale factor', () {
        final g = makeGeometry(itemCount: 3, scale: 1.5);
        // Preferred size scales with key height × 1.1.
        expect(g.itemSize, closeTo(52.0 * 1.1, 0.01));
      });

      test('honors the 40px touch-target floor when space allows', () {
        // On a 140px-wide screen 15 items cannot fit at the preferred size.
        // The 40px floor is kept by wrapping into more rows, not by shrinking.
        final g = makeGeometry(itemCount: 15, sWidth: 140.0);
        expect(
          g.itemSize,
          greaterThanOrEqualTo(40.0),
          reason: 'alternate items must remain at least 40px tappable',
        );
      });
    });

    group('positioning', () {
      test('popup is centered on key horizontally', () {
        final g = makeGeometry(itemCount: 3);
        final keyCenterX = keyOffset.dx + keySize.width / 2;
        final popupCenter = g.leftPosition + g.popupWidth / 2;
        expect(popupCenter, closeTo(keyCenterX, 1.0));
      });

      test('popup is clamped to left screen edge', () {
        // Key near left edge.
        final g = makeGeometry(itemCount: 5, offset: const Offset(10.0, 700.0));
        expect(g.leftPosition, greaterThanOrEqualTo(8.0));
      });

      test('popup is clamped to right screen edge', () {
        // Key near right edge.
        final g = makeGeometry(
          itemCount: 5,
          offset: const Offset(350.0, 700.0),
        );
        expect(
          g.leftPosition + g.popupWidth,
          lessThanOrEqualTo(screenWidth - 8.0),
        );
      });

      test('popup is positioned above the key', () {
        final g = makeGeometry(itemCount: 3);
        expect(g.topPosition, lessThan(keyOffset.dy));
      });

      test('top position accounts for gap', () {
        final g = makeGeometry(itemCount: 3);
        final expectedTop = keyOffset.dy - g.popupHeight - 6.0;
        expect(g.topPosition, closeTo(expectedTop, 0.01));
      });

      test('default topInset leaves the top clamp at the screen margin', () {
        final g = makeGeometry(itemCount: 3, offset: const Offset(182.0, 20.0));
        expect(g.topPosition, 8.0);
      });
    });

    group('top safe-area inset', () {
      test('topPosition clears the inset plus the screen margin', () {
        // A key near the top would normally clamp to the 8px screen margin.
        // A 44px top inset must push the popup below 44 + 8.
        final g = makeGeometry(
          itemCount: 3,
          offset: const Offset(182.0, 20.0),
          topInset: 44.0,
        );
        expect(g.topPosition, greaterThanOrEqualTo(44.0 + 8.0));
      });

      test('popup fits the inset-sensitive available height', () {
        // With a key low enough for the popup to fit, the inset-reduced
        // available height still bounds the rendered popup: it neither enters
        // the inset nor crosses the gap above the key.
        const keyY = 200.0;
        const inset = 44.0;
        final g = makeGeometry(
          itemCount: 5,
          offset: const Offset(182.0, keyY),
          topInset: inset,
        );
        final availableHeight = keyY - 6.0 - 8.0 - inset;
        expect(g.popupHeight, lessThanOrEqualTo(availableHeight + 0.01));
        expect(g.topPosition + g.popupHeight, lessThanOrEqualTo(keyY - 6.0));
        expect(g.topPosition, greaterThanOrEqualTo(inset + 8.0));
      });

      test('topInset does not affect horizontal placement', () {
        final plain = makeGeometry(itemCount: 5);
        final inset = makeGeometry(itemCount: 5, topInset: 44.0);
        expect(inset.leftPosition, closeTo(plain.leftPosition, 0.01));
        expect(inset.popupWidth, closeTo(plain.popupWidth, 0.01));
      });
    });

    group('default key placement (pivotCol)', () {
      test('pivotCol is 0 when popup has single item', () {
        final g = makeGeometry(itemCount: 1);
        expect(g.pivotCol, 0);
      });

      test('default key is at center of popup when key is centered', () {
        final g = makeGeometry(itemCount: 5);
        // Key is at screen center, popup should be centered,
        // so pivot should be roughly center column.
        expect(g.pivotCol, closeTo(g.itemsPerRow ~/ 2, 1));
      });

      test('default key shifts left when key is near right edge', () {
        final g = makeGeometry(
          itemCount: 5,
          offset: const Offset(350.0, 700.0),
        );
        // Popup is clamped to right edge, so key center falls at a
        // right-ish column — pivot should be >= itemsPerRow/2.
        expect(g.pivotCol, greaterThanOrEqualTo(g.itemsPerRow ~/ 2));
      });

      test('default key shifts right when key is near left edge', () {
        final g = makeGeometry(itemCount: 5, offset: const Offset(10.0, 700.0));
        // Popup is clamped to left edge, key center at left side.
        expect(g.pivotCol, lessThanOrEqualTo(g.itemsPerRow ~/ 2 + 1));
      });
    });

    group('itemOrder', () {
      test('single item returns [0]', () {
        final g = makeGeometry(itemCount: 1);
        expect(g.itemOrder, [0]);
      });

      test('zero items returns empty', () {
        final g = makeGeometry(itemCount: 0);
        expect(g.itemOrder, isEmpty);
      });

      test('contains all indices from 0 to itemCount-1', () {
        for (final count in [3, 5, 8, 12, 20]) {
          final g = makeGeometry(itemCount: count);
          final order = g.itemOrder;
          expect(order.length, g.rowCount * g.itemsPerRow);
          final validIndices = order.where((i) => i >= 0).toList()..sort();
          expect(validIndices, List.generate(count, (i) => i));
        }
      });

      test('index 0 is in bottom row at pivotCol', () {
        final g = makeGeometry(itemCount: 8);
        final order = g.itemOrder;
        final bottomRowStart = (g.rowCount - 1) * g.itemsPerRow;
        expect(order[bottomRowStart + g.pivotCol], 0);
      });

      test('index 0 is the only item at its cell', () {
        final g = makeGeometry(itemCount: 10);
        final order = g.itemOrder;
        final zeroCount = order.where((i) => i == 0).length;
        expect(zeroCount, 1);
      });
    });

    group('computeHighlightedIndex', () {
      test('holds the current item until clearly inside another', () {
        final g = PopupGeometry(
          keySize: const Size(40, 50),
          keyGlobalOffset: const Offset(180, 500),
          screenWidth: 400,
          screenHeight: 800,
          itemCount: 3,
        );
        final left = g.itemOrder[0];
        final right = g.itemOrder[1];
        final edge = g.popupRect.left + g.popupPadding + g.itemSize - 180;

        expect(
          g.computeHighlightedIndex(Offset(edge + 4, 20), current: left),
          left,
        );
        expect(
          g.computeHighlightedIndex(Offset(edge + 12, 20), current: left),
          right,
        );
        expect(g.computeHighlightedIndex(Offset(edge + 4, 20)), right);
      });

      test('returns -1 for empty popup', () {
        final g = makeGeometry(itemCount: 0);
        expect(g.computeHighlightedIndex(Offset.zero), -1);
      });

      test('returns 0 when touching the only item', () {
        final g = makeGeometry(itemCount: 1);
        // Touch at the key position (which is below popup).
        // Use a position within the popup area.
        final left = g.leftPosition - keyOffset.dx;
        final top = -g.popupHeight - 12.0;
        final localPos = Offset(
          left + g.popupPadding + g.itemSize / 2,
          top + g.popupPadding + g.itemSize / 2,
        );
        expect(g.computeHighlightedIndex(localPos), 0);
      });

      test('returns -1 when touch is far outside popup', () {
        final g = makeGeometry(itemCount: 5);
        expect(g.computeHighlightedIndex(const Offset(500.0, -500.0)), -1);
      });

      test('returns correct index for each item in single row', () {
        final g = makeGeometry(itemCount: 3);
        final left = g.leftPosition - keyOffset.dx;
        final top = -g.popupHeight - 12.0;

        for (var i = 0; i < 3; i++) {
          final localPos = Offset(
            left + g.popupPadding + i * g.itemSize + g.itemSize / 2,
            top + g.popupPadding + g.itemSize / 2,
          );
          final idx = g.computeHighlightedIndex(localPos);
          // The order maps display position to actual index.
          expect(idx, g.itemOrder[i]);
        }
      });

      test('hit-tests the top row correctly when popup is clamped to the '
          'screen margin', () {
        // A key at y=20 forces topPosition to clamp to the 8px
        // screen margin. computeHighlightedIndex used a finalPopupTop that
        // ignored this clamp, so the adjustedY for a touch in the visually
        // rendered top row landed in a lower row (the old code's adjustedY
        // drifted down by the clamp amount, e.g. row 2 instead of row 0).
        final g = makeGeometry(
          itemCount: 12,
          sWidth: 200.0,
          offset: const Offset(100.0, 20.0),
        );
        // Use the geometry's own key y (20.0), not the top-level keyOffset.
        final top = g.topPosition - 20.0;
        final left = g.leftPosition - 100.0;

        for (var c = 0; c < g.itemsPerRow; c++) {
          final localPos = Offset(
            left + g.popupPadding + c * g.itemSize + g.itemSize / 2,
            top + g.popupPadding + g.itemSize / 2,
          );
          expect(
            g.computeHighlightedIndex(localPos),
            g.itemOrder[0 * g.itemsPerRow + c],
            reason: 'Top-row cell at column $c was hit-tested incorrectly',
          );
        }
      });
    });

    group('edge cases', () {
      test('very many items on small screen', () {
        final g = makeGeometry(itemCount: 30, sWidth: 200.0, sHeight: 400.0);
        expect(g.popupWidth, lessThanOrEqualTo(200.0 - 2 * 8));
        expect(g.rowCount, greaterThanOrEqualTo(2));
        // All items should be represented in itemOrder.
        final validIndices = g.itemOrder.where((i) => i >= 0).toList()..sort();
        expect(validIndices.length, 30);
      });

      test('key at top of screen with limited space', () {
        final g = makeGeometry(
          itemCount: 5,
          offset: const Offset(182.0, 100.0),
        );
        // Should still produce a valid layout that fits.
        expect(g.popupHeight, lessThanOrEqualTo(100.0 - 12.0 - 8.0));
      });

      test('scales with scaleFactor', () {
        final g = makeGeometry(itemCount: 5, scale: 2.0);
        final g1 = makeGeometry(itemCount: 5, scale: 1.0);
        expect(g.popupPadding, 2 * g1.popupPadding);
      });
    });

    group('balanced layout heuristics', () {
      test('6 items fit in 1 row on phone screen', () {
        final g = makeGeometry(itemCount: 6);
        expect(g.rowCount, 1);
        expect(g.itemsPerRow, 6);
      });

      test('7 items use multiple rows on phone screen', () {
        final g = makeGeometry(itemCount: 7);
        // On a 400dp screen with ~57dp items, max ~6 per row.
        // 7 items → 2 rows (4+3 or similar).
        expect(g.rowCount, greaterThanOrEqualTo(2));
      });

      test('15 items distribute across rows', () {
        final g = makeGeometry(itemCount: 15);
        expect(g.rowCount, greaterThanOrEqualTo(2));
        // No single row should be excessively long.
        expect(g.itemsPerRow, lessThanOrEqualTo(6));
      });

      test('rows × cols covers all items', () {
        for (var count = 1; count <= 25; count++) {
          final g = makeGeometry(itemCount: count);
          expect(
            g.rowCount * g.itemsPerRow,
            greaterThanOrEqualTo(count),
            reason: 'Failed for itemCount=$count',
          );
        }
      });
    });

    group('vertical popup ordering when constrained on both sides', () {
      test('keeps pivot at the bottom when forced above the key', () {
        // Screen height 220, key at y=100 (height 40):
        // space above = 100 - 12 - 8 = 80; space below = 220 - 140 - 12 - 8 = 60.
        // 5 vertical items need more than 80px, so neither side fits, and
        // space above >= space below forces the popup above the key.
        final g = PopupGeometry(
          keySize: const Size(40, 40),
          keyGlobalOffset: const Offset(100, 100),
          screenWidth: 400,
          screenHeight: 220,
          itemCount: 5,
          pivotIndex: 2,
          orientation: AlternatePopupOrientation.vertical,
        );
        expect(g.topPosition, lessThan(100));
        expect(g.itemOrder.last, 2);
      });
    });
  });
}
