import 'package:flutter_test/flutter_test.dart';
import 'package:layerboy/snake_engine.dart';
import 'package:layerboy/snake_painter.dart';
import 'package:material_ui/material_ui.dart' show Color;

void main() {
  group('SnakePainter', () {
    SnakePainter painterFor(SnakeEngine engine) => SnakePainter(
      engine,
      tickCount: engine.tickCount,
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

    test('does not repaint for the same tick', () {
      final engine = SnakeEngine(initialFood: (x: 0, y: 0));

      expect(painterFor(engine).shouldRepaint(painterFor(engine)), isFalse);
    });
  });
}
