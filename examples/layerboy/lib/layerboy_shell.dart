import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/scheduler.dart' show Ticker;
import 'package:flutter/services.dart' show HapticFeedback, SystemNavigator;
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

import 'breakout_engine.dart';
import 'layerboy_layout.dart';
import 'layerboy_screen.dart';
import 'snake_engine.dart';
import 'tetris_engine.dart';

/// The handheld itself: shell, screen and control deck.
///
/// One [LayeredKeyboardController] drives the deck. The shell listens to
/// its custom game inputs and interprets them by what the screen shows:
/// directions navigate the menu or steer the snake, and switching screens
/// switches the controller's layer, like inserting a cartridge.
class LayerBoyShell extends StatefulWidget {
  /// Creates the handheld.
  const LayerBoyShell({super.key});

  @override
  State<LayerBoyShell> createState() => _LayerBoyShellState();
}

class _ShellSkin {
  const _ShellSkin(this.label, this.shell, this.onShell);

  final String label;
  final Color shell;
  final Color onShell;
}

const List<_ShellSkin> _skins = [
  _ShellSkin('MODERN WHITE', Color(0xFFF2F1EC), Color(0xFF1C1C1E)),
  _ShellSkin('DMG GREY', Color(0xFFC5C3BC), Color(0xFF2B2B28)),
  _ShellSkin('ATOMIC PURPLE', Color(0xFF6C4FA1), Color(0xFFF4EFFF)),
];

const Set<String> _directionIds = {'up', 'down', 'left', 'right'};

SnakeDirection? _directionFor(String id) => switch (id) {
  'up' => SnakeDirection.up,
  'down' => SnakeDirection.down,
  'left' => SnakeDirection.left,
  'right' => SnakeDirection.right,
  _ => null,
};

class _LayerBoyShellState extends State<LayerBoyShell>
    with SingleTickerProviderStateMixin {
  late final EmulatedDevices _devices = EmulatedDevices(
    gamepad: const EmulatedGamepadConfig(),
  );
  late final LayeredKeyboardController _controller = LayeredKeyboardController(
    keymap: layerBoyKeymap,
    devices: _devices,
  );
  final _LayerBoyFeedback _feedback = _LayerBoyFeedback();
  final ValueNotifier<int> _frame = ValueNotifier<int>(0);
  final Set<String> _held = <String>{};

  late final Ticker _ticker;
  Duration _lastFrame = Duration.zero;

  SnakeEngine _engine = SnakeEngine();
  BreakoutEngine _breakout = BreakoutEngine();
  TetrisEngine _tetris = TetrisEngine();
  int _tetrisVersionSeen = 0;
  LayerBoyGame _game = LayerBoyGame.snake;
  LayerBoyScreenKind _kind = LayerBoyScreenKind.boot;
  bool _isPaused = false;
  bool _isGameOver = false;
  bool _didWin = false;
  bool _bootChecked = false;
  int _menuIndex = 0;
  int _pauseIndex = 0;
  double _playWidth = 340;
  double _playHeight = 430;
  int _skinIndex = 0;
  int _hiScore = 0;
  String? _menuMessage;
  Timer? _tickTimer;
  Timer? _bootTimer;

  bool get _playingLive =>
      _kind == LayerBoyScreenKind.playing && !_isPaused && !_isGameOver;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onFrame);
    _controller.addKeyEventListener(_onKeyEvent);
    _bootTimer = Timer(const Duration(milliseconds: 800), () {
      if (mounted) setState(() => _kind = LayerBoyScreenKind.menu);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_bootChecked) return;
    _bootChecked = true;
    // Respect reduced motion: skip the boot logo dwell.
    if (MediaQuery.disableAnimationsOf(context)) {
      _bootTimer?.cancel();
      _kind = LayerBoyScreenKind.menu;
    }
  }

  @override
  void dispose() {
    _controller.removeKeyEventListener(_onKeyEvent);
    _controller.dispose();
    _ticker.dispose();
    _devices.dispose();
    _tickTimer?.cancel();
    _bootTimer?.cancel();
    _frame.dispose();
    super.dispose();
  }

  void _onKeyEvent(LayeredKeyboardEvent event) {
    final action = event.effectiveAction;
    if (action is! CustomAction) return;
    final id = action.id;
    switch (event.type) {
      case LayeredKeyboardEventType.keyDown:
        _held.add(id);
        // Releasing or pressing a modifier can change the tick rate.
        _rescheduleTick();
        if (_directionIds.contains(id)) _onDirection(id, fromTap: false);
      case LayeredKeyboardEventType.keyUp:
        _held.remove(id);
        _rescheduleTick();
      case LayeredKeyboardEventType.keyTap:
        // Directions from sensors arrive as taps, not holds: stick-like
        // controls tap their keys (and repeat the tap while held), so a
        // direction is acted on here as well as on keyDown.
        if (_directionIds.contains(id)) {
          _onDirection(id, fromTap: true);
        } else {
          _onTap(id);
        }
      case LayeredKeyboardEventType.keyRepeat:
        if (_directionIds.contains(id)) _onDirection(id, fromTap: false);
      case LayeredKeyboardEventType.keyLongPress:
        break;
    }
  }

  void _onDirection(String id, {required bool fromTap}) {
    if (_kind == LayerBoyScreenKind.menu) {
      // Menus move one step per fresh press; a held direction repeats
      // would skip past the option the player is aiming for.
      if (!fromTap || (id != 'up' && id != 'down')) return;
      final delta = id == 'up' ? -1 : 1;
      final count = layerBoyCartridges.length;
      setState(() {
        _menuIndex = (_menuIndex + delta) % count;
        if (_menuIndex < 0) _menuIndex += count;
        _menuMessage = null;
      });
      return;
    }
    if (_kind == LayerBoyScreenKind.playing && _isPaused) {
      if (!fromTap || (id != 'up' && id != 'down')) return;
      final delta = id == 'up' ? -1 : 1;
      setState(() {
        _pauseIndex = (_pauseIndex + delta) % 3;
        if (_pauseIndex < 0) _pauseIndex += 3;
      });
      return;
    }
    if (!_playingLive) return;
    if (_game == LayerBoyGame.tetris) {
      switch (id) {
        case 'left':
          _tetris.move(-1);
        case 'right':
          _tetris.move(1);
        case 'down':
          _tetris.softDropStep();
        case 'up':
          _tetris.rotate(1);
      }
      return;
    }
    if (_game != LayerBoyGame.snake) return;
    final direction = _directionFor(id);
    if (direction != null) _engine.queueDirection(direction);
  }

  void _onTap(String id) {
    switch (_kind) {
      case LayerBoyScreenKind.boot:
        return;
      case LayerBoyScreenKind.menu:
        if (id == 'a' || id == 'start') {
          _activateMenuCartridge();
        } else if (id == 'select') {
          setState(() {
            _skinIndex = (_skinIndex + 1) % _skins.length;
            _menuMessage = 'SHELL - ${_skins[_skinIndex].label}';
          });
        }
      case LayerBoyScreenKind.playing:
        if (_isGameOver) {
          if (id == 'a' || id == 'start') {
            switch (_game) {
              case LayerBoyGame.snake:
                _startGame();
              case LayerBoyGame.breakout:
                _startBreakout();
              case LayerBoyGame.tetris:
                _startTetris();
            }
          } else if (id == 'b' || id == 'select') {
            _ejectCartridge();
          }
        } else if (_isPaused) {
          if (id == 'a' || id == 'start') {
            _confirmPauseOption();
          } else if (id == 'b') {
            _setPaused(false);
          } else if (id == 'select') {
            _ejectCartridge();
          }
        } else if (id == 'start') {
          _setPaused(true);
        } else if (id == 'select') {
          _ejectCartridge();
        } else if (id == 'a' && _game == LayerBoyGame.breakout) {
          _breakout.launch(tilt: _paddleAxis());
        } else if (_game == LayerBoyGame.tetris) {
          _tetrisAction(id);
        }
    }
  }

  void _activateMenuCartridge() {
    switch (_menuIndex) {
      case 0:
        _startGame();
      case 1:
        _startBreakout();
      case 2:
        _startTetris();
      default:
        _feedback.deny();
        setState(() => _menuMessage = 'NO CARTRIDGE INSERTED');
    }
  }

  /// Tetris buttons: A rotates clockwise, B counter-clockwise,
  /// X holds the piece, Y hard-drops it.
  void _tetrisAction(String id) {
    switch (id) {
      case 'a':
        _tetris.rotate(1);
      case 'b':
        _tetris.rotate(-1);
      case 'x':
        _tetris.hold();
      case 'y':
        _tetris.hardDrop();
      default:
        break;
    }
  }

  void _startGame() {
    _engine = SnakeEngine(random: math.Random());
    _frame.value++;
    setState(() {
      _kind = LayerBoyScreenKind.playing;
      _game = LayerBoyGame.snake;
      _isPaused = false;
      _isGameOver = false;
      _didWin = false;
    });
    _controller.switchLayer('snake');
    _scheduleTick();
  }

  void _startBreakout() {
    _breakout = BreakoutEngine();
    _frame.value++;
    setState(() {
      _kind = LayerBoyScreenKind.playing;
      _game = LayerBoyGame.breakout;
      _isPaused = false;
      _isGameOver = false;
      _didWin = false;
    });
    _controller.switchLayer('breakout');
    _startTicker();
  }

  void _startTetris() {
    // Size the well to the play area's aspect, so it fills the screen
    // instead of sitting in a narrow letterboxed column.
    final aspect = _playHeight > 0 ? _playWidth / _playHeight : 0.7;
    final cols = (20 * aspect).round().clamp(10, 18);
    _tetris = TetrisEngine(cols: cols, rows: 20);
    _tetrisVersionSeen = _tetris.version;
    _frame.value++;
    setState(() {
      _kind = LayerBoyScreenKind.playing;
      _game = LayerBoyGame.tetris;
      _isPaused = false;
      _isGameOver = false;
      _didWin = false;
    });
    _controller.switchLayer('tetris');
    _startTicker();
  }

  void _startTicker() {
    _lastFrame = Duration.zero;
    if (!_ticker.isActive) _ticker.start();
  }

  void _stopTicker() {
    if (_ticker.isActive) _ticker.stop();
  }

  /// The frame loop for the continuous games: Breakout's ball and
  /// Tetris's gravity both step on the display ticker, unlike Snake's
  /// step timer. Tetris only bumps the frame when its version moved,
  /// so the board repaints on changes, not on every vsync.
  void _onFrame(Duration elapsed) {
    if (!_playingLive || _game == LayerBoyGame.snake) return;
    final dt =
        (elapsed - _lastFrame).inMicroseconds / Duration.microsecondsPerSecond;
    _lastFrame = elapsed;
    if (dt <= 0) return;
    final slow = _held.contains('aFn') ? 0.35 : 1.0;
    if (_game == LayerBoyGame.breakout) {
      _frameBreakout(dt * slow);
    } else {
      _frameTetris(dt * slow);
    }
  }

  void _frameBreakout(double dt) {
    final events = _breakout.update(dt, _paddleVelocity());
    _frame.value++;
    for (final event in events) {
      switch (event) {
        case BreakoutEvent.brickHit:
        case BreakoutEvent.paddleHit:
          _feedback.eat();
        case BreakoutEvent.lifeLost:
          _feedback.die();
        case BreakoutEvent.wallHit:
          break;
      }
    }
    if (_breakout.state == BreakoutState.gameOver ||
        _breakout.state == BreakoutState.won) {
      _stopTicker();
      setState(() {
        _isGameOver = true;
        _didWin = _breakout.state == BreakoutState.won;
      });
    }
  }

  void _frameTetris(double dt) {
    final events = _tetris.update(dt);
    // Pad actions between frames also change the version; repaint when
    // it has moved since the last frame we painted.
    if (_tetris.version != _tetrisVersionSeen) {
      _tetrisVersionSeen = _tetris.version;
      _frame.value++;
    }
    for (final event in events) {
      switch (event) {
        case TetrisEvent.locked:
        case TetrisEvent.lineClear:
          _feedback.eat();
        case TetrisEvent.tetris:
          _feedback.die();
      }
    }
    if (_tetris.isGameOver) {
      _stopTicker();
      _feedback.die();
      setState(() => _isGameOver = true);
    }
  }

  /// The paddle axis from the emulated gamepad: either stick's lean, or
  /// the D-pad hat, in -1..1.
  double _paddleAxis() {
    final state = _devices.gamepad?.state.value;
    if (state == null) return 0;
    var axis = 0.0;
    switch (state.hat) {
      case HatSwitchPosition.left:
      case HatSwitchPosition.upLeft:
      case HatSwitchPosition.downLeft:
        axis = -1;
      case HatSwitchPosition.right:
      case HatSwitchPosition.upRight:
      case HatSwitchPosition.downRight:
        axis = 1;
      default:
        break;
    }
    final leftX = state.leftStick.x;
    if (leftX.abs() > 0.12) {
      axis = leftX;
    } else {
      final rightX = state.rightStick.x;
      if (rightX.abs() > 0.12) axis = rightX;
    }
    return axis.clamp(-1, 1);
  }

  double _paddleVelocity() => _paddleAxis() * 120;

  void _ejectCartridge() {
    _tickTimer?.cancel();
    _stopTicker();
    setState(() {
      _kind = LayerBoyScreenKind.menu;
      _isPaused = false;
      _isGameOver = false;
    });
    _controller.switchLayer('menu');
  }

  void _setPaused(bool paused) {
    setState(() {
      _isPaused = paused;
      if (paused) _pauseIndex = 0;
    });
    if (paused) {
      _tickTimer?.cancel();
      _stopTicker();
    } else {
      _scheduleTick();
      if (_game != LayerBoyGame.snake && !_isGameOver) _startTicker();
    }
  }

  /// The highlighted pause-menu option: resume, restart, or end the
  /// game back to the cartridge menu.
  void _confirmPauseOption() {
    switch (_pauseIndex) {
      case 0:
        _setPaused(false);
      case 1:
        switch (_game) {
          case LayerBoyGame.snake:
            _startGame();
          case LayerBoyGame.breakout:
            _startBreakout();
          case LayerBoyGame.tetris:
            _startTetris();
        }
      default:
        _ejectCartridge();
    }
  }

  /// Android Back: pause the game, then end it to the menu, then exit.
  void _handleBack() {
    if (_kind != LayerBoyScreenKind.playing) {
      unawaited(SystemNavigator.pop());
      return;
    }
    if (_isGameOver || _isPaused) {
      _ejectCartridge();
    } else {
      _setPaused(true);
    }
  }

  /// The tick length: quicker as the snake grows, halved while A is held
  /// (boost), stretched while FN+A is held (the fn layer's slow motion).
  Duration get _tickInterval {
    var ms = 170 - (_engine.score ~/ 10) * 7;
    if (ms < 80) ms = 80;
    var factor = 1.0;
    if (_held.contains('aFn')) {
      factor = 1.9;
    } else if (_held.contains('a')) {
      factor = 0.55;
    }
    return Duration(milliseconds: (ms * factor).round());
  }

  void _scheduleTick() {
    _tickTimer?.cancel();
    if (!_playingLive || _game != LayerBoyGame.snake || !_engine.isAlive) {
      return;
    }
    _tickTimer = Timer(_tickInterval, _onTick);
  }

  void _rescheduleTick() {
    if (_playingLive) _scheduleTick();
  }

  void _onTick() {
    if (!mounted || !_playingLive) return;
    final result = _engine.step();
    _frame.value++;
    switch (result) {
      case SnakeStep.moved:
        _scheduleTick();
      case SnakeStep.ate:
        if (_engine.score > _hiScore) _hiScore = _engine.score;
        _feedback.eat();
        _scheduleTick();
      case SnakeStep.died:
        _feedback.die();
        setState(() {
          _isGameOver = true;
          _didWin = _engine.didWin;
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final skin = _skins[_skinIndex];
    return Scaffold(
      body: PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, result) {
          if (!didPop) _handleBack();
        },
        child: LayoutBuilder(
          builder: (context, constraints) {
            // The shell is the whole screen: width-driven deck, and the
            // framed screen taking all the height that leaves.
            final width = constraints.maxWidth;
            final deckHeight = (width - 16) * 7 / 12;
            _playWidth = width - 52;
            // Bezel padding (24) + HUD row (~24) + painter padding (16).
            _playHeight =
                constraints.maxHeight - (10 + 30 + 36 + deckHeight + 24) - 64;
            return _buildDevice(skin, width: width, deckHeight: deckHeight);
          },
        ),
      ),
    );
  }

  Widget _buildDevice(
    _ShellSkin skin, {
    required double width,
    required double deckHeight,
  }) {
    return Container(
      color: skin.shell,
      child: SafeArea(
        child: Column(
          children: [
            const SizedBox(height: 10),
            _buildTopBar(skin),
            _buildBezel(),
            _buildStrip(skin),
            _buildDeck(skin, width: width, height: deckHeight),
            SizedBox(
              height: 24,
              child: Center(
                child: Text(
                  'MODEL LB-01 - DOT MATRIX HANDHELD',
                  style: TextStyle(
                    color: skin.onShell.withValues(alpha: 0.55),
                    fontSize: 8,
                    letterSpacing: 2,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTopBar(_ShellSkin skin) {
    return SizedBox(
      height: 30,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Row(
          children: [
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: _kind == LayerBoyScreenKind.boot
                    ? const Color(0xFF8A8A84)
                    : const Color(0xFFE03A2E),
              ),
            ),
            const SizedBox(width: 6),
            Text(
              'POWER',
              style: TextStyle(
                color: skin.onShell.withValues(alpha: 0.7),
                fontSize: 8,
                letterSpacing: 1.5,
              ),
            ),
            Expanded(
              child: Center(
                child: Text(
                  'LAYERBOY',
                  style: TextStyle(
                    color: skin.onShell,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 4,
                  ),
                ),
              ),
            ),
            Text(
              'LB-01',
              style: TextStyle(
                color: skin.onShell.withValues(alpha: 0.7),
                fontSize: 8,
                letterSpacing: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// The framed screen, expanded to take all height the deck leaves:
  /// the playable matrix grows vertically on tall screens.
  Widget _buildBezel() {
    final overlayTitle = _isGameOver
        ? (_didWin ? 'YOU WIN!' : 'GAME OVER')
        : 'PAUSED';
    final overlayScore = switch (_game) {
      LayerBoyGame.snake => _engine.score,
      LayerBoyGame.breakout => _breakout.score,
      LayerBoyGame.tetris => _tetris.score,
    };
    const pauseOptions = ['RESUME', 'RESTART', 'END GAME'];
    final overlayLines = _isGameOver
        ? ['SCORE $overlayScore', 'A - RETRY   B - EJECT']
        : [
            for (var i = 0; i < pauseOptions.length; i++)
              '${i == _pauseIndex ? '>' : ' '} ${pauseOptions[i]}',
          ];
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFF101012),
            borderRadius: BorderRadius.circular(20),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LayerBoyScreen(
              kind: _kind,
              menuIndex: _menuIndex,
              menuMessage: _menuMessage,
              game: _game,
              engine: _engine,
              breakoutEngine: _breakout,
              tetrisEngine: _tetris,
              frame: _frame,
              isPaused: _isPaused,
              isGameOver: _isGameOver,
              overlayTitle: overlayTitle,
              overlayLines: overlayLines,
              hiScore: _hiScore,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStrip(_ShellSkin skin) {
    return SizedBox(
      height: 36,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Row(
          children: [
            _SpeakerGrille(color: skin.onShell),
            const Spacer(),
            Text(
              'LAYERBOY COLOR',
              style: TextStyle(
                color: skin.onShell.withValues(alpha: 0.65),
                fontSize: 9,
                letterSpacing: 2,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDeck(
    _ShellSkin skin, {
    required double width,
    required double height,
  }) {
    return SizedBox(
      width: width,
      height: height,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: LayeredKeyboard(
          controller: _controller,
          theme: layerBoyDeckTheme(skin.shell),
          width: width - 16,
          height: height,
          feedback: _feedback,
          showPressPopups: false,
          showKeyHints: false,
        ),
      ),
    );
  }
}

/// The speaker slits printed on the shell.
class _SpeakerGrille extends StatelessWidget {
  const _SpeakerGrille({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var row = 0; row < 3; row++)
          Padding(
            padding: EdgeInsets.only(bottom: row < 2 ? 3 : 0),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < 6; i++)
                  Container(
                    width: 11,
                    height: 2.5,
                    margin: EdgeInsets.only(right: i < 5 ? 3 : 0),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.5),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Key-press haptics through the package default, plus game answers.
class _LayerBoyFeedback implements KeyboardFeedback {
  static const KeyboardHapticFeedback _delegate = KeyboardHapticFeedback();

  @override
  void perform(KeyboardFeedbackEvent event) => _delegate.perform(event);

  /// A tick for eating.
  void eat() {
    unawaited(HapticFeedback.selectionClick().catchError((Object _) {}));
  }

  /// A thud for dying, and a short denial buzz for an empty slot.
  void die() {
    unawaited(HapticFeedback.vibrate().catchError((Object _) {}));
  }

  /// A short denial buzz for an empty cartridge slot.
  void deny() => die();
}
