import 'dart:math' as math;

/// A direction to slide the 2048 board.
enum Game2048Direction {
  /// Toward the top row.
  up,

  /// Toward the bottom row.
  down,

  /// Toward the left column.
  left,

  /// Toward the right column.
  right,
}

/// The rules of 2048 on a [size] by [size] grid, with no Flutter
/// dependencies.
///
/// Sliding packs each row or column toward the chosen edge and
/// merges equal neighbors once per move. Every successful slide
/// spawns one new tile (a 4 with probability [fourChance]).
class Game2048Engine {
  /// Creates an engine, seeded with [initialTiles] random tiles.
  ///
  /// [initialBoard] (row-major, [size]×[size]) starts from a fixed
  /// layout instead, for tests.
  Game2048Engine({
    this.size = 4,
    math.Random? random,
    this.fourChance = 0.1,
    this.initialTiles = 2,
    List<int>? initialBoard,
  }) : _random = random ?? math.Random(),
       _cells = List<int>.filled(size * size, 0) {
    if (initialBoard != null) {
      _cells.setAll(0, initialBoard);
    } else {
      for (var i = 0; i < initialTiles; i++) {
        _spawn();
      }
    }
  }

  /// The board width and height in tiles.
  final int size;

  /// Probability a spawned tile is a 4 (otherwise a 2).
  final double fourChance;

  /// How many tiles a fresh game starts with.
  final int initialTiles;

  final math.Random _random;
  final List<int> _cells;

  /// Points scored by merging.
  int score = 0;

  /// Points gained by the most recent [move].
  int lastGain = 0;

  /// Bumped on every visible change.
  int version = 0;

  bool _didWin = false;

  /// The tiles, row-major; 0 is empty.
  List<int> get board => List<int>.unmodifiable(_cells);

  /// The tile at ([col], [row]).
  int at(int col, int row) => _cells[row * size + col];

  /// Whether any tile has reached 2048.
  bool get didWin => _didWin || _cells.contains(2048);

  /// Whether no tile can slide or merge any more.
  bool get isGameOver {
    for (var row = 0; row < size; row++) {
      for (var col = 0; col < size; col++) {
        final value = at(col, row);
        if (value == 0) return false;
        if (col + 1 < size && at(col + 1, row) == value) return false;
        if (row + 1 < size && at(col, row + 1) == value) return false;
      }
    }
    return true;
  }

  /// Slides every tile toward [direction], merging equals once.
  /// Returns false when nothing would move.
  bool move(Game2048Direction direction) {
    lastGain = 0;
    final next = List<int>.filled(size * size, 0);
    var gained = 0;
    for (var i = 0; i < size; i++) {
      final line = _line(direction, i);
      final tiles = [
        for (final index in line)
          if (_cells[index] != 0) _cells[index],
      ];
      final merged = <int>[];
      for (var j = 0; j < tiles.length; j++) {
        if (j + 1 < tiles.length && tiles[j] == tiles[j + 1]) {
          final value = tiles[j] * 2;
          merged.add(value);
          gained += value;
          j++;
        } else {
          merged.add(tiles[j]);
        }
      }
      for (var j = 0; j < merged.length; j++) {
        next[line[j]] = merged[j];
      }
    }
    if (next.join(',') == _cells.join(',')) return false;
    _cells.setAll(0, next);
    score += gained;
    lastGain = gained;
    if (_cells.contains(2048)) _didWin = true;
    _spawn();
    version++;
    return true;
  }

  /// Cell indices of line [i] in movement order for [direction].
  List<int> _line(Game2048Direction direction, int i) => switch (direction) {
    Game2048Direction.left => [for (var c = 0; c < size; c++) i * size + c],
    Game2048Direction.right => [
      for (var c = size - 1; c >= 0; c--) i * size + c,
    ],
    Game2048Direction.up => [for (var r = 0; r < size; r++) r * size + i],
    Game2048Direction.down => [
      for (var r = size - 1; r >= 0; r--) r * size + i,
    ],
  };

  void _spawn() {
    final empty = [
      for (var i = 0; i < _cells.length; i++)
        if (_cells[i] == 0) i,
    ];
    if (empty.isEmpty) return;
    final index = empty[_random.nextInt(empty.length)];
    _cells[index] = _random.nextDouble() < fourChance ? 4 : 2;
  }
}
