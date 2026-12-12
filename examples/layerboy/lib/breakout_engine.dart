import 'dart:math' as math;

/// What stage a breakout game is in.
enum BreakoutState {
  /// The ball sits on the paddle, waiting to be launched.
  ready,

  /// The ball is in play.
  playing,

  /// All lives are lost.
  gameOver,

  /// Every brick is cleared.
  won,
}

/// Something worth a sound or a buzz during [BreakoutEngine.update].
enum BreakoutEvent {
  /// A brick broke.
  brickHit,

  /// The ball bounced off the paddle.
  paddleHit,

  /// The ball bounced off a wall.
  wallHit,

  /// The ball was lost past the paddle.
  lifeLost,
}

/// The rules of Breakout in a portrait field, with no Flutter
/// dependencies.
///
/// Coordinates are field units: [fieldWidth] by [fieldHeight], origin at
/// the top left, y down. The host owns the frame loop and calls
/// [update] with the elapsed seconds and the paddle's velocity, then
/// paints from the public fields.
class BreakoutEngine {
  /// Creates an engine; difficulty varies the lives, paddle width
  /// ([paddleFactor] times the standard) and ball speeds.
  BreakoutEngine({
    this.lives = 3,
    this.paddleFactor = 1,
    this.ballSpeedBase = 58,
    this.ballSpeedRamp = 1.2,
    this.ballSpeedMax = 94,
  });

  /// Balls left at the start, including the one in play.
  int lives;

  /// The paddle width as a factor of [paddleWidth].
  final double paddleFactor;

  /// The ball speed before any brick breaks, units per second.
  final double ballSpeedBase;

  /// Extra ball speed per brick broken.
  final double ballSpeedRamp;

  /// The fastest the ball ever gets.
  final double ballSpeedMax;

  /// The field width in units.
  static const double fieldWidth = 100;

  /// The field height in units.
  static const double fieldHeight = 140;

  /// The paddle width in units.
  static const double paddleWidth = 24;

  /// The paddle height in units.
  static const double paddleHeight = 3.5;

  /// The paddle's top edge in units from the top.
  static const double paddleY = fieldHeight - 14;

  /// The ball radius in units.
  static const double ballRadius = 2.2;

  /// Bricks across.
  static const int brickCols = 8;

  /// Brick rows.
  static const int brickRows = 5;

  /// Gap between bricks in units.
  static const double brickGap = 1.5;

  /// Side margin of the brick area in units.
  static const double brickMargin = 6;

  /// The brick area's top edge in units from the top.
  static const double brickTop = 14;

  /// One brick's height in units.
  static const double brickHeight = 5;

  /// One brick's width in units.
  static const double brickWidth =
      (fieldWidth - brickMargin * 2 - (brickCols - 1) * brickGap) / brickCols;

  /// The left edge of brick column [col].
  static double brickLeft(int col) =>
      brickMargin + col * (brickWidth + brickGap);

  /// The top edge of brick row [row].
  static double brickTopOf(int row) =>
      brickTop + row * (brickHeight + brickGap);

  /// The paddle center in field units.
  double paddleX = fieldWidth / 2;

  /// The ball center in field units.
  double ballX = fieldWidth / 2;

  /// The ball center in field units.
  double ballY = paddleY - ballRadius;

  /// The ball velocity in units per second.
  double velX = 0;

  /// The ball velocity in units per second.
  double velY = 0;

  /// Points scored; each brick is worth 10.
  int score = 0;

  /// This game's paddle width: [paddleWidth] scaled by difficulty.
  double get effectivePaddleWidth => paddleWidth * paddleFactor;

  /// The current stage.
  BreakoutState state = BreakoutState.ready;

  final List<bool> _bricks = List<bool>.filled(brickCols * brickRows, true);
  final List<({double x, double y})> _trail = <({double x, double y})>[];

  /// Whether brick ([col], [row]) is still standing.
  bool brickAt(int col, int row) => _bricks[row * brickCols + col];

  /// How many bricks are still standing.
  int get bricksAlive => _bricks.where((alive) => alive).length;

  /// The ball's last few positions, oldest first, for a motion trail.
  List<({double x, double y})> get trail =>
      List<({double x, double y})>.unmodifiable(_trail);

  /// The ball's current speed in units per second; rises as bricks break.
  double get ballSpeed {
    final broken = brickCols * brickRows - bricksAlive;
    return math.min(ballSpeedBase + broken * ballSpeedRamp, ballSpeedMax);
  }

  /// Launches a ball resting on the paddle, tilted by [tilt]
  /// (-1..1 across, 0 straight up).
  void launch({double tilt = 0}) {
    if (state != BreakoutState.ready) return;
    final angle = tilt.clamp(-1, 1) * 1.05;
    final speed = ballSpeed;
    velX = math.sin(angle) * speed;
    velY = -math.cos(angle) * speed;
    state = BreakoutState.playing;
    _trail.clear();
  }

  void _rememberBall() {
    _trail.add((x: ballX, y: ballY));
    if (_trail.length > 6) _trail.removeAt(0);
  }

  /// Advances the game by [dt] seconds with the paddle moving at
  /// [paddleVelocity] units per second.
  ///
  /// Returns what happened this step, for sounds and buzzes.
  List<BreakoutEvent> update(double dt, double paddleVelocity) {
    if (state == BreakoutState.gameOver || state == BreakoutState.won) {
      return const [];
    }
    final step = dt.clamp(0, 0.05);
    paddleX = (paddleX + paddleVelocity * step).clamp(
      effectivePaddleWidth / 2,
      fieldWidth - effectivePaddleWidth / 2,
    );
    if (state == BreakoutState.ready) {
      ballX = paddleX;
      ballY = paddleY - ballRadius;
      _trail.clear();
      return const [];
    }

    final events = <BreakoutEvent>[];
    // Two substeps per frame keep a fast ball from tunneling bricks.
    const substeps = 2;
    final h = step / substeps;
    for (var i = 0; i < substeps; i++) {
      final prevX = ballX;
      final prevY = ballY;
      ballX += velX * h;
      ballY += velY * h;

      if (ballX < ballRadius) {
        ballX = ballRadius;
        velX = velX.abs();
        events.add(BreakoutEvent.wallHit);
      } else if (ballX > fieldWidth - ballRadius) {
        ballX = fieldWidth - ballRadius;
        velX = -velX.abs();
        events.add(BreakoutEvent.wallHit);
      }
      if (ballY < ballRadius) {
        ballY = ballRadius;
        velY = velY.abs();
        events.add(BreakoutEvent.wallHit);
      }

      if (ballY > fieldHeight + ballRadius) {
        lives--;
        events.add(BreakoutEvent.lifeLost);
        _trail.clear();
        if (lives <= 0) {
          state = BreakoutState.gameOver;
        } else {
          state = BreakoutState.ready;
          velX = 0;
          velY = 0;
        }
        return events;
      }

      if (velY > 0 && _hitsPaddle()) {
        final offset = ((ballX - paddleX) / (paddleWidth / 2)).clamp(-1, 1);
        final angle = offset * 1.05;
        final speed = ballSpeed;
        velX = math.sin(angle) * speed;
        velY = -math.cos(angle) * speed;
        ballY = paddleY - ballRadius;
        events.add(BreakoutEvent.paddleHit);
        continue;
      }

      if (_hitBrick(prevX, prevY, events)) {
        _normalizeSpeed();
        if (bricksAlive == 0) {
          state = BreakoutState.won;
          _rememberBall();
          return events;
        }
      }
    }
    _rememberBall();
    return events;
  }

  bool _hitsPaddle() {
    if (ballY + ballRadius < paddleY ||
        ballY - ballRadius > paddleY + paddleHeight) {
      return false;
    }
    final half = effectivePaddleWidth / 2 + ballRadius;
    return ballX >= paddleX - half && ballX <= paddleX + half;
  }

  bool _hitBrick(double prevX, double prevY, List<BreakoutEvent> events) {
    for (var row = 0; row < brickRows; row++) {
      for (var col = 0; col < brickCols; col++) {
        if (!brickAt(col, row)) continue;
        final left = brickLeft(col);
        final top = brickTopOf(row);
        final closestX = ballX.clamp(left, left + brickWidth);
        final closestY = ballY.clamp(top, top + brickHeight);
        final dx = ballX - closestX;
        final dy = ballY - closestY;
        if (dx * dx + dy * dy > ballRadius * ballRadius) continue;

        _bricks[row * brickCols + col] = false;
        score += 10;
        events.add(BreakoutEvent.brickHit);
        // Bounce back the way the ball came in, by its previous edge.
        if (prevY + ballRadius <= top) {
          velY = -velY.abs();
        } else if (prevY - ballRadius >= top + brickHeight) {
          velY = velY.abs();
        } else if (prevX + ballRadius <= left) {
          velX = -velX.abs();
        } else if (prevX - ballRadius >= left + brickWidth) {
          velX = velX.abs();
        } else {
          velY = -velY;
        }
        return true;
      }
    }
    return false;
  }

  void _normalizeSpeed() {
    final speed = ballSpeed;
    final magnitude = math.sqrt(velX * velX + velY * velY);
    if (magnitude == 0) return;
    velX *= speed / magnitude;
    velY *= speed / magnitude;
  }
}
