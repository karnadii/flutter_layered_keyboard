import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:layerboy/tetris_engine.dart';

void main() {
  group('TetrisEngine', () {
    test('spawns a four-cell piece at the top', () {
      final engine = TetrisEngine(random: Random(4));

      expect(engine.current, Tetromino.i);
      expect(engine.cells, hasLength(4));
      expect(engine.y, 0);
      expect(engine.isGameOver, isFalse);
    });

    test('moves sideways until the wall', () {
      final engine = TetrisEngine(random: Random(4));

      while (engine.move(-1)) {}
      expect(engine.cells.map((c) => c.x).reduce((a, b) => a < b ? a : b), 0);
      expect(engine.move(-1), isFalse);
    });

    test('rotating four times returns to the spawn cells', () {
      final engine = TetrisEngine(random: Random(4));
      final spawned = engine.cells.toSet();

      for (var i = 0; i < 4; i++) {
        engine.rotate(1);
      }

      expect(engine.rotation, 0);
      expect(engine.cells.toSet(), spawned);
    });

    test('rotating at the right wall stays in bounds', () {
      final engine = TetrisEngine(random: Random(4));
      while (engine.move(1)) {}
      final before = engine.rotation;

      engine.rotate(1);

      expect(engine.rotation, (before + 1) % 4);
      expect(
        engine.cells.every(
          (c) => c.x >= 0 && c.x < engine.cols && c.y < engine.rows,
        ),
        isTrue,
      );
    });

    test('gravity drops the piece after the interval', () {
      final engine = TetrisEngine(random: Random(4));

      // 16 frames of 50 ms = 0.8 s, past the 0.75 s level-1 interval.
      for (var i = 0; i < 16; i++) {
        engine.update(0.05);
      }

      expect(engine.y, 1);
    });

    test('soft drop scores and grounds the piece', () {
      final engine = TetrisEngine(random: Random(4));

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
      final engine = TetrisEngine(random: Random(4));
      final before = engine.current;

      engine.hardDrop();

      expect(engine.board.where((cell) => cell != null), hasLength(4));
      expect(engine.score, greaterThan(0));
      expect(engine.current, isNot(before));
      expect(engine.y, 0);
    });

    test('completing the bottom row clears it', () {
      final engine = TetrisEngine(random: Random(4));
      // I spawns at x=5..8; fill the rest of the bottom row around it.
      final bottom = engine.rows - 1;
      for (var col = 0; col < engine.cols; col++) {
        if (col < 5 || col > 8) {
          engine.board[bottom * engine.cols + col] = Tetromino.j;
        }
      }

      engine.hardDrop();

      expect(engine.lines, 1);
      expect(engine.score, 134); // 17 cells * 2 + 100 for one line.
      expect(engine.board.every((cell) => cell == null), isTrue);
    });

    test('hold swaps once per drop', () {
      final engine = TetrisEngine(random: Random(4));
      final first = engine.current;
      final second = engine.next;

      engine.hold();
      expect(engine.holdPiece, first);
      expect(engine.current, second);

      engine.hold();
      expect(engine.current, second);
      expect(engine.holdPiece, first);
    });

    test('custom gravity, fall and lock progress for difficulty', () {
      final engine = TetrisEngine(
        random: Random(4),
        dropBaseMs: 1000,
        lockDelaySeconds: 0.6,
      );

      expect(engine.dropInterval, 1.0);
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
      final engine = TetrisEngine(random: Random(4));

      expect(engine.canHold, isTrue);
      engine.hold();
      expect(engine.canHold, isFalse);
      engine.hardDrop();
      expect(engine.canHold, isTrue);
    });

    test('blocked spawn ends the game', () {
      final engine = TetrisEngine(random: Random(4));
      for (var row = 0; row < 3; row++) {
        for (var col = 0; col < engine.cols; col++) {
          engine.board[row * engine.cols + col] = Tetromino.t;
        }
      }

      engine.hold();

      expect(engine.isGameOver, isTrue);
    });
  });
}
