import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/src/layout/layout_geometry_cache.dart';
import 'package:flutter_layered_keyboard/src/layout/layout_resolver.dart';
import 'package:flutter_layered_keyboard/src/layout/rows_layout_builder.dart';
import 'package:flutter_layered_keyboard/src/widgets/keyboard_body.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const a = KeyDefinition(action: KeyboardAction.character('a'), label: 'a');

  LayoutMetrics metricsAt(double width) {
    final scale = (width / 400).clamp(0.85, 1.4);
    return keyboardBodyMetrics(
      width: width,
      theme: KeyboardThemes.gboardLight.scaled(scale),
      scaleFactor: scale,
    );
  }

  test('resolves once per layout and metrics', () {
    final layout = buildRowsLayout('one', const [
      [a],
    ]).layout;
    final cache = LayoutGeometryCache();
    final metrics = metricsAt(400);

    final first = cache.resolve(layout, metrics);
    expect(identical(cache.resolve(layout, metrics), first), isTrue);

    // A rebuilt but equal layout is the same geometry.
    final rebuilt = buildRowsLayout('one', const [
      [a],
    ]).layout;
    expect(rebuilt, equals(layout));
    expect(identical(cache.resolve(rebuilt, metrics), first), isTrue);

    final wider = cache.resolve(layout, metricsAt(500));
    expect(identical(wider, first), isFalse);
    expect(identical(wider.geometry, first.geometry), isFalse);
    expect(wider.size.width, 500);
    expect(wider.size.height, greaterThan(first.size.height));
  });
}
