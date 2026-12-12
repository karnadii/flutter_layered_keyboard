import 'package:material_ui/material_ui.dart';

import 'breakout_engine.dart';
import 'play_frame.dart';

// Only the box primitives: their names (PixelGrid, PixelText) would
// collide with this app's own grid and LCD text helpers.
import 'package:pixel_ui/pixel_ui.dart'
    show PixelBox, PixelCorners, PixelShadow, PixelShapeStyle;

import 'breakout_painter.dart';
import 'snake_engine.dart';
import 'snake_painter.dart';
import 'tetris_engine.dart';
import 'tetris_painter.dart';

/// What the LCD is showing.
enum LayerBoyScreenKind {
  /// The boot logo, shown briefly at power-on.
  boot,

  /// The cartridge menu.
  menu,

  /// Picking a difficulty for the chosen cartridge.
  difficulty,

  /// A game cartridge is inserted.
  playing,
}

/// Which cartridge is inserted.
enum LayerBoyGame {
  /// Snake.
  snake,

  /// Breakout.
  breakout,

  /// Tetris.
  tetris,
}

/// How hard the next run is; each cartridge reads it differently.
enum LayerBoyDifficulty {
  /// Gentle: slower, roomier, more lives.
  easy,

  /// The standard run.
  normal,

  /// Fast and unforgiving.
  hard;

  /// The printed name, as on a difficulty select screen.
  String get label => switch (this) {
    LayerBoyDifficulty.easy => 'EASY',
    LayerBoyDifficulty.normal => 'NORMAL',
    LayerBoyDifficulty.hard => 'HARD',
  };

  /// A one-line summary of this difficulty on [game], for its row.
  String blurbFor(LayerBoyGame game) => switch ((game, this)) {
    (LayerBoyGame.snake, LayerBoyDifficulty.easy) => 'SLOWER - ROOMY',
    (LayerBoyGame.breakout, LayerBoyDifficulty.easy) => '5 LIVES - WIDE',
    (LayerBoyGame.tetris, LayerBoyDifficulty.easy) => 'SLOW GRAVITY',
    (LayerBoyGame.snake, LayerBoyDifficulty.normal) ||
    (LayerBoyGame.breakout, LayerBoyDifficulty.normal) ||
    (LayerBoyGame.tetris, LayerBoyDifficulty.normal) => 'STANDARD',
    (LayerBoyGame.snake, LayerBoyDifficulty.hard) => 'FAST - TIGHT',
    (LayerBoyGame.breakout, LayerBoyDifficulty.hard) => '2 LIVES - FAST',
    (LayerBoyGame.tetris, LayerBoyDifficulty.hard) => 'FAST GRAVITY',
  };
}

/// One cartridge in the menu, as printed on its label.
typedef LayerBoyCartridge = ({String name, bool ready});

/// The cartridges the shell knows about; all three are written.
const List<LayerBoyCartridge> layerBoyCartridges = [
  (name: 'SNAKE', ready: true),
  (name: 'BREAKOUT', ready: true),
  (name: 'TETRIS', ready: true),
];

/// The e-ink palette: paper, two grays and ink. No glow, no color.
const Color _lcdLight = Color(0xFFF4F3EC);
const Color _lcdPaper = Color(0xFFE9E9E0);
const Color _lcdMid = Color(0xFFB9B9AE);
const Color _lcdDark = Color(0xFF55554C);
const Color _lcdDarker = Color(0xFF141412);

/// The handheld's screen: boot logo, cartridge menu and the game, all in
/// black ink on paper, like an e-ink panel.
class LayerBoyScreen extends StatelessWidget {
  /// Creates a screen showing [kind].
  const LayerBoyScreen({
    super.key,
    required this.kind,
    required this.menuIndex,
    required this.menuMessage,
    required this.game,
    required this.engine,
    required this.breakoutEngine,
    required this.tetrisEngine,
    required this.frame,
    required this.snakeProgress,
    required this.snakeWaiting,
    required this.difficulty,
    required this.difficultyIndex,
    required this.pendingGame,
    required this.isPaused,
    required this.isGameOver,
    required this.overlayTitle,
    required this.overlayLines,
    required this.overlayHighlight,
    required this.hiScore,
  });

  /// What to show.
  final LayerBoyScreenKind kind;

  /// The highlighted cartridge in the menu.
  final int menuIndex;

  /// A one-line message under the menu, or null for the key hints.
  final String? menuMessage;

  /// Which cartridge is inserted.
  final LayerBoyGame game;

  /// The running snake game.
  final SnakeEngine engine;

  /// The running breakout game.
  final BreakoutEngine breakoutEngine;

  /// The running tetris game.
  final TetrisEngine tetrisEngine;

  /// Bumped on every game frame; rebuilds the play field only.
  final ValueNotifier<int> frame;

  /// The snake's glide between cells, 0..1, read on every frame bump.
  final ValueNotifier<double> snakeProgress;

  /// Whether Snake is waiting for its first steering input.
  final bool snakeWaiting;

  /// The difficulty the next run starts at.
  final LayerBoyDifficulty difficulty;

  /// The highlighted difficulty row.
  final int difficultyIndex;

  /// The cartridge whose difficulty is being picked.
  final LayerBoyGame pendingGame;

  /// Whether the game is paused.
  final bool isPaused;

  /// Whether the game ended.
  final bool isGameOver;

  /// The pause / game-over panel heading.
  final String overlayTitle;

  /// The pause / game-over panel lines.
  final List<String> overlayLines;

  /// Which overlay line is highlighted, or -1 for none.
  final int overlayHighlight;

  /// The best score this session.
  final int hiScore;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [_lcdLight, _lcdPaper],
        ),
      ),
      child: Stack(
        children: [
          Positioned.fill(child: CustomPaint(painter: _LcdGridPainter())),
          Positioned.fill(
            child: AnimatedSwitcher(
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 150),
              switchInCurve: const _SteppedCurve(4),
              switchOutCurve: const _SteppedCurve(4),
              child: switch (kind) {
                LayerBoyScreenKind.boot => const _BootScreen(
                  key: ValueKey('boot'),
                ),
                LayerBoyScreenKind.menu => _MenuScreen(
                  key: const ValueKey('menu'),
                  menuIndex: menuIndex,
                  menuMessage: menuMessage,
                  difficulty: difficulty,
                ),
                LayerBoyScreenKind.difficulty => _DifficultyScreen(
                  key: const ValueKey('difficulty'),
                  game: pendingGame,
                  difficultyIndex: difficultyIndex,
                ),
                LayerBoyScreenKind.playing => _GameScreen(
                  key: ValueKey(game),
                  game: game,
                  engine: engine,
                  breakoutEngine: breakoutEngine,
                  tetrisEngine: tetrisEngine,
                  frame: frame,
                  snakeProgress: snakeProgress,
                  snakeWaiting: snakeWaiting,
                  difficulty: difficulty,
                  hiScore: hiScore,
                ),
              },
            ),
          ),
          if (kind == LayerBoyScreenKind.playing && (isPaused || isGameOver))
            _OverlayPanel(
              title: overlayTitle,
              lines: overlayLines,
              highlight: overlayHighlight,
            ),
        ],
      ),
    );
  }
}

TextStyle _lcdText(
  Color color,
  double size, {
  FontWeight? weight,
  double? spacing,
}) => TextStyle(
  color: color,
  // Press Start 2P has a single weight; asking for bold would make
  // the engine synthesize one and smear the pixels.
  fontFamily: 'PressStart2P',
  fontSize: size,
  fontWeight: weight == null ? null : FontWeight.w400,
  letterSpacing: spacing,
);

/// An easing curve quantized into [steps] jumps, so decorative
/// motion ticks in 8-bit steps instead of gliding.
class _SteppedCurve extends Curve {
  /// Jumps [steps] times over the animation.
  const _SteppedCurve(this.steps);

  /// How many steps the motion takes.
  final int steps;

  @override
  double transform(double t) => (t * steps).floor() / steps;
}

/// The boot logo dropping in, then settling.
class _BootScreen extends StatelessWidget {
  const _BootScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    return Center(
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: reducedMotion
            ? Duration.zero
            : const Duration(milliseconds: 500),
        curve: const _SteppedCurve(6),
        builder: (context, t, child) => Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, (1 - t) * 14),
            child: child,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'LAYERBOY',
              style: _lcdText(
                _lcdDarker,
                24,
                weight: FontWeight.w800,
                spacing: 3,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'DOT MATRIX HANDHELD',
              style: _lcdText(_lcdDark, 10, spacing: 2),
            ),
          ],
        ),
      ),
    );
  }
}

/// The cartridge menu.
class _MenuScreen extends StatelessWidget {
  const _MenuScreen({
    super.key,
    required this.menuIndex,
    required this.menuMessage,
    required this.difficulty,
  });

  final int menuIndex;
  final String? menuMessage;
  final LayerBoyDifficulty difficulty;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'LAYERBOY',
            style: _lcdText(
              _lcdDarker,
              20,
              weight: FontWeight.w800,
              spacing: 2,
            ),
          ),
          Text('SELECT CARTRIDGE', style: _lcdText(_lcdDark, 10, spacing: 1)),
          Text(
            'DIFFICULTY - ${difficulty.label}',
            style: _lcdText(_lcdDark, 9, spacing: 1),
          ),
          const Spacer(flex: 2),
          for (var i = 0; i < layerBoyCartridges.length; i++) ...[
            _MenuRow(
              name: layerBoyCartridges[i].name,
              rightLabel: layerBoyCartridges[i].ready ? 'READY' : 'NO PAK',
              selected: i == menuIndex,
            ),
            const SizedBox(height: 6),
          ],
          const Spacer(flex: 3),
          Text(
            menuMessage ?? 'A - START    SEL - SHELL',
            style: _lcdText(_lcdDark, 10, spacing: 1),
          ),
        ],
      ),
    );
  }
}

/// One inverted-highlight menu row; the highlighted one inverts.
class _MenuRow extends StatelessWidget {
  const _MenuRow({
    required this.name,
    required this.rightLabel,
    required this.selected,
  });

  final String name;
  final String rightLabel;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final foreground = selected ? _lcdLight : _lcdDarker;
    final labelColor = selected ? _lcdLight : _lcdDark;
    return Semantics(
      button: true,
      selected: selected,
      label: name,
      child: LayoutBuilder(
        builder: (context, constraints) {
          // pixel_ui assumes an integer logical-to-screen scale
          // (x4 by default). Stretching to the raw menu width made
          // it a fractional 3.9dp per pixel, which the rasterizer
          // smeared smooth; snap the row to a whole number of
          // logical pixels at exactly x4 instead.
          final logicalWidth = (constraints.maxWidth / 4).round().clamp(
            40,
            160,
          );
          return PixelBox(
            logicalWidth: logicalWidth,
            logicalHeight: 11,
            width: logicalWidth * 4.0,
            style: PixelShapeStyle(
              corners: PixelCorners.md,
              fillColor: selected ? _lcdDarker : const Color(0x00000000),
            ),
            padding: EdgeInsets.symmetric(
              horizontal: selected ? 12 : 8,
              vertical: 9,
            ),
            child: Row(
              children: [
                Text(
                  selected ? '>' : ' ',
                  style: _lcdText(foreground, 13, weight: FontWeight.w800),
                ),
                const SizedBox(width: 6),
                Text(
                  name,
                  style: _lcdText(
                    foreground,
                    13,
                    weight: FontWeight.w800,
                    spacing: 1,
                  ),
                ),
                const Spacer(),
                Text(rightLabel, style: _lcdText(labelColor, 10, spacing: 1)),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Picking a difficulty for one cartridge before it starts.
class _DifficultyScreen extends StatelessWidget {
  const _DifficultyScreen({
    super.key,
    required this.game,
    required this.difficultyIndex,
  });

  final LayerBoyGame game;
  final int difficultyIndex;

  @override
  Widget build(BuildContext context) {
    final difficulties = LayerBoyDifficulty.values;
    return Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            game.name.toUpperCase(),
            style: _lcdText(
              _lcdDarker,
              20,
              weight: FontWeight.w800,
              spacing: 2,
            ),
          ),
          Text('SELECT DIFFICULTY', style: _lcdText(_lcdDark, 10, spacing: 1)),
          const Spacer(flex: 2),
          for (var i = 0; i < difficulties.length; i++) ...[
            _MenuRow(
              name: difficulties[i].label,
              rightLabel: difficulties[i].blurbFor(game),
              selected: i == difficultyIndex,
            ),
            const SizedBox(height: 6),
          ],
          const Spacer(flex: 3),
          Text(
            'A - START    B - BACK',
            style: _lcdText(_lcdDark, 10, spacing: 1),
          ),
        ],
      ),
    );
  }
}

/// The play field and its score header.
class _GameScreen extends StatelessWidget {
  const _GameScreen({
    super.key,
    required this.game,
    required this.engine,
    required this.breakoutEngine,
    required this.tetrisEngine,
    required this.frame,
    required this.snakeProgress,
    required this.snakeWaiting,
    required this.difficulty,
    required this.hiScore,
  });

  final LayerBoyGame game;
  final SnakeEngine engine;
  final BreakoutEngine breakoutEngine;
  final TetrisEngine tetrisEngine;
  final ValueNotifier<int> frame;
  final ValueNotifier<double> snakeProgress;
  final bool snakeWaiting;
  final LayerBoyDifficulty difficulty;
  final int hiScore;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: frame,
      builder: (context, frameValue, _) {
        final (score, rightLabel) = switch (game) {
          LayerBoyGame.snake => (
            engine.score,
            'HI ${_pad3(engine.score < hiScore ? engine.score : hiScore)}',
          ),
          LayerBoyGame.breakout => (
            breakoutEngine.score,
            'LIVES ${breakoutEngine.lives}',
          ),
          LayerBoyGame.tetris => (
            tetrisEngine.score,
            'LV${tetrisEngine.level} NEXT ${tetrisEngine.next.name.toUpperCase()}',
          ),
        };
        // The second HUD line is fixed-height on every cartridge, so
        // the play frame below it never moves when it changes: Snake
        // waits for a first steering input, Breakout prompts to
        // launch, and Tetris shows the held piece (dimmed once held).
        final (subLabel, subColor) = switch (game) {
          LayerBoyGame.snake =>
            snakeWaiting
                ? ('PRESS A DIRECTION', _lcdDarker)
                : (
                    'LENGTH ${engine.body.length} - ${difficulty.label}',
                    _lcdDark,
                  ),
          LayerBoyGame.breakout =>
            breakoutEngine.state == BreakoutState.ready
                ? ('A - LAUNCH', _lcdDarker)
                : (difficulty.label, _lcdDark),
          LayerBoyGame.tetris => (
            'HOLD ${tetrisEngine.holdPiece?.name.toUpperCase() ?? '--'}',
            tetrisEngine.canHold ? _lcdDarker : _lcdMid,
          ),
        };
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Text(
                        'SCORE ${_pad3(score)}',
                        style: _lcdText(
                          _lcdDarker,
                          11,
                          weight: FontWeight.w800,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        rightLabel,
                        style: _lcdText(_lcdDark, 11, weight: FontWeight.w800),
                      ),
                    ],
                  ),
                  // A hard pixel rule under the score line.
                  Container(
                    height: 2,
                    margin: const EdgeInsets.symmetric(vertical: 3),
                    color: _lcdDarker,
                  ),
                  SizedBox(
                    height: 14,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        subLabel,
                        style: _lcdText(subColor, 9, spacing: 1),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: CustomPaint(
                  painter: switch (game) {
                    LayerBoyGame.snake => SnakePainter(
                      engine,
                      tickCount: engine.tickCount,
                      progress: snakeProgress.value,
                      dark: _lcdDark,
                      darker: _lcdDarker,
                      light: _lcdLight,
                    ),
                    LayerBoyGame.breakout => BreakoutPainter(
                      breakoutEngine,
                      frame: frameValue,
                      dark: _lcdDark,
                      darker: _lcdDarker,
                      mid: _lcdMid,
                    ),
                    LayerBoyGame.tetris => TetrisPainter(
                      tetrisEngine,
                      version: tetrisEngine.version,
                      fallProgress: tetrisEngine.fallProgress,
                      lockProgress: tetrisEngine.lockProgress,
                      dark: _lcdDark,
                      darker: _lcdDarker,
                      mid: _lcdMid,
                      light: _lcdLight,
                    ),
                  },
                  child: const SizedBox.expand(),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

String _pad3(int value) => value.toString().padLeft(3, '0');

/// A dark panel centered on the screen, for pause and game over.
///
/// It pops in over a dimmed field; the highlighted line (the pause
/// menu's cursor row) is bold while the rest sit in mid gray.
class _OverlayPanel extends StatelessWidget {
  const _OverlayPanel({
    required this.title,
    required this.lines,
    required this.highlight,
  });

  final String title;
  final List<String> lines;

  /// The highlighted line index, or -1 for none.
  final int highlight;

  @override
  Widget build(BuildContext context) {
    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    return Positioned.fill(
      child: DecoratedBox(
        decoration: BoxDecoration(color: _lcdDarker.withValues(alpha: 0.18)),
        child: Center(
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: reducedMotion
                ? Duration.zero
                : const Duration(milliseconds: 160),
            curve: const _SteppedCurve(4),
            builder: (context, t, child) => Opacity(
              opacity: t,
              child: Transform.scale(scale: 0.92 + 0.08 * t, child: child),
            ),
            child: PixelBox(
              // A fixed logical panel (64x28, x4 on screen) with
              // stair corners and a hard pixel shadow.
              logicalWidth: 64,
              logicalHeight: 28,
              style: PixelShapeStyle(
                corners: PixelCorners.md,
                fillColor: _lcdDarker.withValues(alpha: 0.92),
                borderColor: _lcdLight,
                borderWidth: 1,
                shadow: PixelShadow.sm(_lcdDarker.withValues(alpha: 0.35)),
              ),
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    style: _lcdText(
                      _lcdLight,
                      16,
                      weight: FontWeight.w800,
                      spacing: 2,
                    ),
                  ),
                  const SizedBox(height: 8),
                  // Lines align on their cursors, not their centers.
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (var i = 0; i < lines.length; i++)
                        Text(
                          lines[i],
                          style: _lcdText(
                            i == highlight ? _lcdLight : _lcdMid,
                            11,
                            weight: i == highlight ? FontWeight.w800 : null,
                            spacing: 1,
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The faint pixel grid of the LCD: one line per virtual pixel of
/// the [lcdPixelColumns]-wide panel, drawn hard-edged.
class _LcdGridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final pixel = size.width / lcdPixelColumns;
    final paint = Paint()
      ..isAntiAlias = false
      ..color = _lcdDarker.withValues(alpha: 0.06)
      ..strokeWidth = pixel * 0.4;
    for (var x = pixel; x < size.width; x += pixel) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (var y = pixel; y < size.height; y += pixel) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(_LcdGridPainter oldDelegate) => false;
}
