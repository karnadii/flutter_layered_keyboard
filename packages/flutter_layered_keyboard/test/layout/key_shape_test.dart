import 'dart:ui';

import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';

/// An L: the left half full height and the bottom half of the right half.
Path _lShape(Rect rect) => Path()
  ..moveTo(rect.left, rect.top)
  ..lineTo(rect.left + rect.width / 2, rect.top)
  ..lineTo(rect.left + rect.width / 2, rect.top + rect.height / 2)
  ..lineTo(rect.right, rect.top + rect.height / 2)
  ..lineTo(rect.right, rect.bottom)
  ..lineTo(rect.left, rect.bottom)
  ..close();

void main() {
  const rect = Rect.fromLTWH(10, 20, 100, 60);

  group('KeyShape', () {
    test('ellipse is fitted to the keycap', () {
      const shape = KeyShape.ellipse();
      final path = shape.pathFor(rect);
      expect(path.getBounds(), rect);
      expect(shape.contains(rect, rect.center), isTrue);
      expect(shape.contains(rect, rect.topLeft), isFalse);
      expect(
        shape.contains(rect, Offset(rect.right - 1, rect.top + 1)),
        isFalse,
      );
    });

    test('stadium keeps the corners out', () {
      const shape = KeyShape.stadium();
      expect(shape.pathFor(rect).getBounds(), rect);
      expect(shape.contains(rect, rect.center), isTrue);
      expect(
        shape.contains(rect, Offset(rect.left + 1, rect.center.dy)),
        isTrue,
      );
      expect(shape.contains(rect, rect.topLeft), isFalse);
    });

    test('rounded rectangle radius is a fraction of the shorter side', () {
      const shape = KeyShape.roundedRectangle(radius: 0.5);
      expect(shape.pathFor(rect).getBounds(), rect);
      expect(shape.contains(rect, rect.center), isTrue);
      // Half of the shorter side rounds the ends fully, like a stadium.
      expect(shape.contains(rect, rect.topLeft), isFalse);
      const square = Rect.fromLTWH(0, 0, 40, 40);
      const stadium = KeyShape.stadium();
      for (final point in [
        square.center,
        Offset(square.left + 2, square.center.dy),
        Offset(square.center.dx, square.bottom - 1),
      ]) {
        expect(
          shape.contains(square, point),
          stadium.contains(square, point),
          reason: '$point',
        );
      }
      expect(shape.contains(square, square.topLeft), isFalse);
    });

    test('rounded rectangle rejects negative, infinite, or NaN radius', () {
      for (final bad in [-0.1, double.infinity, double.nan]) {
        expect(
          () => RoundedRectangleKeyShape(radius: bad),
          throwsAssertionError,
          reason: 'radius $bad',
        );
      }
    });

    test('custom shape uses its builder', () {
      const shape = KeyShape.custom(_lShape);
      expect(shape.pathFor(rect).getBounds(), _lShape(rect).getBounds());
      expect(shape.contains(rect, rect.bottomLeft), isTrue);
      expect(shape.contains(rect, rect.topRight), isFalse);
    });

    test('built-in shapes compare by value', () {
      expect(const KeyShape.ellipse(), const KeyShape.ellipse());
      expect(
        const KeyShape.roundedRectangle(radius: 0.2),
        const KeyShape.roundedRectangle(radius: 0.2),
      );
      expect(
        const KeyShape.roundedRectangle(radius: 0.2).hashCode,
        const KeyShape.roundedRectangle(radius: 0.2).hashCode,
      );
      expect(
        const KeyShape.roundedRectangle(radius: 0.2),
        isNot(const KeyShape.roundedRectangle(radius: 0.3)),
      );
      expect(const KeyShape.ellipse(), isNot(const KeyShape.stadium()));
      // A custom shape compares by the identity of its builder.
      expect(const KeyShape.custom(_lShape), const KeyShape.custom(_lShape));
      expect(
        KeyShape.custom((r) => _lShape(r)),
        isNot(KeyShape.custom((r) => _lShape(r))),
      );
    });
  });

  group('KeySlot', () {
    test('shape is part of equality and hash', () {
      const id = 'a';
      expect(
        const KeySlot(id, shape: KeyShape.ellipse()),
        const KeySlot(id, shape: KeyShape.ellipse()),
      );
      expect(
        const KeySlot(id, shape: KeyShape.ellipse()).hashCode,
        const KeySlot(id, shape: KeyShape.ellipse()).hashCode,
      );
      expect(
        const KeySlot(id),
        isNot(const KeySlot(id, shape: KeyShape.ellipse())),
      );
      expect(const KeySlot(id).shape, isNull);
    });
  });
}
