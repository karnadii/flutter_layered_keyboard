import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

import 'layerboy_layout.dart';
import 'layerboy_screen.dart';
import 'snake_engine.dart';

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

class _LayerBoyShellState extends State<LayerBoyShell> {
  final LayeredKeyboardController _controller = LayeredKeyboardController(
    keymap: layerBoyKeymap,
  );
  final _LayerBoyFeedback _feedback = _LayerBoyFeedback();
  final ValueNotifier<int> _frame = ValueNotifier<int>(0);
  final Set<String> _held = <String>{};

  SnakeEngine _engine = SnakeEngine();
  LayerBoyScreenKind _kind = LayerBoyScreenKind.boot;
  bool _isPaused = false;
  bool _isGameOver = false;
  bool _didWin = false;
  bool _bootChecked = false;
  int _menuIndex = 0;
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
        if (_directionIds.contains(id)) _onDirection(id);
      case LayeredKeyboardEventType.keyUp:
        _held.remove(id);
        _rescheduleTick();
      case LayeredKeyboardEventType.keyTap:
        // Directions from sensors arrive as taps, not holds: stick-like
        // controls tap their keys (and repeat the tap while held), so a
        // direction is acted on here as well as on keyDown.
        if (_directionIds.contains(id)) {
          _onDirection(id);
        } else {
          _onTap(id);
        }
      case LayeredKeyboardEventType.keyRepeat:
        if (_directionIds.contains(id)) _onDirection(id);
      case LayeredKeyboardEventType.keyLongPress:
        break;
    }
  }

  void _onDirection(String id) {
    if (_kind == LayerBoyScreenKind.menu) {
      if (id != 'up' && id != 'down') return;
      final delta = id == 'up' ? -1 : 1;
      final count = layerBoyCartridges.length;
      setState(() {
        _menuIndex = (_menuIndex + delta) % count;
        if (_menuIndex < 0) _menuIndex += count;
        _menuMessage = null;
      });
      return;
    }
    if (!_playingLive) return;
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
            _startGame();
          } else if (id == 'b' || id == 'select') {
            _ejectCartridge();
          }
        } else if (_isPaused) {
          if (id == 'a' || id == 'start') {
            _setPaused(false);
          } else if (id == 'b' || id == 'select') {
            _ejectCartridge();
          }
        } else if (id == 'start') {
          _setPaused(true);
        } else if (id == 'select') {
          _ejectCartridge();
        }
    }
  }

  void _activateMenuCartridge() {
    if (layerBoyCartridges[_menuIndex].ready) {
      _startGame();
    } else {
      _feedback.deny();
      setState(() => _menuMessage = 'NO CARTRIDGE INSERTED');
    }
  }

  void _startGame() {
    _engine = SnakeEngine(random: math.Random());
    _frame.value++;
    setState(() {
      _kind = LayerBoyScreenKind.playing;
      _isPaused = false;
      _isGameOver = false;
      _didWin = false;
    });
    _controller.switchLayer('snake');
    _scheduleTick();
  }

  void _ejectCartridge() {
    _tickTimer?.cancel();
    setState(() {
      _kind = LayerBoyScreenKind.menu;
      _isPaused = false;
      _isGameOver = false;
    });
    _controller.switchLayer('menu');
  }

  void _setPaused(bool paused) {
    setState(() => _isPaused = paused);
    if (paused) {
      _tickTimer?.cancel();
    } else {
      _scheduleTick();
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
    if (!_playingLive || !_engine.isAlive) return;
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
      body: LayoutBuilder(
        builder: (context, constraints) {
          // The shell is the whole screen: width-driven screen and deck,
          // with the cartridge slot taking whatever height is left.
          final width = constraints.maxWidth;
          final deckHeight = (width - 16) * 7 / 12;
          return _buildDevice(skin, width: width, deckHeight: deckHeight);
        },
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

  /// The screen bezel, expanded to take all height the deck leaves:
  /// the playable matrix grows vertically on tall screens.
  Widget _buildBezel() {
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
              engine: _engine,
              frame: _frame,
              isPaused: _isPaused,
              isGameOver: _isGameOver,
              didWin: _didWin,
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
