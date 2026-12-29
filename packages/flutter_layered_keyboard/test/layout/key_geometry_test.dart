import 'package:flutter/rendering.dart';
import 'package:flutter_layered_keyboard/src/layout/key_geometry.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a key that is not turned covers its hit bounds', () {
    const geometry = KeyGeometry(
      hitBounds: Rect.fromLTWH(0, 0, 10, 10),
      keycap: Rect.fromLTWH(1, 1, 8, 8),
      focusOrder: 0,
    );
    expect(geometry.focusOrder, 0);
    expect(geometry.rotation, 0);
    expect(geometry.bounds, geometry.hitBounds);
    expect(geometry.center, geometry.hitBounds.center);
    expect(geometry.outlineInset, 0);
    expect(geometry.outlineCornerRadius, 0);
    expect(geometry.groupId, isNull);
  });

  test('a turned key maps between its own space and the body', () {
    const turned = KeyGeometry(
      hitBounds: Rect.fromLTWH(0, 0, 10, 10),
      keycap: Rect.fromLTWH(1, 1, 8, 8),
      focusOrder: 0,
      rotation: 0.5,
    );
    expect(turned.center, const Offset(5, 5));
    expect(turned.bounds.width, greaterThan(10));
    final roundTrip = turned.toLocal(turned.toBody(const Offset(1, 2)));
    expect(roundTrip.dx, closeTo(1, 0.1));
    expect(roundTrip.dy, closeTo(2, 0.1));
    expect(turned.outlinePath.contains(const Offset(5, 5)), isTrue);
  });
}
