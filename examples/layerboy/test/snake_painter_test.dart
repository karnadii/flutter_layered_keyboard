import 'package:flutter_test/flutter_test.dart';
import 'package:layerboy/snake_engine.dart';
import 'package:layerboy/snake_painter.dart';
import 'package:material_ui/material_ui.dart' show Color;

void main() {
  group('SnakePainter', () {
    SnakePainter painterFor(SnakeEngine engine, {double progress = 0}) =>
        SnakePainter(
          engine,
          tickCount: engine.tickCount,
          progress: progress,
          dark: const Color(0xFF306230),
          darker: const Color(0xFF0F380F),
        );

    test('repaints after a step on the same mutable engine', () {
      final engine = SnakeEngine(initialFood: (x: 0, y: 0));
      final before = painterFor(engine);

      engine.step();
      final after = painterFor(engine);

      // Both painters hold the same engine instance; the tick snapshot
      // is what must tell them apart.
      expect(after.shouldRepaint(before), isTrue);
    });

    test('repaints between ticks for the glide progress', () {
      final engine = SnakeEngine(initialFood: (x: 0, y: 0));
      engine.step();

      expect(
        painterFor(engine, progress: 0.5).shouldRepaint(painterFor(engine)),
        isTrue,
      );
      expect(
        painterFor(
          engine,
          progress: 0.5,
        ).shouldRepaint(painterFor(engine, progress: 0.5)),
        isFalse,
      );
    });

    test('does not repaint for the same tick', () {
      final engine = SnakeEngine(initialFood: (x: 0, y: 0));

      expect(painterFor(engine).shouldRepaint(painterFor(engine)), isFalse);
    });
  });
}
