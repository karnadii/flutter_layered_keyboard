import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:layerboy/game2048_engine.dart';

void main() {
  group('Game2048Engine', () {
    test('a fresh game starts with two tiles', () {
      final engine = Game2048Engine(random: Random(3));

      expect(engine.board.where((tile) => tile != 0), hasLength(2));
      expect(engine.score, 0);
      expect(engine.isGameOver, isFalse);
    });

    test('sliding left merges a pair and scores it', () {
      final engine = Game2048Engine(
        random: Random(5),
        initialBoard: [2, 2, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
      );

      expect(engine.move(Game2048Direction.left), isTrue);
      expect(engine.at(0, 0), 4);
      expect(engine.lastGain, 4);
      expect(engine.score, 4);
      // The merged tile plus the spawned one.
      expect(engine.board.where((tile) => tile != 0), hasLength(2));
    });

    test('a slide that changes nothing is refused', () {
      final engine = Game2048Engine(
        random: Random(5),
        initialBoard: [2, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
      );

      expect(engine.move(Game2048Direction.left), isFalse);
      expect(engine.board.where((tile) => tile != 0), hasLength(1));
    });

    test('merging down a column packs to the bottom', () {
      final engine = Game2048Engine(
        random: Random(5),
        initialBoard: [2, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
      );

      expect(engine.move(Game2048Direction.down), isTrue);
      expect(engine.at(0, 3), 4);
    });

    test('reaching 2048 wins', () {
      final engine = Game2048Engine(
        random: Random(5),
        initialBoard: [1024, 1024, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
      );

      engine.move(Game2048Direction.left);

      expect(engine.at(0, 0), 2048);
      expect(engine.didWin, isTrue);
    });

    test('a packed checkerboard with no matches is over', () {
      final engine = Game2048Engine(
        initialBoard: [2, 4, 2, 4, 4, 2, 4, 2, 2, 4, 2, 4, 4, 2, 4, 2],
      );

      expect(engine.isGameOver, isTrue);
    });
  });
}
