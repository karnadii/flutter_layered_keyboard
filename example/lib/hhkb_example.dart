import 'package:flutter/services.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:material_ui/material_ui.dart';

import 'hhkb_keymap.dart';

/// An HHKB-style board: fifteen keys to a row, the Fn layer from PFU's
/// manual, the pointing stick between G and H, and the Studio's three
/// mouse buttons under the spacebar. Output goes to both the emulated
/// devices and a text line, so letters type here while the stick and
/// buttons drive the pointer scene.
///
/// Fifteen keys a row cannot fit a phone in portrait, so below a wide
/// enough screen the page only says so instead of squeezing the board.
class HhkbExample extends StatefulWidget {
  /// Creates the HHKB page.
  const HhkbExample({super.key});

  @override
  State<HhkbExample> createState() => _HhkbExampleState();
}

class _HhkbExampleState extends State<HhkbExample> {
  late final EmulatedDevices _devices;
  late final LayeredKeyboardController _controller;
  late final TextEditingController _text;
  late final TextEditingControllerTarget _target;
  final TextInputHandler _handler = TextInputHandler();
  final List<String> _events = [];

  /// Where the pointer rests in the scene; null until the stick first
  /// moves it, so it starts in the middle.
  Offset? _cursor;
  Size _sceneSize = Size.zero;

  /// The pointer's recent path through the scene.
  final List<Offset> _trail = [];

  /// How far wheel events have scrolled the scene's dot grid.
  Offset _scroll = Offset.zero;

  @override
  void initState() {
    super.initState();
    _text = TextEditingController();
    _target = TextEditingControllerTarget(_text);
    _devices = EmulatedDevices(
      keyboard: const EmulatedKeyboardConfig(hostLayout: HostKeyboardLayout.us),
      mouse: const EmulatedMouseConfig(buttons: 5, hasHorizontalWheel: true),
    );
    _controller = LayeredKeyboardController(
      keymap: HhkbKeymap.keymap,
      devices: _devices,
      output: KeyboardOutput.both,
      onKeyEvent: _onKeyEvent,
    );
    _devices.addEventListener(_onDeviceEvent);
  }

  void _onKeyEvent(LayeredKeyboardEvent event) {
    if (event.type != LayeredKeyboardEventType.keyTap &&
        event.type != LayeredKeyboardEventType.keyRepeat) {
      return;
    }
    switch (event.effectiveAction) {
      // The board's Delete is a forward delete, which the text handler
      // has no action for; the devices still get the key itself.
      case KeyAction(:final key) when key == PhysicalKeyboardKey.delete:
        _target.deleteSurrounding(0, 1);
      case CustomAction(:final id):
        _log('Bluetooth profile ${id.substring(2)}');
      default:
        _handler.applyEventToController(_text, event);
    }
  }

  void _onDeviceEvent(EmulatedDeviceEvent event) {
    if (!mounted) return;
    setState(() {
      switch (event) {
        case MouseMotionEvent(:final dx, :final dy):
          _moveCursor(Offset(dx, dy));
        case MouseWheelEvent(:final vertical, :final horizontal):
          _scroll += Offset(horizontal * 24, -vertical * 24);
        case EmulatedMouseButtonEvent():
          _log(_eventText(event));
        case EmulatedKeyEvent(:final key, :final isPressed) when isPressed:
          _log(emulatedKeyLabel(key)?.label ?? 'key');
        default:
          break;
      }
    });
  }

  void _log(String text) {
    _events.insert(0, text);
    if (_events.length > 6) _events.removeLast();
  }

  String _eventText(EmulatedDeviceEvent event) => switch (event) {
    EmulatedMouseButtonEvent(:final button, :final isPressed) =>
      'mouse ${button.name} ${isPressed ? "down" : "up"}',
    _ => event.toString(),
  };

  /// Moves the scene pointer by [delta], clamped to the scene, and lays
  /// the path down behind it.
  void _moveCursor(Offset delta) {
    final size = _sceneSize;
    if (size == Size.zero) return;
    final from = _cursorPos;
    final moved = from + delta;
    final to = Offset(
      moved.dx.clamp(0.0, size.width),
      moved.dy.clamp(0.0, size.height),
    );
    _cursor = to;
    if (_trail.isEmpty || (to - _trail.last).distance > 3) {
      _trail.add(to);
      if (_trail.length > 48) _trail.removeAt(0);
    }
  }

  Offset get _cursorPos => _cursor ?? _sceneSize.center(Offset.zero);

  @override
  void dispose() {
    _controller.dispose();
    _devices.dispose();
    _target.dispose();
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        // Fifteen 1u keys need a landscape phone, a tablet or a desktop;
        // in portrait the board would squeeze past tapping size.
        if (constraints.maxWidth < 600) {
          return _tooSmall(context);
        }
        return _board(context);
      },
    );
  }

  Widget _tooSmall(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.keyboard_outlined,
              size: 48,
              color: colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: 12),
            Text(
              'This keyboard needs a wider screen',
              key: const Key('hhkb-too-small'),
              style: Theme.of(context).textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              'Fifteen keys a row will not fit a portrait phone. '
              'Rotate, or open this page on a tablet or desktop.',
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(color: colorScheme.onSurfaceVariant),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _board(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    // The white Studio: light caps, square corners and tight gaps, with
    // the red stick the region theme paints.
    final theme = KeyboardThemes.materialLight.copyWith(
      horizontalKeySpacing: 2,
      keyBorderRadius: const BorderRadius.all(Radius.circular(4)),
      actionKeyBorderRadius: const BorderRadius.all(Radius.circular(4)),
      primaryKeyBorderRadius: const BorderRadius.all(Radius.circular(4)),
      layerKeyBorderRadius: const BorderRadius.all(Radius.circular(4)),
      keyboardPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      region: const KeyboardRegionTheme(
        backgroundColor: Color(0xFFF2F4F7),
        pressedColor: Color(0xFFE4E8EE),
        border: BorderSide(color: Color(0xFFD6DAE0)),
        borderRadius: BorderRadius.all(Radius.circular(6)),
        accentColor: Color(0xFFC1272D),
        onAccentColor: Colors.white,
        controlColor: Color(0xFFE8EBF0),
        markColor: Color(0xFF5A6068),
      ),
    );
    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'HHKB-style board',
                  style: Theme.of(context).textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                Text(
                  'Hold Fn for the front-face legends: F-keys on the '
                  'number row, arrows on [ ; \' /, Home and Page keys '
                  'on K L , ., media on A–F. The stick between G and H '
                  'moves the pointer; the strip under the spacebar is '
                  'the three mouse buttons.',
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: colorScheme.onSurfaceVariant),
                ),
                const SizedBox(height: 12),
                LayoutBuilder(
                  builder: (context, constraints) {
                    _sceneSize = Size(constraints.maxWidth, 132);
                    final cursor = _cursorPos;
                    return Container(
                      height: 132,
                      clipBehavior: Clip.antiAlias,
                      decoration: const BoxDecoration(
                        color: Color(0xFF0D1117),
                        borderRadius: BorderRadius.all(Radius.circular(16)),
                      ),
                      child: Stack(
                        children: [
                          Positioned.fill(
                            child: CustomPaint(
                              painter: _ScenePainter(
                                cursor: cursor,
                                trail: _trail,
                                scroll: _scroll,
                              ),
                            ),
                          ),
                          Positioned(
                            left: 12,
                            top: 12,
                            child: Text(
                              'Pointer · ${cursor.dx.round()}, '
                              '${cursor.dy.round()}',
                              key: const Key('hhkb-cursor'),
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.85),
                                fontWeight: FontWeight.w700,
                                shadows: const [
                                  Shadow(color: Colors.black, blurRadius: 4),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: colorScheme.surfaceContainerLowest,
                    border: Border.all(color: colorScheme.outlineVariant),
                    borderRadius: const BorderRadius.all(Radius.circular(12)),
                  ),
                  child: ValueListenableBuilder<TextEditingValue>(
                    valueListenable: _text,
                    builder: (context, value, _) => Text(
                      value.text.isEmpty
                          ? 'Type on the board — text lands here.'
                          : value.text,
                      key: const Key('hhkb-typed'),
                      style: TextStyle(
                        color: value.text.isEmpty
                            ? colorScheme.onSurfaceVariant
                            : colorScheme.onSurface,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                if (_events.isNotEmpty)
                  Text(
                    _events.join('  ·  '),
                    key: const Key('hhkb-events'),
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: colorScheme.onSurfaceVariant),
                  ),
              ],
            ),
          ),
        ),
        LayeredKeyboard(controller: _controller, theme: theme),
      ],
    );
  }
}

/// The scene behind the pointer: a dot grid that wheel events scroll, the
/// stick's trail, and the pointer itself.
class _ScenePainter extends CustomPainter {
  const _ScenePainter({
    required this.cursor,
    required this.trail,
    required this.scroll,
  });

  final Offset cursor;
  final List<Offset> trail;
  final Offset scroll;

  @override
  void paint(Canvas canvas, Size size) {
    final gridPaint = Paint()..color = const Color(0xFF232B36);
    const step = 24.0;
    final startX = scroll.dx % step;
    final startY = scroll.dy % step;
    for (var x = startX; x < size.width; x += step) {
      for (var y = startY; y < size.height; y += step) {
        canvas.drawCircle(Offset(x, y), 1.4, gridPaint);
      }
    }
    if (trail.length > 1) {
      final path = Path()..moveTo(trail.first.dx, trail.first.dy);
      for (final point in trail.skip(1)) {
        path.lineTo(point.dx, point.dy);
      }
      canvas.drawPath(
        path,
        Paint()
          ..color = const Color(0xFFC1272D).withValues(alpha: 0.65)
          ..strokeWidth = 2
          ..style = PaintingStyle.stroke,
      );
    }
    canvas.drawCircle(cursor, 6, Paint()..color = const Color(0xFFC1272D));
    canvas.drawCircle(cursor, 2.5, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(_ScenePainter oldDelegate) =>
      oldDelegate.cursor != cursor ||
      oldDelegate.scroll != scroll ||
      !identical(oldDelegate.trail, trail);
}
