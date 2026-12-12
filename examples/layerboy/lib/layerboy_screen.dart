import 'package:material_ui/material_ui.dart';

import 'snake_engine.dart';
import 'snake_painter.dart';

/// What the LCD is showing.
enum LayerBoyScreenKind {
  /// The boot logo, shown briefly at power-on.
  boot,

  /// The cartridge menu.
  menu,

  /// A game cartridge is inserted.
  playing,
}

/// One cartridge in the menu, as printed on its label.
typedef LayerBoyCartridge = ({String name, bool ready});

/// The cartridges the shell knows about; only Snake is inserted today.
const List<LayerBoyCartridge> layerBoyCartridges = [
  (name: 'SNAKE', ready: true),
  (name: 'BREAKOUT', ready: false),
  (name: 'TETRIS', ready: false),
];

const Color _lcdLight = Color(0xFFE0F8D0);
const Color _lcdMid = Color(0xFF9BBC0F);
const Color _lcdDark = Color(0xFF306230);
const Color _lcdDarker = Color(0xFF0F380F);

/// The handheld's screen: boot logo, cartridge menu and the game, all in
/// the four greens of a dot-matrix LCD.
class LayerBoyScreen extends StatelessWidget {
  /// Creates a screen showing [kind].
  const LayerBoyScreen({
    super.key,
    required this.kind,
    required this.menuIndex,
    required this.menuMessage,
    required this.engine,
    required this.frame,
    required this.isPaused,
    required this.isGameOver,
    required this.didWin,
    required this.hiScore,
  });

  /// What to show.
  final LayerBoyScreenKind kind;

  /// The highlighted cartridge in the menu.
  final int menuIndex;

  /// A one-line message under the menu, or null for the key hints.
  final String? menuMessage;

  /// The running game, when [kind] is [LayerBoyScreenKind.playing].
  final SnakeEngine engine;

  /// Bumped on every game step; rebuilds the play field only.
  final ValueNotifier<int> frame;

  /// Whether the game is paused.
  final bool isPaused;

  /// Whether the game ended.
  final bool isGameOver;

  /// Whether the snake filled the board.
  final bool didWin;

  /// The best score this session.
  final int hiScore;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [_lcdLight, _lcdMid],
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
              engine: engine,
              frame: frame,
              hiScore: hiScore,
            ),
          },
          if (kind == LayerBoyScreenKind.playing && isPaused)
            const _OverlayPanel(
              title: 'PAUSED',
              lines: ['START - RESUME', 'SELECT - EJECT'],
            ),
          if (kind == LayerBoyScreenKind.playing && isGameOver)
            _OverlayPanel(
              title: didWin ? 'YOU WIN!' : 'GAME OVER',
              lines: ['SCORE ${engine.score}', 'A - RETRY   B - EJECT'],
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
    required this.engine,
    required this.frame,
    required this.hiScore,
  });

  final SnakeEngine engine;
  final ValueNotifier<int> frame;
  final int hiScore;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: frame,
      builder: (context, _, _) {
        final score = engine.score < hiScore ? engine.score : hiScore;
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 0),
              child: Row(
                children: [
                  Text(
                    'SCORE ${_pad3(engine.score)}',
                    style: _lcdText(_lcdDarker, 11, weight: FontWeight.w800),
                  ),
                  const Spacer(),
                  Text(
                    'HI ${_pad3(score)}',
                    style: _lcdText(_lcdDark, 11, weight: FontWeight.w800),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: CustomPaint(
                  painter: SnakePainter(
                    engine,
                    tickCount: engine.tickCount,
                    dark: _lcdDark,
                    darker: _lcdDarker,
                  ),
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
      ..color = _lcdDarker.withValues(alpha: 0.1)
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
