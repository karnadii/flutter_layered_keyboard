import 'dart:math' as math;

/// A direction the snake can travel.
enum SnakeDirection {
  /// One cell up.
  up(0, -1),

  /// One cell down.
  down(0, 1),

  /// One cell left.
  left(-1, 0),

  /// One cell right.
  right(1, 0);

  const SnakeDirection(this.dx, this.dy);

  /// The column change of one step in this direction.
  final int dx;

  /// The row change of one step in this direction.
  final int dy;

  /// Whether this direction undoes [other] in a single step.
  bool isOppositeOf(SnakeDirection other) =>
      dx + other.dx == 0 && dy + other.dy == 0;
}

/// What one [SnakeEngine.step] did.
enum SnakeStep {
  /// The snake moved without eating.
  moved,

  /// The snake ate the food and grew.
  ate,

  /// The snake hit a wall or itself; the game is over.
  died,
}

/// One cell of the board, as `(x, y)` with `(0, 0)` at the top left.
typedef SnakeCell = ({int x, int y});

/// The rules of Snake on a grid, with no Flutter dependencies.
///
/// The host owns the timer and the painting; this class only steps the
/// snake. Directions pressed between steps are queued, so two turns made
/// faster than the tick still apply one after the other instead of
/// reversing into the snake's own neck.
class SnakeEngine {
  /// Creates an engine on a [cols] by [rows] board.
  ///
  /// [initialFood] places the first food cell, for tests; otherwise food
  /// is drawn from [random] (a fresh [math.Random] when omitted).
  SnakeEngine({
    this.cols = 17,
    this.rows = 25,
    this.initialLength = 4,
    math.Random? random,
    SnakeCell? initialFood,
  }) : _random = random ?? math.Random(),
       assert(cols >= 10 && rows >= 3, 'the starting snake needs room'),
       assert(
         initialLength >= 1 && initialLength <= cols ~/ 2 - 1,
         'the starting snake must fit left of the head',
       ) {
    reset(initialFood: initialFood);
  }

  /// The board width in cells.
  final int cols;

  /// The board height in cells.
  final int rows;

  /// How many segments the snake starts with; difficulty varies it.
  final int initialLength;

  final math.Random _random;
  final List<SnakeCell> _body = <SnakeCell>[];
  List<SnakeCell> _previousBody = <SnakeCell>[];
  final List<SnakeDirection> _queue = <SnakeDirection>[];

  SnakeDirection _direction = SnakeDirection.right;
  late SnakeCell _food;
  bool _isAlive = true;
  bool _didWin = false;

  /// Points scored by eating; each food is worth 10.
  int score = 0;

  /// How many steps have been taken since [reset].
  int tickCount = 0;

  /// The snake's cells, head first.
  List<SnakeCell> get body => List<SnakeCell>.unmodifiable(_body);

  /// The snake's cells before the last [step], head first.
  ///
  /// The painter interpolates each segment from here to [body], so the
  /// snake glides between cells instead of jumping on every tick.
  List<SnakeCell> get previousBody =>
      List<SnakeCell>.unmodifiable(_previousBody);

  /// The head cell.
  SnakeCell get head => _body.first;

  /// The cell holding the food.
  SnakeCell get food => _food;

  /// The direction the snake is travelling now.
  SnakeDirection get direction => _direction;

  /// Whether the snake is still moving.
  bool get isAlive => _isAlive;

  /// Whether the snake filled the whole board.
  bool get didWin => _didWin;

  /// Starts a new game in the middle of the board, moving right.
  void reset({SnakeCell? initialFood}) {
    final centerY = rows ~/ 2;
    final headX = cols ~/ 2 - 2;
    _body
      ..clear()
      ..addAll([
        for (var i = 0; i < initialLength; i++) (x: headX - i, y: centerY),
      ]);
    _previousBody = List<SnakeCell>.of(_body);
    _queue.clear();
    _direction = SnakeDirection.right;
    score = 0;
    tickCount = 0;
    _isAlive = true;
    _didWin = false;
    _food = initialFood ?? _randomFreeCell();
  }

  /// Queues a turn for a later step, ignoring reversals and repeats.
  void queueDirection(SnakeDirection direction) {
    if (!_isAlive) return;
    final reference = _queue.isEmpty ? _direction : _queue.last;
    if (direction == reference || direction.isOppositeOf(reference)) return;
    if (_queue.length >= 3) return;
    _queue.add(direction);
  }

  /// Advances the snake one cell.
  SnakeStep step() {
    if (!_isAlive) return SnakeStep.died;
    _previousBody = List<SnakeCell>.of(_body);
    tickCount++;
    if (_queue.isNotEmpty) {
      _direction = _queue.removeAt(0);
    }
    final next = (x: head.x + _direction.dx, y: head.y + _direction.dy);
    if (next.x < 0 || next.x >= cols || next.y < 0 || next.y >= rows) {
      _isAlive = false;
      return SnakeStep.died;
    }
    final eats = next == _food;
    // The tail cell frees up on the same step, unless the snake eats.
    final checked = eats ? _body : _body.sublist(0, _body.length - 1);
    if (checked.contains(next)) {
      _isAlive = false;
      return SnakeStep.died;
    }
    _body.insert(0, next);
    if (!eats) {
      _body.removeLast();
      return SnakeStep.moved;
    }
    score += 10;
    if (_body.length == cols * rows) {
      _didWin = true;
      _isAlive = false;
      return SnakeStep.died;
    }
    _food = _randomFreeCell();
    return SnakeStep.ate;
  }

  SnakeCell _randomFreeCell() {
    var cell = head;
    while (_body.contains(cell)) {
      cell = (x: _random.nextInt(cols), y: _random.nextInt(rows));
    }
    return cell;
  }
}
