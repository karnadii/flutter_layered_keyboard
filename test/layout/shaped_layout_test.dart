import 'dart:ui';

import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/src/layout/layout_resolver.dart';
import 'package:flutter_test/flutter_test.dart';

Path _lShape(Rect rect) => Path()
  ..moveTo(rect.left, rect.top)
  ..lineTo(rect.left + rect.width / 2, rect.top)
  ..lineTo(rect.left + rect.width / 2, rect.top + rect.height / 2)
  ..lineTo(rect.right, rect.top + rect.height / 2)
  ..lineTo(rect.right, rect.bottom)
  ..lineTo(rect.left, rect.bottom)
  ..close();

Path _insetShape(Rect rect) => Path()..addRect(rect.deflate(10));

void main() {
  const layout = KeyboardLayout(
    'shaped',
    RowNode([
      LayoutChild.flex(KeySlot(KeyId('circle'), shape: KeyShape.ellipse()), 1),
      LayoutChild.flex(KeySlot(KeyId('l'), shape: KeyShape.custom(_lShape)), 1),
      LayoutChild.flex(
        KeySlot(KeyId('inset'), shape: KeyShape.custom(_insetShape)),
        1,
      ),
      LayoutChild.flex(KeySlot(KeyId('plain')), 1),
    ]),
  );
  const metrics = LayoutMetrics(width: 400, unitHeight: 50);

  test('resolves each slot shape into its geometry', () {
    final geometry = resolveLayout(layout, metrics);

    expect(geometry[const KeyId('circle')]!.shape, const KeyShape.ellipse());
    expect(geometry[const KeyId('l')]!.shape, const KeyShape.custom(_lShape));
    expect(geometry[const KeyId('plain')]!.shape, isNull);
  });

  test('anchors popups to the shape bounds', () {
    final geometry = resolveLayout(layout, metrics);
    final circle = geometry[const KeyId('circle')]!;
    final inset = geometry[const KeyId('inset')]!;

    expect(circle.anchor, circle.keycap);
    expect(inset.anchor, inset.keycap.deflate(10));
  });

  test('equal shapes resolve to equal geometry', () {
    expect(resolveLayout(layout, metrics), resolveLayout(layout, metrics));
  });
}
