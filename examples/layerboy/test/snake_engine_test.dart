import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:layerboy/snake_engine.dart';

void main() {
  group('SnakeEngine', () {
    test('starts in the middle moving right', () {
      final engine = SnakeEngine(cols: 11, rows: 9, initialFood: (x: 0, y: 0));

      expect(engine.direction, SnakeDirection.right);
      expect(engine.head, (x: 3, y: 4));
      expect(engine.body, hasLength(4));
      expect(engine.isAlive, isTrue);
    });

    test('moves one cell per step', () {
      final engine = SnakeEngine(cols: 11, rows: 9, initialFood: (x: 0, y: 0));

      expect(engine.step(), SnakeStep.moved);
      expect(engine.head, (x: 4, y: 4));
      expect(engine.body, hasLength(4));
    });

    test('grows and scores when it eats', () {
      final engine = SnakeEngine(cols: 11, rows: 9, initialFood: (x: 4, y: 4));

      expect(engine.step(), SnakeStep.ate);
      expect(engine.score, 10);
      expect(engine.body, hasLength(5));
      expect(engine.food, isNot((x: 4, y: 4)));
      expect(engine.body, isNot(contains(engine.food)));
    });

    test('ignores a queued reversal', () {
      final engine = SnakeEngine(cols: 11, rows: 9, initialFood: (x: 0, y: 0));

      engine.queueDirection(SnakeDirection.left);
      engine.step();

      expect(engine.direction, SnakeDirection.right);
      expect(engine.head.x, greaterThan(3));
    });

    test('applies two fast turns one step apart, never reversing', () {
      final engine = SnakeEngine(cols: 11, rows: 9, initialFood: (x: 0, y: 0));

      engine.queueDirection(SnakeDirection.up);
      engine.queueDirection(SnakeDirection.left);
      engine.step();
      expect(engine.head, (x: 3, y: 3));
      engine.step();
      expect(engine.head, (x: 2, y: 3));
      expect(engine.isAlive, isTrue);
    });

    test('dies at the wall', () {
      final engine = SnakeEngine(cols: 11, rows: 9, initialFood: (x: 0, y: 0));

      // Head starts at x=3 moving right; seven steps reach x=10, next dies.
      for (var i = 0; i < 7; i++) {
        expect(engine.step(), SnakeStep.moved);
      }
      expect(engine.step(), SnakeStep.died);
      expect(engine.isAlive, isFalse);
      expect(engine.step(), SnakeStep.died);
    });

    test('dies on itself', () {
      // Seeded so the next food cannot land on the loop below.
      final engine = SnakeEngine(
        cols: 11,
        rows: 9,
        random: Random(7),
        initialFood: (x: 4, y: 4),
      );
      engine.step(); // Eat, grow to 5.
      engine.queueDirection(SnakeDirection.down);
      engine.step();
      engine.queueDirection(SnakeDirection.left);
      engine.step();
      engine.queueDirection(SnakeDirection.up);
      // The head turns back into the body segment at (3, 4).
      final result = engine.step();
      expect(result, SnakeStep.died);
      expect(engine.isAlive, isFalse);
    });

    test('starts with a custom length for difficulty', () {
      final engine = SnakeEngine(
        cols: 11,
        rows: 9,
        initialLength: 3,
        initialFood: (x: 0, y: 0),
      );

      expect(engine.body, hasLength(3));
      expect(engine.body.last, (x: 1, y: 4));
    });

    test('previousBody snapshots the cells before the last step', () {
      final engine = SnakeEngine(cols: 11, rows: 9, initialFood: (x: 0, y: 0));
      final beforeStep = engine.body;

      engine.step();

      expect(engine.previousBody, beforeStep);
      expect(engine.previousBody, isNot(engine.body));
    });

    test('reset restores the starting snake', () {
      final engine = SnakeEngine(cols: 11, rows: 9, initialFood: (x: 4, y: 4));
      engine.step();
      engine.reset(initialFood: (x: 0, y: 0));

      expect(engine.score, 0);
      expect(engine.body, hasLength(4));
      expect(engine.isAlive, isTrue);
      expect(engine.tickCount, 0);
    });
  });
}
