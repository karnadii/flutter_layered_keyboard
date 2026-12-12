import 'dart:async';
import 'dart:math' as math;

import 'package:tetris_engine/tetris_engine.dart' as te;

/// A tetromino kind, as the LayerBoy painter and HUD print it.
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

/// The rules of Tetris, ported on the MIT-licensed `tetris_engine`
/// package (see the README): Guideline SRS rotation with wall kicks,
/// 7-bag, hold, ghost piece and lock delay.
class TetrisEngine {
  /// Creates an engine on a [cols] by [rows] board.
  ///
  /// [dropBaseMs] and [dropMinMs] shape the gravity curve; difficulty
  /// sets them along the guideline bands. The package game is driven
  /// by [update] here, not by its own timers, so the shell's ticker,
  /// pause and slow motion keep controlling time.
  TetrisEngine({
    int cols = 14,
    int rows = 18,
    this.dropBaseMs = 750,
    this.dropMinMs = 90,
    this.lockDelaySeconds = 0.45,
    int? seed,
  }) : _game = te.TetrisGame(
         boardCols: cols,
         boardRows: rows,
         nextQueueSize: 1,
         lockDelay: Duration(milliseconds: (lockDelaySeconds * 1000).round()),
         gravityCurve: (level) => Duration(
           milliseconds: math
               .max(dropBaseMs - (level - 1) * 65, dropMinMs)
               .round(),
         ),
         seed: seed,
       )..useInternalClock = false {
    _game.start();
    _subscription = _game.events.listen(_onPackageEvent);
    version = 1;
  }

  /// Board width in cells.
  int get cols => _game.boardCols;

  /// Board height in cells.
  int get rows => _game.boardRows;

  /// Gravity at level 1 in milliseconds per row.
  final double dropBaseMs;

  /// The fastest gravity ever gets, in milliseconds per row.
  final double dropMinMs;

  /// Seconds a grounded piece rests before locking on this run.
  final double lockDelaySeconds;

  final te.TetrisGame _game;
  late final StreamSubscription<te.TetrisEvent> _subscription;
  final List<TetrisEvent> _pendingEvents = <TetrisEvent>[];

  double _dropAccum = 0;
  double _lockAccum = 0;

  /// Bumped on every visible change.
  int version = 0;

  /// Releases the wrapped game and its event subscription.
  void dispose() {
    unawaited(_subscription.cancel());
    _game.dispose();
  }

  te.GameState get _state => _game.state;

  /// Points scored.
  int get score => _state.scoreState.score;

  /// Lines cleared so far.
  int get lines => _state.levelState.linesCleared;

  /// The current level; rises every ten lines.
  int get level => _state.levelState.level;

  /// Whether the next spawn has no room.
  bool get isGameOver => _state.status == te.TetrisGameStatus.gameOver;

  /// The falling piece kind.
  Tetromino get current => _fromType(_state.activePiece?.type) ?? next;

  /// The piece after [current].
  Tetromino get next {
    final queue = _state.nextQueue;
    return queue.isEmpty
        ? (_fromType(_state.activePiece?.type) ?? Tetromino.i)
        : _fromType(queue.first)!;
  }

  /// The held piece, or null when the hold slot is empty.
  Tetromino? get holdPiece => _fromType(_state.heldPiece?.type);

  /// Whether [hold] will swap the piece: once per falling piece.
  bool get canHold => _state.canHold;

  /// The falling piece's left edge (its anchor column).
  int get x => _state.activePiece?.position.col ?? 0;

  /// The falling piece's top edge (its anchor row).
  int get y => _state.activePiece?.position.row ?? 0;

  /// Where the falling piece would land: its anchor row then.
  int get ghostY => _state.ghostPiece?.position.row ?? y;

  /// The falling piece's cells in board coordinates.
  List<({int x, int y})> get cells => [
    for (final cell in _state.activePiece?.cells ?? const <te.Position>[])
      (x: cell.col, y: cell.row),
  ];

  /// The settled cells, row-major; null is empty.
  List<Tetromino?> get board => [
    for (var row = 0; row < rows; row++)
      for (var col = 0; col < cols; col++) cellAt(col, row),
  ];

  /// The settled cell at ([col], [row]), or null.
  Tetromino? cellAt(int col, int row) {
    final cell = _state.board.cellAt(row, col);
    if (!cell.filled) return null;
    return _fromType(cell.type);
  }

  /// Whether the falling piece cannot move down: its ghost sits on
  /// the same row.
  bool get isGrounded {
    final active = _state.activePiece;
    final ghost = _state.ghostPiece;
    return active != null &&
        ghost != null &&
        ghost.position.row == active.position.row;
  }

  /// How far the piece has fallen toward its next cell, 0..1.
  double get fallProgress {
    if (isGrounded || isGameOver) return 0;
    final interval = _gravitySeconds;
    if (interval <= 0) return 0;
    return (_dropAccum / interval).clamp(0, 1);
  }

  /// How far through its lock delay a grounded piece is, 0..1.
  double get lockProgress =>
      isGrounded ? (_lockAccum / lockDelaySeconds).clamp(0, 1) : 0;

  double get _gravitySeconds => _game.gravityInterval.inMilliseconds / 1000;

  static Tetromino? _fromType(te.TetrominoType? type) =>
      type == null ? null : Tetromino.values[type.index];

  /// A snapshot signature used to spot visible changes.
  String get _signature =>
      '${_state.activePiece}|${_state.scoreState.score}|${_state.board.grid.expand((row) => row).where((c) => c.filled).length}';

  bool _changedSince(String before) {
    final changed = _signature != before;
    if (changed) version++;
    return changed;
  }

  /// Moves the piece one cell sideways; false when blocked.
  bool move(int dx) {
    if (isGameOver) return false;
    final before = _signature;
    if (dx < 0) {
      _game.moveLeft();
    } else if (dx > 0) {
      _game.moveRight();
    }
    final changed = _changedSince(before);
    if (changed && isGrounded) _lockAccum = 0;
    return changed;
  }

  /// One soft-drop step, worth a point; false when grounded.
  bool softDropStep() {
    if (isGameOver || isGrounded) return false;
    final before = _signature;
    _game.softDrop();
    final changed = _changedSince(before);
    if (changed && isGrounded) _lockAccum = 0;
    return changed;
  }

  /// Rotates the piece ([direction] 1 clockwise, -1 counter), with
  /// the package's SRS wall kicks.
  void rotate(int direction) {
    if (isGameOver) return;
    final before = _signature;
    if (direction >= 0) {
      _game.rotateCW();
    } else {
      _game.rotateCCW();
    }
    if (_changedSince(before) && isGrounded) _lockAccum = 0;
  }

  /// Drops the piece to the stack and locks it, two points per cell.
  void hardDrop() {
    if (isGameOver) return;
    final before = _signature;
    _game.hardDrop();
    _changedSince(before);
    _dropAccum = 0;
    _lockAccum = 0;
  }

  /// Swaps the falling piece with the held one, once per drop.
  void hold() {
    if (isGameOver || !canHold) return;
    final before = _signature;
    _game.holdPiece();
    _changedSince(before);
    _dropAccum = 0;
    _lockAccum = 0;
  }

  /// Advances gravity and locking by [dt] seconds.
  ///
  /// Returns what happened, for sounds and buzzes.
  List<TetrisEvent> update(double dt) {
    if (isGameOver) return _drainEvents();
    final step = dt.clamp(0, 0.05);
    if (step <= 0) return _drainEvents();
    if (isGrounded) {
      _lockAccum += step;
      if (_lockAccum >= lockDelaySeconds) {
        final before = _signature;
        _game.lockActivePiece();
        if (_changedSince(before)) {
          _lockAccum = 0;
          _dropAccum = 0;
        }
      }
    } else {
      _lockAccum = 0;
      _dropAccum += step;
      var interval = _gravitySeconds;
      while (interval > 0 && _dropAccum >= interval) {
        _dropAccum -= interval;
        final before = _signature;
        final rowBefore = y;
        _game.applyGravity();
        _changedSince(before);
        if (isGrounded || isGameOver) {
          _lockAccum = 0;
          break;
        }
        // A fresh spawn at the top anchor means the piece locked.
        if (y == 0 && rowBefore > 0) {
          _dropAccum = 0;
          break;
        }
        interval = _gravitySeconds;
      }
    }
    return _drainEvents();
  }

  void _onPackageEvent(te.TetrisEvent event) {
    switch (event.type) {
      case te.TetrisEventType.locked:
        _pendingEvents.add(TetrisEvent.locked);
      case te.TetrisEventType.linesCleared:
        _pendingEvents.add(
          event.lines == 4 ? TetrisEvent.tetris : TetrisEvent.lineClear,
        );
      case te.TetrisEventType.gameOver:
        break;
      default:
        break;
    }
  }

  List<TetrisEvent> _drainEvents() {
    final drained = List<TetrisEvent>.of(_pendingEvents);
    _pendingEvents.clear();
    return drained;
  }
}
