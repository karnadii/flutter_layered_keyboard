import 'package:flutter_test/flutter_test.dart';
import 'package:layerboy/breakout_engine.dart';

void main() {
  group('BreakoutEngine', () {
    test('the wall carries a full field of bricks', () {
      final engine = BreakoutEngine();

      expect(engine.bricksAlive, 120);
      expect(engine.ballSpeed, 58);
    });

    test('ball rests on the moving paddle while ready', () {
      final engine = BreakoutEngine();

      engine.update(0.05, 200);

      expect(engine.paddleX, 60);
      expect(engine.ballX, 60);
      expect(engine.ballY, BreakoutEngine.paddleY - BreakoutEngine.ballRadius);
      expect(engine.state, BreakoutState.ready);
    });

    test('launch sends the ball up', () {
      final engine = BreakoutEngine();
      final beforeY = engine.ballY;

      engine.launch();
      engine.update(0.5, 0);

      expect(engine.state, BreakoutState.playing);
      expect(engine.velY, lessThan(0));
      expect(engine.ballY, lessThan(beforeY));
    });

    test('bounces off the left wall', () {
      final engine = BreakoutEngine()
        ..state = BreakoutState.playing
        ..ballX = 3
        ..ballY = 70
        ..velX = -40
        ..velY = -10;

      engine.update(0.1, 0);

      expect(engine.velX, greaterThan(0));
      expect(engine.ballX, greaterThanOrEqualTo(BreakoutEngine.ballRadius));
    });

    test('center paddle hit bounces straight up', () {
      final engine = BreakoutEngine()
        ..state = BreakoutState.playing
        ..ballX = 50
        ..ballY = 124
        ..velX = 0
        ..velY = 60;

      engine.update(0.05, 0);

      expect(engine.velY, lessThan(0));
      expect(engine.velX, closeTo(0, 0.001));
      // Bounced up from the paddle face, then drifted on a substep.
      expect(engine.ballY, lessThan(BreakoutEngine.paddleY));
    });

    test('paddle edge hit angles the ball outward', () {
      final engine = BreakoutEngine()
        ..state = BreakoutState.playing
        ..ballX = 61
        ..ballY = 124
        ..velX = 0
        ..velY = 60;

      engine.update(0.05, 0);

      expect(engine.velX, greaterThan(0));
      expect(engine.velY, lessThan(0));
    });

    test('a brick breaks, scores and bounces the ball back down', () {
      // Start just under the wall's last row, heading up at it, with
      // clear space below so exactly one brick breaks.
      final engine = BreakoutEngine()
        ..state = BreakoutState.playing
        ..ballX = 44
        ..ballY = 94
        ..velX = 0
        ..velY = -58;

      final events = engine.update(0.05, 0);

      expect(events, contains(BreakoutEvent.brickHit));
      expect(engine.brickAt(4, 11), isFalse);
      expect(engine.score, 10);
      expect(engine.velY, greaterThan(0));
    });

    test('losing the ball costs a life and re-seats it', () {
      final engine = BreakoutEngine()
        ..state = BreakoutState.playing
        ..ballX = 50
        ..ballY = 141
        ..velX = 0
        ..velY = 60;

      final events = engine.update(0.05, 0);

      expect(events, contains(BreakoutEvent.lifeLost));
      expect(engine.lives, 2);
      expect(engine.state, BreakoutState.ready);
    });

    test('losing the last ball ends the game', () {
      final engine = BreakoutEngine()
        ..state = BreakoutState.playing
        ..lives = 1
        ..ballX = 50
        ..ballY = 141
        ..velX = 0
        ..velY = 60;

      engine.update(0.05, 0);

      expect(engine.state, BreakoutState.gameOver);
    });

    test('difficulty lives, paddle and speeds apply', () {
      final engine = BreakoutEngine(
        lives: 5,
        paddleFactor: 1.25,
        ballSpeedBase: 48,
        ballSpeedMax: 78,
      );

      expect(engine.lives, 5);
      expect(engine.ballSpeed, 48);
      expect(engine.effectivePaddleWidth, 30);

      engine.update(0.05, 10000);
      expect(
        engine.paddleX,
        BreakoutEngine.fieldWidth - engine.effectivePaddleWidth / 2,
      );
    });

    test('paddle clamps at the field edges', () {
      final engine = BreakoutEngine();

      engine.update(0.05, 10000);

      expect(
        engine.paddleX,
        BreakoutEngine.fieldWidth - BreakoutEngine.paddleWidth / 2,
      );
    });
  });
}
