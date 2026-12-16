import 'package:material_ui/material_ui.dart';

import 'breakout_engine.dart';
import 'play_frame.dart';

// Only the box primitives: their names (PixelGrid, PixelText) would
// collide with this app's own grid and LCD text helpers.
import 'package:pixel_ui/pixel_ui.dart'
    show PixelBox, PixelCorners, PixelShadow, PixelShapeStyle;

import 'breakout_painter.dart';
import 'game2048_engine.dart';
import 'game2048_painter.dart';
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

  /// 2048.
  g2048,
}

/// The printed label of a cartridge, as on its shell.
extension LayerBoyGameLabel on LayerBoyGame {
  /// The cartridge's name for menus and titles.
  String get label => switch (this) {
    LayerBoyGame.snake => 'SNAKE',
    LayerBoyGame.breakout => 'BREAKOUT',
    LayerBoyGame.tetris => 'TETRIS',
    LayerBoyGame.g2048 => '2048',
  };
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
    (LayerBoyGame.g2048, LayerBoyDifficulty.easy) => '2 TILES - CALM',
    (LayerBoyGame.snake, LayerBoyDifficulty.normal) ||
    (LayerBoyGame.breakout, LayerBoyDifficulty.normal) ||
    (LayerBoyGame.tetris, LayerBoyDifficulty.normal) ||
    (LayerBoyGame.g2048, LayerBoyDifficulty.normal) => 'STANDARD',
    (LayerBoyGame.snake, LayerBoyDifficulty.hard) => 'FAST - TIGHT',
    (LayerBoyGame.breakout, LayerBoyDifficulty.hard) => '2 LIVES - FAST',
    (LayerBoyGame.tetris, LayerBoyDifficulty.hard) => 'FAST GRAVITY',
    (LayerBoyGame.g2048, LayerBoyDifficulty.hard) => 'MORE 4S',
  };
}

/// One cartridge in the menu, as printed on its label.
typedef LayerBoyCartridge = ({String name, bool ready});

/// The menu slots: four written cartridges, then two empty slots
/// reserved for future ones. An empty slot is selectable but starts
/// nothing; the shell answers with a denial buzz.
const List<LayerBoyCartridge> layerBoyCartridges = [
  (name: 'SNAKE', ready: true),
  (name: 'BREAKOUT', ready: true),
  (name: 'TETRIS', ready: true),
  (name: '2048', ready: true),
  (name: 'EMPTY SLOT', ready: false),
  (name: 'EMPTY SLOT', ready: false),
];

/// One LCD shade set: gradient light to paper, mid and dark grays,
/// and the darkest ink. Screen themes cycle these; every widget and
/// painter reads its colors from the active palette, so Paper,
/// Dark and Invert are the same UI in different light.
class LayerBoyLcdPalette {
  /// Creates a palette.
  const LayerBoyLcdPalette({
    required this.label,
    required this.light,
    required this.paper,
    required this.mid,
    required this.dark,
    required this.darker,
  });

  /// The printed name, like `SCREEN - DARK`.
  final String label;

  /// The gradient's light end; text on the darkest panels.
  final Color light;

  /// The panel background.
  final Color paper;

  /// The mid gray.
  final Color mid;

  /// The dark gray.
  final Color dark;

  /// The darkest ink: text, borders, heads.
  final Color darker;

  /// Black ink on paper, the original e-ink look.
  static const paperTheme = LayerBoyLcdPalette(
    label: 'PAPER',
    light: Color(0xFFF4F3EC),
    paper: Color(0xFFE9E9E0),
    mid: Color(0xFFB9B9AE),
    dark: Color(0xFF55554C),
    darker: Color(0xFF141412),
  );

  /// A night panel: near-black ground, pale ink.
  static const darkTheme = LayerBoyLcdPalette(
    label: 'DARK',
    light: Color(0xFF30302A),
    paper: Color(0xFF1B1B17),
    mid: Color(0xFF55554C),
    dark: Color(0xFFB9B9AE),
    darker: Color(0xFFE9E9E0),
  );

  /// Full inversion: black ground, white ink, harshest contrast.
  static const invertTheme = LayerBoyLcdPalette(
    label: 'INVERT',
    light: Color(0xFF141412),
    paper: Color(0xFF0B0B0A),
    mid: Color(0xFF55554C),
    dark: Color(0xFFB9B9AE),
    darker: Color(0xFFFFFFFF),
  );
}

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
    required this.engine2048,
    required this.palette,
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

  /// The running 2048 game.
  final Game2048Engine engine2048;

  /// The active LCD shade set.
  final LayerBoyLcdPalette palette;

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

  /// The current cartridge's saved best score.
  final int hiScore;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [palette.light, palette.paper],
        ),
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: CustomPaint(painter: _LcdGridPainter(color: palette.darker)),
          ),
          Positioned.fill(
            child: AnimatedSwitcher(
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 150),
              switchInCurve: const _SteppedCurve(4),
              switchOutCurve: const _SteppedCurve(4),
              child: switch (kind) {
                LayerBoyScreenKind.boot => _BootScreen(
                  key: const ValueKey('boot'),
                  palette: palette,
                ),
                LayerBoyScreenKind.menu => _MenuScreen(
                  key: const ValueKey('menu'),
                  menuIndex: menuIndex,
                  menuMessage: menuMessage,
                  difficulty: difficulty,
                  palette: palette,
                ),
                LayerBoyScreenKind.difficulty => _DifficultyScreen(
                  key: const ValueKey('difficulty'),
                  game: pendingGame,
                  difficultyIndex: difficultyIndex,
                  palette: palette,
                ),
                LayerBoyScreenKind.playing => _GameScreen(
                  key: ValueKey(game),
                  game: game,
                  engine: engine,
                  breakoutEngine: breakoutEngine,
                  tetrisEngine: tetrisEngine,
                  engine2048: engine2048,
                  palette: palette,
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
              palette: palette,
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
  const _BootScreen({super.key, required this.palette});

  final LayerBoyLcdPalette palette;

  @override
  Widget build(BuildContext context) {
    final hasReducedMotion = MediaQuery.disableAnimationsOf(context);
    return Center(
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: hasReducedMotion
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
                palette.darker,
                24,
                weight: FontWeight.w800,
                spacing: 3,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'DOT MATRIX HANDHELD',
              style: _lcdText(palette.dark, 10, spacing: 2),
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
    required this.palette,
  });

  final int menuIndex;
  final String? menuMessage;
  final LayerBoyDifficulty difficulty;
  final LayerBoyLcdPalette palette;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(14),
      child: LayoutBuilder(
        builder: (context, constraints) {
          // Rows are 44dp tall (11 logical px at x4) while they fit;
          // on a short screen they shrink (never below the corner
          // stairs) so all six slots stay on the LCD.
          const fixedHeight = 98.0; // Headers, row gaps and footer.
          final rowLogicalHeight =
              ((constraints.maxHeight - fixedHeight) /
                      (layerBoyCartridges.length * 4))
                  .floor()
                  .clamp(7, 11);
          final rowGap = rowLogicalHeight >= 10 ? 6.0 : 3.0;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'LAYERBOY',
                style: _lcdText(
                  palette.darker,
                  20,
                  weight: FontWeight.w800,
                  spacing: 2,
                ),
              ),
              Text(
                'SELECT CARTRIDGE',
                style: _lcdText(palette.dark, 10, spacing: 1),
              ),
              Text(
                'DIFFICULTY - ${difficulty.label}',
                style: _lcdText(palette.dark, 9, spacing: 1),
              ),
              const Spacer(flex: 2),
              for (var i = 0; i < layerBoyCartridges.length; i++) ...[
                _MenuRow(
                  name: layerBoyCartridges[i].name,
                  rightLabel: layerBoyCartridges[i].ready ? 'READY' : 'NO PAK',
                  selected: i == menuIndex,
                  rowLogicalHeight: rowLogicalHeight,
                  palette: palette,
                ),
                SizedBox(height: rowGap),
              ],
              const Spacer(flex: 3),
              Text(
                menuMessage ?? 'A - START    SEL - SHELL',
                style: _lcdText(palette.dark, 10, spacing: 1),
              ),
            ],
          );
        },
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
    required this.rowLogicalHeight,
    required this.palette,
  });

  final String name;
  final String rightLabel;
  final bool selected;

  /// The row's height in logical pixels; the menu shrinks it on
  /// short screens so every slot stays visible.
  final int rowLogicalHeight;
  final LayerBoyLcdPalette palette;

  @override
  Widget build(BuildContext context) {
    final foreground = selected ? palette.light : palette.darker;
    final labelColor = selected ? palette.light : palette.dark;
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
            logicalHeight: rowLogicalHeight,
            width: logicalWidth * 4.0,
            style: PixelShapeStyle(
              corners: PixelCorners.md,
              fillColor: selected ? palette.darker : const Color(0x00000000),
            ),
            padding: EdgeInsets.symmetric(
              horizontal: selected ? 12 : 8,
              vertical: rowLogicalHeight >= 10
                  ? 9
                  : rowLogicalHeight == 9
                  ? 7
                  : 5,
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
    required this.palette,
  });

  final LayerBoyGame game;
  final int difficultyIndex;
  final LayerBoyLcdPalette palette;

  @override
  Widget build(BuildContext context) {
    final difficulties = LayerBoyDifficulty.values;
    return Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            game.label,
            style: _lcdText(
              palette.darker,
              20,
              weight: FontWeight.w800,
              spacing: 2,
            ),
          ),
          Text(
            'SELECT DIFFICULTY',
            style: _lcdText(palette.dark, 10, spacing: 1),
          ),
          const Spacer(flex: 2),
          for (var i = 0; i < difficulties.length; i++) ...[
            _MenuRow(
              name: difficulties[i].label,
              rightLabel: difficulties[i].blurbFor(game),
              selected: i == difficultyIndex,
              rowLogicalHeight: 11,
              palette: palette,
            ),
            const SizedBox(height: 6),
          ],
          const Spacer(flex: 3),
          Text(
            'A - START    B - BACK',
            style: _lcdText(palette.dark, 10, spacing: 1),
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
    required this.engine2048,
    required this.palette,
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
  final Game2048Engine engine2048;
  final LayerBoyLcdPalette palette;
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
          LayerBoyGame.snake => (engine.score, 'HI ${_pad3(hiScore)}'),
          LayerBoyGame.breakout => (
            breakoutEngine.score,
            'LIVES ${breakoutEngine.lives}',
          ),
          LayerBoyGame.tetris => (
            tetrisEngine.score,
            'LV${tetrisEngine.level} NEXT ${tetrisEngine.next.name.toUpperCase()}',
          ),
          LayerBoyGame.g2048 => (engine2048.score, 'HI ${_pad3(hiScore)}'),
        };
        // The second HUD line is fixed-height on every cartridge, so
        // the play frame below it never moves when it changes: Snake
        // waits for a first steering input, Breakout prompts to
        // launch, and Tetris shows the held piece (dimmed once held).
        final (subLabel, subColor) = switch (game) {
          LayerBoyGame.snake =>
            snakeWaiting
                ? ('PRESS A DIRECTION', palette.darker)
                : (
                    'LENGTH ${engine.body.length} - ${difficulty.label}',
                    palette.dark,
                  ),
          LayerBoyGame.breakout =>
            breakoutEngine.state == BreakoutState.ready
                ? ('A - LAUNCH', palette.darker)
                : (difficulty.label, palette.dark),
          LayerBoyGame.tetris => (
            'HOLD ${tetrisEngine.holdPiece?.name.toUpperCase() ?? '--'}',
            tetrisEngine.canHold ? palette.darker : palette.mid,
          ),
          LayerBoyGame.g2048 => ('SLIDE TO MERGE', palette.dark),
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
                          palette.darker,
                          11,
                          weight: FontWeight.w800,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        rightLabel,
                        style: _lcdText(
                          palette.dark,
                          11,
                          weight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                  // A hard pixel rule under the score line.
                  Container(
                    height: 2,
                    margin: const EdgeInsets.symmetric(vertical: 3),
                    color: palette.darker,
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
                      dark: palette.dark,
                      darker: palette.darker,
                      light: palette.light,
                    ),
                    LayerBoyGame.breakout => BreakoutPainter(
                      breakoutEngine,
                      frame: frameValue,
                      dark: palette.dark,
                      darker: palette.darker,
                      mid: palette.mid,
                    ),
                    LayerBoyGame.tetris => TetrisPainter(
                      tetrisEngine,
                      version: tetrisEngine.version,
                      fallProgress: tetrisEngine.fallProgress,
                      lockProgress: tetrisEngine.lockProgress,
                      dark: palette.dark,
                      darker: palette.darker,
                      mid: palette.mid,
                      light: palette.light,
                    ),
                    LayerBoyGame.g2048 => Game2048Painter(
                      engine2048,
                      version: engine2048.version,
                      dark: palette.dark,
                      darker: palette.darker,
                      mid: palette.mid,
                      light: palette.light,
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
    required this.palette,
  });

  final String title;
  final List<String> lines;
  final LayerBoyLcdPalette palette;

  /// The highlighted line index, or -1 for none.
  final int highlight;

  @override
  Widget build(BuildContext context) {
    final hasReducedMotion = MediaQuery.disableAnimationsOf(context);
    return Positioned.fill(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: palette.darker.withValues(alpha: 0.18),
        ),
        child: Center(
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: hasReducedMotion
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
                fillColor: palette.darker.withValues(alpha: 0.92),
                borderColor: palette.light,
                borderWidth: 1,
                shadow: PixelShadow.sm(palette.darker.withValues(alpha: 0.35)),
              ),
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    style: _lcdText(
                      palette.light,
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
                            i == highlight ? palette.light : palette.mid,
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
  const _LcdGridPainter({required this.color});

  /// The ink color of the grid lines.
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final pixel = size.width / lcdPixelColumns;
    final paint = Paint()
      ..isAntiAlias = false
      ..color = color.withValues(alpha: 0.06)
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
