import 'package:flutter_test/flutter_test.dart';
import 'package:layerboy/tetris_engine.dart';

/// The adapter over the ported `tetris_engine` package: these tests
/// pin the LayerBoy-facing surface (cells, score, hold, gravity,
/// lock progress) rather than the package's own SRS internals.
void main() {
  group('TetrisEngine (ported tetris_engine)', () {
    TetrisEngine makeEngine({
      int cols = 14,
      int rows = 18,
      double dropBaseMs = 750,
      double lockDelaySeconds = 0.45,
    }) {
      final engine = TetrisEngine(
        cols: cols,
        rows: rows,
        dropBaseMs: dropBaseMs,
        lockDelaySeconds: lockDelaySeconds,
        seed: 4,
      );
      addTearDown(engine.dispose);
      return engine;
    }

    ({int x, int y}) minCell(TetrisEngine engine) => engine.cells.reduce(
      (a, b) => (x: a.x < b.x ? a.x : b.x, y: a.y < b.y ? a.y : b.y),
    );

    test('spawns a four-cell piece at the top', () {
      final engine = makeEngine();

      expect(engine.cells, hasLength(4));
      expect(engine.cells.every((c) => c.x >= 0 && c.x < engine.cols), isTrue);
      expect(minCell(engine).y, lessThan(2));
      expect(engine.isGameOver, isFalse);
    });

    test('moves sideways until the wall', () {
      final engine = makeEngine();

      while (engine.move(-1)) {}
      expect(engine.cells.map((c) => c.x).reduce((a, b) => a < b ? a : b), 0);
      expect(engine.move(-1), isFalse);
    });

    test('rotating four times returns to the spawn shape', () {
      final engine = makeEngine();
      engine.softDropStep();
      engine.softDropStep();
      engine.softDropStep();
      Set<({int x, int y})> offsets() {
        final min = minCell(engine);
        return {for (final c in engine.cells) (x: c.x - min.x, y: c.y - min.y)};
      }

      final spawned = offsets();
      for (var i = 0; i < 4; i++) {
        engine.rotate(1);
      }

      expect(offsets(), spawned);
    });

    test('rotating at the right wall stays in bounds', () {
      final engine = makeEngine();
      while (engine.move(1)) {}

      engine.rotate(1);

      expect(
        engine.cells.every(
          (c) => c.x >= 0 && c.x < engine.cols && c.y < engine.rows,
        ),
        isTrue,
      );
    });

    test('gravity drops the piece after the interval', () {
      final engine = makeEngine(dropBaseMs: 1000);
      final before = minCell(engine).y;

      for (var i = 0; i < 10; i++) {
        engine.update(0.05);
      }
      expect(minCell(engine).y, before);

      for (var i = 0; i < 11; i++) {
        engine.update(0.05);
      }
      expect(minCell(engine).y, before + 1);
    });

    test('soft drop scores and grounds the piece', () {
      final engine = makeEngine();

      while (engine.softDropStep()) {}
      engine.update(0.1);

      expect(engine.isGrounded, isTrue);
      expect(engine.score, greaterThan(0));
      expect(
        engine.cells.map((c) => c.y).reduce((a, b) => a > b ? a : b),
        engine.rows - 1,
      );
    });

    test('hard drop locks the piece and scores by distance', () {
      final engine = makeEngine();

      engine.hardDrop();

      expect(engine.board.where((cell) => cell != null), hasLength(4));
      expect(engine.score, greaterThan(0));
      expect(engine.isGameOver, isFalse);
    });

    test('hold swaps once per drop', () {
      final engine = makeEngine();
      final first = engine.current;

      engine.hold();
      expect(engine.holdPiece, first);
      expect(engine.canHold, isFalse);

      final second = engine.current;
      engine.hold();
      expect(engine.current, second);
      expect(engine.holdPiece, first);
    });

    test('custom gravity, fall and lock progress for difficulty', () {
      final engine = makeEngine(dropBaseMs: 1000, lockDelaySeconds: 0.6);

      for (var i = 0; i < 10; i++) {
        engine.update(0.05);
      }
      expect(engine.fallProgress, closeTo(0.5, 0.01));

      while (engine.softDropStep()) {}
      expect(engine.lockProgress, 0);
      for (var i = 0; i < 6; i++) {
        engine.update(0.05);
      }
      expect(engine.lockProgress, closeTo(0.5, 0.01));
    });

    test('canHold reports the hold slot until the piece locks', () {
      final engine = makeEngine();

      expect(engine.canHold, isTrue);
      engine.hold();
      expect(engine.canHold, isFalse);
      engine.hardDrop();
      expect(engine.canHold, isTrue);
    });

    test('stacking in the spawn columns tops the game out', () {
      final engine = makeEngine(rows: 12);
      var drops = 0;
      while (!engine.isGameOver && drops < 60) {
        engine.hardDrop();
        drops++;
      }

      expect(engine.isGameOver, isTrue);
    });
  });
}
