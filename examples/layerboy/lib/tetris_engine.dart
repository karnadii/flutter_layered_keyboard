import 'dart:math' as math;

/// A tetromino kind.
enum Tetromino {
  /// The straight four.
  i,

  /// The square.
  o,

  /// The T.
  t,

  /// The S.
  s,

  /// The Z.
  z,

  /// The J.
  j,

  /// The L.
  l,
}

/// What happened during a [TetrisEngine.update] or lock.
enum TetrisEvent {
  /// A piece settled onto the board.
  locked,

  /// One to three lines cleared.
  lineClear,

  /// Four lines cleared at once.
  tetris,
}

/// The rules of Tetris on a portrait board sized to the screen, with
/// no Flutter dependencies.
///
/// The host drives [update] once per frame and calls [move], [rotate],
/// [softDropStep], [hardDrop] and [hold] from pad events. [version]
/// increments on every visible change so the painter knows when to
/// repaint without comparing mutable state.
class TetrisEngine {
  /// Creates an engine on a [cols] by [rows] board, drawing pieces
  /// from a 7-bag shuffled by [random].
  TetrisEngine({
    math.Random? random,
    int cols = 14,
    int rows = 18,
    this.dropBaseMs = 750,
    this.dropMinMs = 90,
    this.lockDelaySeconds = lockDelay,
  }) : _random = random ?? math.Random(),
       cols = cols,
       rows = rows,
       board = List<Tetromino?>.filled(cols * rows, null) {
    _current = _draw();
    _next = _draw();
    _placeAtSpawn();
  }

  /// Board width in cells.
  final int cols;

  /// Board height in cells.
  final int rows;

  /// Seconds a grounded piece rests before locking, before any
  /// per-difficulty override.
  static const double lockDelay = 0.45;

  /// Gravity at level 1 in milliseconds per row; difficulty varies
  /// it along the guideline curve (1000 ms at level 1, ~618 at 3).
  final double dropBaseMs;

  /// The fastest gravity ever gets, in milliseconds per row.
  final double dropMinMs;

  /// Seconds a grounded piece rests before locking on this run.
  final double lockDelaySeconds;

  /// The settled cells, row-major; null is empty.
  final List<Tetromino?> board;

  final math.Random _random;
  final List<Tetromino> _bag = <Tetromino>[];

  late Tetromino _current;
  late Tetromino _next;
  Tetromino? _holdPiece;
  bool _canHold = true;
  int _rotation = 0;
  int _x = 0;
  int _y = 0;
  double _dropAccum = 0;
  double _lockAccum = 0;

  /// Points scored.
  int score = 0;

  /// Lines cleared so far.
  int lines = 0;

  /// Bumped on every visible change.
  int version = 0;

  /// Whether the next spawn has no room.
  bool isGameOver = false;

  /// The falling piece kind.
  Tetromino get current => _current;

  /// The piece after [current].
  Tetromino get next => _next;

  /// The held piece, or null when the hold slot is empty.
  Tetromino? get holdPiece => _holdPiece;

  /// The falling piece's rotation, 0..3 clockwise from spawn.
  int get rotation => _rotation;

  /// The falling piece's left edge.
  int get x => _x;

  /// The falling piece's top edge.
  int get y => _y;

  /// The current level; rises every ten lines.
  int get level => lines ~/ 10 + 1;

  /// Seconds between gravity drops at the current level.
  double get dropInterval =>
      math.max(dropBaseMs - (level - 1) * 65, dropMinMs) / 1000;

  /// The settled cell at ([col], [row]), or null.
  Tetromino? cellAt(int col, int row) => board[row * cols + col];

  /// The falling piece's cells in board coordinates.
  List<({int x, int y})> get cells => [
    for (final cell in cellsOf(_current, _rotation))
      (x: _x + cell.x, y: _y + cell.y),
  ];

  /// Where the falling piece would land: its top edge then.
  int get ghostY {
    var ghost = _y;
    while (!_collides(_current, _rotation, _x, ghost + 1)) {
      ghost++;
    }
    return ghost;
  }

  /// Whether the falling piece cannot move down.
  bool get isGrounded => _collides(_current, _rotation, _x, _y + 1);

  /// Whether [hold] will swap the piece: once per falling piece.
  bool get canHold => _canHold;

  /// How far the piece has fallen toward its next cell, 0..1.
  ///
  /// The painter draws the piece this far below its cell while gravity
  /// runs, so it glides rather than jumping a whole cell per drop.
  double get fallProgress =>
      isGrounded ? 0 : (_dropAccum / dropInterval).clamp(0, 1);

  /// How far through its lock delay a grounded piece is, 0..1.
  double get lockProgress =>
      isGrounded ? (_lockAccum / lockDelaySeconds).clamp(0, 1) : 0;

  /// The cells of [piece] at [rotation], normalized to their top-left.
  static final Map<Tetromino, List<List<({int x, int y})>>> _rotations =
      _buildRotations();

  /// The cells of [piece] at [rotation] (0..3 clockwise), normalized so
  /// the smallest x and y are 0.
  static List<({int x, int y})> cellsOf(Tetromino piece, int rotation) =>
      _rotations[piece]![rotation % 4];

  static Map<Tetromino, List<List<({int x, int y})>>> _buildRotations() {
    const bases = <Tetromino, List<(int, int)>>{
      Tetromino.i: [(-1, 0), (0, 0), (1, 0), (2, 0)],
      Tetromino.o: [(0, 0), (1, 0), (0, 1), (1, 1)],
      Tetromino.t: [(-1, 0), (0, 0), (1, 0), (0, 1)],
      Tetromino.s: [(0, 0), (1, 0), (-1, 1), (0, 1)],
      Tetromino.z: [(-1, 0), (0, 0), (0, 1), (1, 1)],
      Tetromino.j: [(-1, 0), (0, 0), (1, 0), (-1, 1)],
      Tetromino.l: [(-1, 0), (0, 0), (1, 0), (1, 1)],
    };
    return {
      for (final entry in bases.entries)
        entry.key: [
          for (var rotation = 0; rotation < 4; rotation++)
            _normalize([
              for (final (x, y) in entry.value) _rotate(x, y, rotation),
            ]),
        ],
    };
  }

  static (int, int) _rotate(int x, int y, int times) {
    var (cx, cy) = (x, y);
    for (var i = 0; i < times % 4; i++) {
      (cx, cy) = (-cy, cx);
    }
    return (cx, cy);
  }

  static List<({int x, int y})> _normalize(List<(int, int)> cells) {
    final minX = cells.map((c) => c.$1).reduce(math.min);
    final minY = cells.map((c) => c.$2).reduce(math.min);
    return [for (final (x, y) in cells) (x: x - minX, y: y - minY)];
  }

  Tetromino _draw() {
    if (_bag.isEmpty) {
      _bag
        ..addAll(Tetromino.values)
        ..shuffle(_random);
    }
    return _bag.removeLast();
  }

  void _placeAtSpawn() {
    _rotation = 0;
    final width = cellsOf(_current, 0).map((c) => c.x).reduce(math.max) + 1;
    _x = (cols - width) ~/ 2;
    _y = 0;
    _dropAccum = 0;
    _lockAccum = 0;
    if (_collides(_current, 0, _x, _y)) {
      isGameOver = true;
    }
    version++;
  }

  bool _collides(Tetromino piece, int rotation, int x, int y) {
    for (final cell in cellsOf(piece, rotation)) {
      final ax = x + cell.x;
      final ay = y + cell.y;
      if (ax < 0 || ax >= cols || ay >= rows) return true;
      if (ay >= 0 && board[ay * cols + ax] != null) return true;
    }
    return false;
  }

  /// Moves the piece one cell sideways; false when blocked.
  bool move(int dx) {
    if (isGameOver || _collides(_current, _rotation, _x + dx, _y)) {
      return false;
    }
    _x += dx;
    if (isGrounded) _lockAccum = 0;
    version++;
    return true;
  }

  /// One soft-drop step, worth a point; false when grounded.
  bool softDropStep() {
    if (isGameOver || _collides(_current, _rotation, _x, _y + 1)) {
      return false;
    }
    _y++;
    score++;
    _dropAccum = 0;
    version++;
    return true;
  }

  /// Rotates the piece ([direction] 1 clockwise, -1 counter), with
  /// small sideways kicks when the wall is in the way.
  void rotate(int direction) {
    if (isGameOver) return;
    final next = (_rotation + direction) % 4;
    final target = next < 0 ? next + 4 : next;
    for (final kickX in [0, -1, 1, -2, 2]) {
      if (!_collides(_current, target, _x + kickX, _y)) {
        _rotation = target;
        _x += kickX;
        if (isGrounded) _lockAccum = 0;
        version++;
        return;
      }
    }
  }

  /// Drops the piece to the stack and locks it, two points per cell.
  void hardDrop() {
    if (isGameOver) return;
    final target = ghostY;
    score += (target - _y) * 2;
    _y = target;
    _lock();
  }

  /// Swaps the falling piece with the held one, once per drop.
  void hold() {
    if (isGameOver || !_canHold) return;
    final held = _holdPiece;
    _holdPiece = _current;
    _current = held ?? _next;
    if (held == null) {
      _next = _draw();
    }
    _canHold = false;
    _placeAtSpawn();
  }

  /// Advances gravity and locking by [dt] seconds.
  ///
  /// Returns what happened, for sounds and buzzes.
  List<TetrisEvent> update(double dt) {
    if (isGameOver) return const [];
    final step = dt.clamp(0, 0.05);
    if (isGrounded) {
      _lockAccum += step;
      if (_lockAccum >= lockDelaySeconds) return _lock();
      return const [];
    }
    _lockAccum = 0;
    _dropAccum += step;
    final interval = dropInterval;
    while (_dropAccum >= interval &&
        !_collides(_current, _rotation, _x, _y + 1)) {
      _dropAccum -= interval;
      _y++;
      version++;
    }
    return const [];
  }

  List<TetrisEvent> _lock() {
    for (final cell in cells) {
      if (cell.y < 0 || cell.y >= rows) {
        isGameOver = true;
        version++;
        return const [];
      }
      board[cell.y * cols + cell.x] = _current;
    }
    final cleared = _clearLines();
    final events = <TetrisEvent>[TetrisEvent.locked];
    if (cleared == 4) {
      events.add(TetrisEvent.tetris);
    } else if (cleared > 0) {
      events.add(TetrisEvent.lineClear);
    }
    _current = _next;
    _next = _draw();
    _canHold = true;
    _placeAtSpawn();
    return events;
  }

  int _clearLines() {
    const points = [0, 100, 300, 500, 800];
    final kept = <Tetromino?>[];
    var cleared = 0;
    for (var row = 0; row < rows; row++) {
      final slice = board.sublist(row * cols, (row + 1) * cols);
      if (slice.every((cell) => cell != null)) {
        cleared++;
      } else {
        kept.addAll(slice);
      }
    }
    if (cleared == 0) return 0;
    board.setAll(0, [
      ...List<Tetromino?>.filled(cleared * cols, null),
      ...kept,
    ]);
    score += points[cleared] * level;
    lines += cleared;
    return cleared;
  }
}
