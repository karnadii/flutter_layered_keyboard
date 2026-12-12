import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/scheduler.dart' show Ticker;
import 'package:flutter/services.dart' show HapticFeedback, SystemNavigator;

import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'breakout_engine.dart';
import 'game2048_engine.dart';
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

/// The screen's shade sets, cycled with FN+Select.
const List<LayerBoyLcdPalette> _lcdPalettes = [
  LayerBoyLcdPalette.paperTheme,
  LayerBoyLcdPalette.darkTheme,
  LayerBoyLcdPalette.invertTheme,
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
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final EmulatedDevices _devices = EmulatedDevices(
    gamepad: const EmulatedGamepadConfig(),
  );
  late final LayeredKeyboardController _controller = LayeredKeyboardController(
    keymap: layerBoyKeymap,
    devices: _devices,
  );

  /// The landscape split decks: the same layers over the left and
  /// right grip layouts, sharing the devices (so Breakout's gamepad
  /// state is one) and kept on the same layer by [_switchAllLayers].
  late final LayeredKeyboardController _controllerLeft =
      LayeredKeyboardController(keymap: layerBoyKeymapLeft, devices: _devices);
  late final LayeredKeyboardController _controllerRight =
      LayeredKeyboardController(keymap: layerBoyKeymapRight, devices: _devices);

  void _switchAllLayers(String name) {
    _controller.switchLayer(name);
    _controllerLeft.switchLayer(name);
    _controllerRight.switchLayer(name);
  }

  final _LayerBoyFeedback _feedback = _LayerBoyFeedback();
  final ValueNotifier<int> _frame = ValueNotifier<int>(0);
  final ValueNotifier<double> _snakeProgress = ValueNotifier<double>(0);
  final Set<String> _held = <String>{};

  late final Ticker _ticker;
  Duration _lastFrame = Duration.zero;

  SnakeEngine _engine = SnakeEngine();
  BreakoutEngine _breakout = BreakoutEngine();
  TetrisEngine _tetris = TetrisEngine();
  Game2048Engine _engine2048 = Game2048Engine();
  bool _won2048 = false;
  bool _snakeStarted = false;
  double _snakeAccum = 0;
  double _snakeSpeedFactor = 1;
  LayerBoyGame _game = LayerBoyGame.snake;
  LayerBoyScreenKind _kind = LayerBoyScreenKind.boot;
  bool _isPaused = false;
  bool _isGameOver = false;
  bool _didWin = false;
  bool _bootChecked = false;
  int _menuIndex = 0;
  int _pauseIndex = 0;
  int _pausePadDir = 0;
  double _playWidth = 340;
  double _playHeight = 430;
  int _skinIndex = 0;
  int _difficultyIndex = 1;
  LayerBoyGame _pendingGame = LayerBoyGame.snake;

  LayerBoyDifficulty get _difficulty =>
      LayerBoyDifficulty.values[_difficultyIndex];
  final Map<LayerBoyGame, int> _hiScores = {
    for (final game in LayerBoyGame.values) game: 0,
  };
  SharedPreferences? _prefs;
  int _screenThemeIndex = 0;
  bool? _forceLandscape;
  bool _isLandscape = false;
  String? _menuMessage;
  Timer? _bootTimer;

  bool get _playingLive =>
      _kind == LayerBoyScreenKind.playing && !_isPaused && !_isGameOver;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onFrame);
    _controller.addKeyEventListener(_onKeyEvent);
    _controllerLeft.addKeyEventListener(_onKeyEvent);
    _controllerRight.addKeyEventListener(_onKeyEvent);
    _devices.gamepad?.state.addListener(_onGamepadStateChanged);
    WidgetsBinding.instance.addObserver(this);
    _bootTimer = Timer(const Duration(milliseconds: 800), _finishBoot);
    unawaited(_loadHiScores());
  }

  String _hiKey(LayerBoyGame game) => switch (game) {
    LayerBoyGame.snake => 'hi_snake',
    LayerBoyGame.breakout => 'hi_breakout',
    LayerBoyGame.tetris => 'hi_tetris',
    LayerBoyGame.g2048 => 'hi_2048',
  };

  /// Loads the saved best scores; unavailable storage (tests, web
  /// without a store) just leaves the session scores at zero.
  Future<void> _loadHiScores() async {
    try {
      _prefs = await SharedPreferences.getInstance();
    } catch (_) {
      _prefs = null;
      return;
    }
    if (!mounted) return;
    setState(() {
      for (final game in LayerBoyGame.values) {
        _hiScores[game] = _prefs!.getInt(_hiKey(game)) ?? 0;
      }
    });
  }

  /// Records [score] for the current game when it beats the saved
  /// best, persisting the new best right away.
  void _recordScore(int score) {
    if (score <= (_hiScores[_game] ?? 0)) return;
    _hiScores[_game] = score;
    final prefs = _prefs;
    if (prefs != null) unawaited(prefs.setInt(_hiKey(_game), score));
  }

  /// Cycles the screen's shade set (Paper, Dark, Invert).
  void _cycleScreenTheme() {
    setState(() {
      _screenThemeIndex = (_screenThemeIndex + 1) % _lcdPalettes.length;
      if (_kind == LayerBoyScreenKind.menu) {
        _menuMessage = 'SCREEN - ${_lcdPalettes[_screenThemeIndex].label}';
      }
    });
  }

  /// Leaves the boot logo for the cartridge menu.
  void _finishBoot() {
    _bootTimer?.cancel();
    if (!mounted) return;
    setState(() => _kind = LayerBoyScreenKind.menu);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // A game left running in the background would be lost unattended:
    // backgrounding the app pauses it, like pressing Start.
    if ((state == AppLifecycleState.paused ||
            state == AppLifecycleState.hidden) &&
        _playingLive) {
      _setPaused(true);
    }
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
    WidgetsBinding.instance.removeObserver(this);
    _devices.gamepad?.state.removeListener(_onGamepadStateChanged);
    _controller.removeKeyEventListener(_onKeyEvent);
    _controllerLeft.removeKeyEventListener(_onKeyEvent);
    _controllerRight.removeKeyEventListener(_onKeyEvent);
    _controller.dispose();
    _controllerLeft.dispose();
    _controllerRight.dispose();
    _ticker.dispose();
    _devices.dispose();
    _bootTimer?.cancel();
    _tetris.dispose();
    _frame.dispose();
    _snakeProgress.dispose();
    super.dispose();
  }

  void _onKeyEvent(LayeredKeyboardEvent event) {
    final action = event.effectiveAction;
    // The FN key itself is a momentary-layer action, not a custom
    // one, so track it here for the FN chords (FN+Select theme,
    // FN+Start orientation).
    if (action is LayerMomentaryAction && action.layerName == 'fn') {
      switch (event.type) {
        case LayeredKeyboardEventType.keyDown:
          _held.add('fn');
        case LayeredKeyboardEventType.keyUp:
          _held.remove('fn');
        default:
          break;
      }
      return;
    }
    if (action is! CustomAction) return;
    final id = action.id;
    switch (event.type) {
      case LayeredKeyboardEventType.keyDown:
        _held.add(id);
        if (_directionIds.contains(id)) _onDirection(id, fromTap: false);
      case LayeredKeyboardEventType.keyUp:
        _held.remove(id);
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

  /// Breakout binds the deck to the emulated gamepad, so its pause
  /// menu never sees the custom up/down actions other cartridges
  /// navigate with. While paused, translate fresh hat/stick
  /// directions into menu steps instead (one step per press: only
  /// the entry edge into a direction counts).
  void _onGamepadStateChanged() {
    if (!(_kind == LayerBoyScreenKind.playing && _isPaused)) {
      _pausePadDir = 0;
      return;
    }
    final state = _devices.gamepad?.state.value;
    if (state == null) return;
    var dir = 0;
    switch (state.hat) {
      case HatSwitchPosition.up ||
          HatSwitchPosition.upLeft ||
          HatSwitchPosition.upRight:
        dir = -1;
      case HatSwitchPosition.down ||
          HatSwitchPosition.downLeft ||
          HatSwitchPosition.downRight:
        dir = 1;
      default:
        break;
    }
    if (dir == 0) {
      final y = state.leftStick.y.abs() >= state.rightStick.y.abs()
          ? state.leftStick.y
          : state.rightStick.y;
      if (y < -0.4) {
        dir = -1;
      } else if (y > 0.4) {
        dir = 1;
      }
    }
    if (dir == 0 || dir == _pausePadDir) {
      _pausePadDir = dir;
      return;
    }
    _pausePadDir = dir;
    _onDirection(dir < 0 ? 'up' : 'down', fromTap: true);
  }

  void _onDirection(String id, {required bool fromTap}) {
    if (_kind == LayerBoyScreenKind.boot) {
      _finishBoot();
      return;
    }
    if (_kind == LayerBoyScreenKind.difficulty) {
      if (!fromTap || (id != 'up' && id != 'down')) return;
      final delta = id == 'up' ? -1 : 1;
      setState(() {
        _difficultyIndex = (_difficultyIndex + delta) % 3;
        if (_difficultyIndex < 0) _difficultyIndex += 3;
      });
      return;
    }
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
      // Clamped, not wrapped: shaking the D-pad up from RESUME must
      // never land on the destructive END GAME option.
      setState(() => _pauseIndex = (_pauseIndex + delta).clamp(0, 2));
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
    if (_game == LayerBoyGame.g2048) {
      final direction = switch (id) {
        'up' => Game2048Direction.up,
        'down' => Game2048Direction.down,
        'left' => Game2048Direction.left,
        'right' => Game2048Direction.right,
        _ => null,
      };
      if (direction != null && _engine2048.move(direction)) {
        _recordScore(_engine2048.score);
        if (_engine2048.lastGain > 0) _feedback.eat();
        if (_engine2048.didWin && !_won2048) {
          _won2048 = true;
          _feedback.celebrate();
        }
        _frame.value++;
        if (_engine2048.isGameOver) {
          _feedback.die();
          setState(() => _isGameOver = true);
        }
      }
      return;
    }
    if (_game != LayerBoyGame.snake) return;
    if (!_snakeStarted) {
      // The cartridge waits, READY on screen, for the first steering
      // input: the run begins when the player says so, not before.
      setState(() => _snakeStarted = true);
      _snakeAccum = 0;
      _snakeProgress.value = 0;
    }
    final direction = _directionFor(id);
    if (direction != null) _engine.queueDirection(direction);
    if (!_ticker.isActive) _startTicker();
  }

  /// Flips between portrait and landscape layouts (FN+Start).
  void _toggleLandscape() {
    setState(() {
      _forceLandscape = !_isLandscape;
      if (_kind == LayerBoyScreenKind.menu) {
        _menuMessage =
            'ORIENTATION - ${_forceLandscape! ? 'LANDSCAPE' : 'PORTRAIT'}';
      }
    });
  }

  void _onTap(String id) {
    // FN chords, in every screen: FN+Select cycles the screen
    // theme, FN+Start flips the orientation.
    if (_kind != LayerBoyScreenKind.boot && _held.contains('fn')) {
      if (id == 'select') {
        _cycleScreenTheme();
        return;
      }
      if (id == 'start') {
        _toggleLandscape();
        return;
      }
    }
    switch (_kind) {
      case LayerBoyScreenKind.boot:
        _finishBoot();
        return;
      case LayerBoyScreenKind.difficulty:
        if (id == 'a' || id == 'start') {
          _startPendingGame();
        } else if (id == 'b' || id == 'select') {
          setState(() => _kind = LayerBoyScreenKind.menu);
        }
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
              case LayerBoyGame.g2048:
                _start2048();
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
        } else if (id == 'b' && _game == LayerBoyGame.breakout) {
          _breakout.launch(tilt: _paddleAxis());
        } else if (id == 'b' &&
            (_game == LayerBoyGame.snake || _game == LayerBoyGame.g2048)) {
          _setPaused(true);
        } else if (_game == LayerBoyGame.tetris) {
          _tetrisAction(id);
        }
    }
  }

  /// A cartridge chosen in the menu: ask how hard the run is first.
  void _activateMenuCartridge() {
    switch (_menuIndex) {
      case 0:
        _pendingGame = LayerBoyGame.snake;
      case 1:
        _pendingGame = LayerBoyGame.breakout;
      case 2:
        _pendingGame = LayerBoyGame.tetris;
      case 3:
        _pendingGame = LayerBoyGame.g2048;
      default:
        _feedback.deny();
        setState(() => _menuMessage = 'NO CARTRIDGE INSERTED');
        return;
    }
    setState(() => _kind = LayerBoyScreenKind.difficulty);
  }

  /// Starts the cartridge picked in the menu, at the picked difficulty.
  void _startPendingGame() {
    switch (_pendingGame) {
      case LayerBoyGame.snake:
        _startGame();
      case LayerBoyGame.breakout:
        _startBreakout();
      case LayerBoyGame.tetris:
        _startTetris();
      case LayerBoyGame.g2048:
        _start2048();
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
    // Difficulty sizes the board, the starting snake and the pace.
    final (cols, rows, length, speed) = switch (_difficulty) {
      LayerBoyDifficulty.easy => (14, 21, 3, 1.35),
      LayerBoyDifficulty.normal => (17, 25, 4, 1.0),
      LayerBoyDifficulty.hard => (20, 29, 5, 0.78),
    };
    _snakeSpeedFactor = speed;
    _engine = SnakeEngine(
      cols: cols,
      rows: rows,
      initialLength: length,
      random: math.Random(),
    );
    _snakeStarted = false;
    _snakeAccum = 0;
    _snakeProgress.value = 0;
    _frame.value++;
    setState(() {
      _kind = LayerBoyScreenKind.playing;
      _game = LayerBoyGame.snake;
      _isPaused = false;
      _isGameOver = false;
      _didWin = false;
    });
    _switchAllLayers('snake');
  }

  void _startBreakout() {
    // Difficulty trades lives and paddle width against ball speed.
    final (lives, paddle, base, maxSpeed) = switch (_difficulty) {
      LayerBoyDifficulty.easy => (5, 1.25, 48.0, 78.0),
      LayerBoyDifficulty.normal => (3, 1.0, 58.0, 94.0),
      LayerBoyDifficulty.hard => (2, 0.82, 68.0, 112.0),
    };
    _breakout = BreakoutEngine(
      lives: lives,
      paddleFactor: paddle,
      ballSpeedBase: base,
      ballSpeedMax: maxSpeed,
    );
    _frame.value++;
    setState(() {
      _kind = LayerBoyScreenKind.playing;
      _game = LayerBoyGame.breakout;
      _isPaused = false;
      _isGameOver = false;
      _didWin = false;
    });
    _switchAllLayers('breakout');
    _startTicker();
  }

  void _startTetris() {
    // Size the well to the play area's aspect, so it fills the screen
    // instead of sitting in a narrow letterboxed column.
    final aspect = _playHeight > 0 ? _playWidth / _playHeight : 0.7;
    final cols = (20 * aspect).round().clamp(10, 18);
    // Difficulty follows the guideline gravity curve's early levels:
    // about a second a row easy, a third of a second faster hard.
    final (dropBase, dropMin, lock) = switch (_difficulty) {
      LayerBoyDifficulty.easy => (1000.0, 150.0, 0.55),
      LayerBoyDifficulty.normal => (750.0, 90.0, 0.45),
      LayerBoyDifficulty.hard => (550.0, 70.0, 0.38),
    };
    _tetris.dispose();
    _tetris = TetrisEngine(
      cols: cols,
      rows: 20,
      dropBaseMs: dropBase,
      dropMinMs: dropMin,
      lockDelaySeconds: lock,
    );
    _frame.value++;
    setState(() {
      _kind = LayerBoyScreenKind.playing;
      _game = LayerBoyGame.tetris;
      _isPaused = false;
      _isGameOver = false;
      _didWin = false;
    });
    _switchAllLayers('tetris');
    _startTicker();
  }

  void _start2048() {
    // Difficulty changes how often 4s spawn and how crowded the
    // opening board is. Slides are instant events from the pad, so
    // no ticker runs for this cartridge.
    final (fourChance, initialTiles) = switch (_difficulty) {
      LayerBoyDifficulty.easy => (0.05, 2),
      LayerBoyDifficulty.normal => (0.1, 2),
      LayerBoyDifficulty.hard => (0.2, 3),
    };
    _engine2048 = Game2048Engine(
      fourChance: fourChance,
      initialTiles: initialTiles,
      random: math.Random(),
    );
    _won2048 = false;
    _frame.value++;
    setState(() {
      _kind = LayerBoyScreenKind.playing;
      _game = LayerBoyGame.g2048;
      _isPaused = false;
      _isGameOver = false;
      _didWin = false;
    });
    _switchAllLayers('2048');
  }

  void _startTicker() {
    _lastFrame = Duration.zero;
    if (!_ticker.isActive) _ticker.start();
  }

  void _stopTicker() {
    if (_ticker.isActive) _ticker.stop();
  }

  /// The frame loop shared by all three games: the display ticker
  /// steps Breakout's ball and Tetris's gravity directly, and carries
  /// Snake's accumulator, which lands a grid step whenever a tick's
  /// worth of time has passed and glides between steps.
  void _onFrame(Duration elapsed) {
    if (!_playingLive) return;
    final dt =
        (elapsed - _lastFrame).inMicroseconds / Duration.microsecondsPerSecond;
    _lastFrame = elapsed;
    if (dt <= 0) return;
    final slow = _held.contains('aFn') ? 0.35 : 1.0;
    switch (_game) {
      case LayerBoyGame.snake:
        _frameSnake(dt);
      case LayerBoyGame.breakout:
        _frameBreakout(dt * slow);
      case LayerBoyGame.tetris:
        _frameTetris(dt * slow);
      case LayerBoyGame.g2048:
        break;
    }
  }

  /// Advances Snake by [dt] seconds: steps the grid when a tick is
  /// due, and always publishes the glide progress for the painter.
  void _frameSnake(double dt) {
    if (!_snakeStarted) return;
    _snakeAccum += dt;
    var interval = _snakeIntervalSeconds;
    while (_snakeAccum >= interval) {
      _snakeAccum -= interval;
      final result = _engine.step();
      switch (result) {
        case SnakeStep.moved:
          break;
        case SnakeStep.ate:
          _recordScore(_engine.score);
          _feedback.eat();
        case SnakeStep.died:
          _snakeProgress.value = 0;
          if (_engine.didWin) {
            _feedback.celebrate();
          } else {
            _feedback.die();
          }
          _stopTicker();
          setState(() {
            _isGameOver = true;
            _didWin = _engine.didWin;
          });
          _frame.value++;
          return;
      }
      // Eating changes the tick length; recompute before the next due
      // step so a long frame lands the right number of steps.
      interval = _snakeIntervalSeconds;
    }
    _snakeProgress.value = (_snakeAccum / interval).clamp(0.0, 1.0);
    _frame.value++;
  }

  void _frameBreakout(double dt) {
    final events = _breakout.update(dt, _paddleVelocity());
    _recordScore(_breakout.score);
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
      if (_breakout.state == BreakoutState.won) _feedback.celebrate();
      _stopTicker();
      setState(() {
        _isGameOver = true;
        _didWin = _breakout.state == BreakoutState.won;
      });
    }
  }

  void _frameTetris(double dt) {
    final events = _tetris.update(dt);
    _recordScore(_tetris.score);
    // Every frame repaints: the falling piece glides between cells,
    // so the painter needs a fresh fall progress each vsync.
    _frame.value++;
    for (final event in events) {
      switch (event) {
        case TetrisEvent.locked:
        case TetrisEvent.lineClear:
          _feedback.eat();
        case TetrisEvent.tetris:
          _feedback.celebrate();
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
    _stopTicker();
    _snakeStarted = false;
    _snakeProgress.value = 0;
    setState(() {
      _kind = LayerBoyScreenKind.menu;
      _isPaused = false;
      _isGameOver = false;
    });
    _switchAllLayers('menu');
  }

  void _setPaused(bool paused) {
    setState(() {
      _isPaused = paused;
      if (paused) {
        _pauseIndex = 0;
        _pausePadDir = 0;
      }
    });
    if (paused) {
      _stopTicker();
    } else if (_game == LayerBoyGame.snake) {
      if (_snakeStarted) _startTicker();
    } else if (!_isGameOver && _game != LayerBoyGame.g2048) {
      _startTicker();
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
          case LayerBoyGame.g2048:
            _start2048();
        }
      default:
        _ejectCartridge();
    }
  }

  /// Android Back: pause the game, then end it to the menu, then exit.
  void _handleBack() {
    if (_kind == LayerBoyScreenKind.difficulty) {
      setState(() => _kind = LayerBoyScreenKind.menu);
      return;
    }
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

  /// The tick length in seconds: quicker as the snake grows, halved
  /// while A is held (boost), stretched while FN+A is held (the fn
  /// layer's slow motion). Read every frame, so pressing or releasing
  /// a modifier changes the pace immediately, with no rescheduling.
  double get _snakeIntervalSeconds {
    var ms = 170 - (_engine.score ~/ 10) * 7;
    if (ms < 80) ms = 80;
    var factor = 1.0;
    if (_held.contains('aFn')) {
      factor = 1.9;
    } else if (_held.contains('a')) {
      factor = 0.55;
    }
    return ms * factor * _snakeSpeedFactor / 1000;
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
            final height = constraints.maxHeight;
            final landscape = _forceLandscape ?? width > height;
            _isLandscape = landscape;
            if (landscape) {
              // Split grips, screen in the middle: each grip panel
              // is at most 210dp wide and fits its 6x9 canvas in the
              // available height.
              final availH = height - 64;
              final panelW = math.min(210.0, availH * 2 / 3);
              _playWidth = width - panelW * 2 - 68;
              _playHeight = math.max(50.0, height - 185);
              return _buildDeviceLandscape(skin, panelWidth: panelW);
            }
            final deckHeight = (width - 16) * 7 / 12;
            // The painter's own width: screen width minus its padding.
            _playWidth = width - 68;
            // Bezel padding (24) + two-line HUD with rule (~46) + painter padding (16).
            _playHeight =
                constraints.maxHeight - (10 + 30 + 36 + deckHeight + 24) - 86;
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
    return AnimatedContainer(
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 200),
      curve: Curves.easeOut,
      color: skin.shell,
      child: SafeArea(
        child: Column(
          children: [
            const SizedBox(height: 10),
            _buildTopBar(skin),
            _buildBezel(),
            _buildStrip(skin),
            _buildDeck(
              skin,
              controller: _controller,
              width: width,
              height: deckHeight,
            ),
            _buildModelLine(skin),
          ],
        ),
      ),
    );
  }

  /// The landscape shell, held like a split-controller handheld:
  /// left grip (stick over D-pad) on the left edge, right grip (face
  /// buttons over stick) on the right edge, and the framed screen
  /// clamped in the middle where both thumbs can reach the sides.
  Widget _buildDeviceLandscape(_ShellSkin skin, {required double panelWidth}) {
    Widget grip(LayeredKeyboardController controller) => SizedBox(
      width: panelWidth,
      child: Center(
        child: _buildDeck(
          skin,
          controller: controller,
          width: panelWidth,
          height: (panelWidth - 16) * 1.5,
        ),
      ),
    );
    return AnimatedContainer(
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 200),
      curve: Curves.easeOut,
      color: skin.shell,
      child: SafeArea(
        child: Column(
          children: [
            const SizedBox(height: 10),
            _buildTopBar(skin),
            Expanded(
              child: Row(
                children: [
                  grip(_controllerLeft),
                  Expanded(
                    child: Column(children: [_buildBezel(), _buildStrip(skin)]),
                  ),
                  grip(_controllerRight),
                ],
              ),
            ),
            _buildModelLine(skin),
          ],
        ),
      ),
    );
  }

  Widget _buildModelLine(_ShellSkin skin) {
    return SizedBox(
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
                    fontFamily: 'PressStart2P',
                    fontSize: 11,
                    letterSpacing: 1,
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
      LayerBoyGame.g2048 => _engine2048.score,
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
              engine2048: _engine2048,
              palette: _lcdPalettes[_screenThemeIndex],
              frame: _frame,
              snakeProgress: _snakeProgress,
              snakeWaiting: !_snakeStarted,
              difficulty: _difficulty,
              difficultyIndex: _difficultyIndex,
              pendingGame: _pendingGame,
              isPaused: _isPaused,
              isGameOver: _isGameOver,
              overlayTitle: overlayTitle,
              overlayLines: overlayLines,
              overlayHighlight: _isGameOver ? -1 : _pauseIndex,
              hiScore: _hiScores[_game] ?? 0,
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
    required LayeredKeyboardController controller,
    required double width,
    required double height,
  }) {
    return SizedBox(
      width: width,
      height: height,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: LayeredKeyboard(
          controller: controller,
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

  /// A firm tap for a Tetris, a win, or a cleared board.
  void celebrate() {
    unawaited(HapticFeedback.mediumImpact().catchError((Object _) {}));
  }
}
