import 'package:material_ui/material_ui.dart';

import 'breakout_engine.dart';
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
    required this.isPaused,
    required this.isGameOver,
    required this.overlayTitle,
    required this.overlayLines,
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

  /// Whether the game is paused.
  final bool isPaused;

  /// Whether the game ended.
  final bool isGameOver;

  /// The pause / game-over panel heading.
  final String overlayTitle;

  /// The pause / game-over panel lines.
  final List<String> overlayLines;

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
          switch (kind) {
            LayerBoyScreenKind.boot => const _BootScreen(),
            LayerBoyScreenKind.menu => _MenuScreen(
              menuIndex: menuIndex,
              menuMessage: menuMessage,
            ),
            LayerBoyScreenKind.playing => _GameScreen(
              game: game,
              engine: engine,
              breakoutEngine: breakoutEngine,
              tetrisEngine: tetrisEngine,
              frame: frame,
              hiScore: hiScore,
            ),
          },
          if (kind == LayerBoyScreenKind.playing && (isPaused || isGameOver))
            _OverlayPanel(title: overlayTitle, lines: overlayLines),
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
  fontFamily: 'monospace',
  fontSize: size,
  fontWeight: weight,
  letterSpacing: spacing,
);

/// The boot logo dropping in.
class _BootScreen extends StatelessWidget {
  const _BootScreen();

  @override
  Widget build(BuildContext context) {
    return Center(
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
    );
  }
}

/// The cartridge menu.
class _MenuScreen extends StatelessWidget {
  const _MenuScreen({required this.menuIndex, required this.menuMessage});

  final int menuIndex;
  final String? menuMessage;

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
          const Spacer(flex: 2),
          for (var i = 0; i < layerBoyCartridges.length; i++) ...[
            _MenuRow(
              cartridge: layerBoyCartridges[i],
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

/// One cartridge row; the highlighted one inverts.
class _MenuRow extends StatelessWidget {
  const _MenuRow({required this.cartridge, required this.selected});

  final LayerBoyCartridge cartridge;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final foreground = selected ? _lcdLight : _lcdDarker;
    final labelColor = selected ? _lcdLight : _lcdDark;
    return Container(
      color: selected ? _lcdDarker : null,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
      child: Row(
        children: [
          Text(
            selected ? '>' : ' ',
            style: _lcdText(foreground, 13, weight: FontWeight.w800),
          ),
          const SizedBox(width: 6),
          Text(
            cartridge.name,
            style: _lcdText(
              foreground,
              13,
              weight: FontWeight.w800,
              spacing: 1,
            ),
          ),
          const Spacer(),
          Text(
            cartridge.ready ? 'READY' : 'NO PAK',
            style: _lcdText(labelColor, 10, spacing: 1),
          ),
        ],
      ),
    );
  }
}

/// The play field and its score header.
class _GameScreen extends StatelessWidget {
  const _GameScreen({
    required this.game,
    required this.engine,
    required this.breakoutEngine,
    required this.tetrisEngine,
    required this.frame,
    required this.hiScore,
  });

  final LayerBoyGame game;
  final SnakeEngine engine;
  final BreakoutEngine breakoutEngine;
  final TetrisEngine tetrisEngine;
  final ValueNotifier<int> frame;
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
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 0),
              child: Row(
                children: [
                  Text(
                    'SCORE ${_pad3(score)}',
                    style: _lcdText(_lcdDarker, 11, weight: FontWeight.w800),
                  ),
                  const Spacer(),
                  Text(
                    rightLabel,
                    style: _lcdText(_lcdDark, 11, weight: FontWeight.w800),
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
                      dark: _lcdDark,
                      darker: _lcdDarker,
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
                      dark: _lcdDark,
                      darker: _lcdDarker,
                      mid: _lcdMid,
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
class _OverlayPanel extends StatelessWidget {
  const _OverlayPanel({required this.title, required this.lines});

  final String title;
  final List<String> lines;

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: Center(
        child: Container(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 12),
          decoration: BoxDecoration(
            color: _lcdDarker.withValues(alpha: 0.88),
            border: Border.all(color: _lcdLight, width: 2),
          ),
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
              for (final line in lines)
                Text(line, style: _lcdText(_lcdLight, 11, spacing: 1)),
            ],
          ),
        ),
      ),
    );
  }
}

/// The faint pixel grid of the LCD.
class _LcdGridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = _lcdDarker.withValues(alpha: 0.07)
      ..strokeWidth = 1;
    for (var x = 0.0; x <= size.width; x += 6) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (var y = 0.0; y <= size.height; y += 6) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(_LcdGridPainter oldDelegate) => false;
}
