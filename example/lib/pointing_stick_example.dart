import 'package:flutter/services.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard_devices/flutter_layered_keyboard_devices.dart';
import 'package:material_ui/material_ui.dart';

/// Where the page puts the pointing stick.
enum _StickPlace {
  /// On the corner that G, H, V and B share, as on a ThinkPad.
  ghvb('G H V B', ['g', 'h', 'v', 'b']),

  /// On the corner F, G, C and V share, one key further left.
  fgcv('F G C V', ['f', 'g', 'c', 'v']),

  /// On the edge between G and V.
  gv('G V', ['g', 'v']),

  /// In the home row, with a key of its own between G and H.
  key('Own key', null);

  const _StickPlace(this.label, this.between);

  /// The name of the place on its segment.
  final String label;

  /// The letters around the stick, or null for a key of its own.
  final List<String>? between;
}

/// A ThinkPad-style pointing stick: the red nub between the letter keys,
/// three mouse buttons in a strip below the spacebar, and a live device
/// inspector over a little pointer scene.
///
/// The stick moves the pointer in the scene, or types arrows. Holding Fn
/// brings up a numbers-and-symbols layer — and arrows on the stick; the
/// mouse buttons stay put on both layers. Its middle button scrolls on
/// the device or leaves that to the host.
class PointingStickExample extends StatefulWidget {
  /// Creates the pointing stick page.
  const PointingStickExample({super.key});

  @override
  State<PointingStickExample> createState() => _PointingStickExampleState();
}

class _PointingStickExampleState extends State<PointingStickExample> {
  late final EmulatedDevices _devices;
  late final LayeredKeyboardController _controller;

  bool _isMouse = true;
  _StickPlace _place = _StickPlace.gv;
  double _stickSize = UsEnKeymap.defaultPointingStickSize;
  MiddleButtonScrolling _middleButton = MiddleButtonScrolling.onDevice;
  final List<EmulatedDeviceEvent> _events = [];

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
    _devices = EmulatedDevices(
      mouse: const EmulatedMouseConfig(buttons: 5, hasHorizontalWheel: true),
    );
    _controller = LayeredKeyboardController(
      keymap: _buildKeymap(
        place: _place,
        size: _stickSize,
        isMouse: _isMouse,
        middleButton: _middleButton,
      ),
      deviceOutput: _devices.attach(),
    );
    _devices.addEventListener(_onDeviceEvent);
  }

  void _onDeviceEvent(EmulatedDeviceEvent event) {
    if (!mounted) return;
    setState(() {
      _events.insert(0, event);
      if (_events.length > 16) _events.removeLast();
      switch (event) {
        case MouseMotionEvent(:final dx, :final dy):
          _moveCursor(Offset(dx, dy));
        case MouseWheelEvent(:final vertical, :final horizontal):
          _scroll += Offset(horizontal * 24, -vertical * 24);
        case EmulatedKeyEvent(:final key, :final isPressed) when isPressed:
          final step = switch (key) {
            PhysicalKeyboardKey.arrowUp => const Offset(0, -16),
            PhysicalKeyboardKey.arrowDown => const Offset(0, 16),
            PhysicalKeyboardKey.arrowLeft => const Offset(-16, 0),
            PhysicalKeyboardKey.arrowRight => const Offset(16, 0),
            _ => Offset.zero,
          };
          if (step != Offset.zero) _moveCursor(step);
        default:
          break;
      }
    });
  }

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

  void _configure({
    bool? isMouse,
    _StickPlace? place,
    double? stickSize,
    MiddleButtonScrolling? middleButton,
  }) {
    setState(() {
      _isMouse = isMouse ?? _isMouse;
      _place = place ?? _place;
      _stickSize = stickSize ?? _stickSize;
      _middleButton = middleButton ?? _middleButton;
    });
    _controller.keymap = _buildKeymap(
      place: _place,
      size: _stickSize,
      isMouse: _isMouse,
      middleButton: _middleButton,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    _devices.dispose();
    super.dispose();
  }

  String _eventText(EmulatedDeviceEvent event) => switch (event) {
    EmulatedMouseButtonEvent(:final button, :final isPressed) =>
      'mouse ${button.name} ${isPressed ? "down" : "up"}',
    MouseMotionEvent(:final dx, :final dy) =>
      'move ${dx.toStringAsFixed(1)}, ${dy.toStringAsFixed(1)}',
    MouseWheelEvent(:final vertical, :final horizontal) =>
      'wheel ${vertical.toStringAsFixed(2)}, ${horizontal.toStringAsFixed(2)}',
    EmulatedKeyEvent(:final key, :final isPressed) =>
      '${emulatedKeyLabel(key)?.label ?? "key"} ${isPressed ? "down" : "up"}',
    _ => event.toString(),
  };

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final theme =
        KeyboardTheme.fromSeed(
          seedColor: colorScheme.primary,
          brightness: Brightness.dark,
        ).copyWith(
          backgroundColor: const Color(0xFF101216),
          keyColor: const Color(0xFF1B1E24),
          keyPressedColor: const Color(0xFF2A2E36),
          textColor: const Color(0xFFC9CDD4),
          actionKeyColor: const Color(0xFF1F2229),
          actionKeyPressedColor: const Color(0xFF2B2F38),
          actionKeyTextColor: const Color(0xFFC9CDD4),
          primaryKeyColor: const Color(0xFFC1272D),
          primaryKeyTextColor: Colors.white,
          horizontalKeySpacing: 2,
          keyBorderRadius: const BorderRadius.all(Radius.circular(4)),
          actionKeyBorderRadius: const BorderRadius.all(Radius.circular(4)),
          // The seed theme rounds its primary and layer keys (Enter, Fn
          // here) into discs; a ThinkPad's caps are square.
          primaryKeyBorderRadius: const BorderRadius.all(Radius.circular(4)),
          layerKeyBorderRadius: const BorderRadius.all(Radius.circular(4)),
          keyBorder: const BorderSide(color: Color(0xFF060708)),
          keyboardPadding: const EdgeInsets.symmetric(
            horizontal: 8,
            vertical: 6,
          ),
          region: const KeyboardRegionTheme(
            backgroundColor: Color(0xFF1A1D23),
            pressedColor: Color(0xFF22252C),
            border: BorderSide(color: Color(0xFF060708)),
            borderRadius: BorderRadius.all(Radius.circular(6)),
            accentColor: Color(0xFFC1272D),
            onAccentColor: Colors.white,
            controlColor: Color(0xFF2A2E36),
            // The stick's socket is smooth matte, like the touchpad's pad.
            markColor: Color(0xFF1A1D23),
          ),
        );
    final mouse = _devices.mouse!.state.value;

    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                LayoutBuilder(
                  builder: (context, constraints) {
                    final title = Text(
                      'Pointing stick',
                      style: Theme.of(context).textTheme.titleMedium,
                    );
                    final picker = SegmentedButton<String>(
                      segments: const [
                        ButtonSegment(value: 'mouse', label: Text('Mouse')),
                        ButtonSegment(value: 'arrows', label: Text('Arrows')),
                      ],
                      selected: {_isMouse ? 'mouse' : 'arrows'},
                      showSelectedIcon: false,
                      onSelectionChanged: (selection) =>
                          _configure(isMouse: selection.single == 'mouse'),
                    );
                    // Title and picker side by side need a wide screen;
                    // stacked, they fit a narrow one.
                    return constraints.maxWidth >= 460
                        ? Row(children: [title, const Spacer(), picker])
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              title,
                              const SizedBox(height: 8),
                              picker,
                            ],
                          );
                  },
                ),
                const SizedBox(height: 12),
                LayoutBuilder(
                  builder: (context, constraints) {
                    // The scroll view leaves height unbounded; the scene
                    // itself is the fixed height below.
                    _sceneSize = Size(constraints.maxWidth, _sceneHeight);
                    final cursor = _cursorPos;
                    return Container(
                      height: _sceneHeight,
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
                              key: const Key('stick-cursor'),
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
                const SizedBox(height: 8),
                Text(
                  'Push the red stick between the letters to move the '
                  'pointer. Hold Fn for numbers and symbols — and arrows '
                  'on the stick. Hold the middle button to scroll; the '
                  'strip under the spacebar is the three mouse buttons.',
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: colorScheme.onSurfaceVariant),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ListenableBuilder(
                      listenable: _devices.mouse!.state,
                      builder: (context, _) => _StatusChip(
                        'Buttons',
                        mouse.buttons.isEmpty
                            ? 'nothing held'
                            : mouse.buttons
                                  .map((button) => button.name)
                                  .join(', '),
                      ),
                    ),
                    ListenableBuilder(
                      listenable: _controller,
                      builder: (context, _) => _StatusChip(
                        'Output',
                        switch (_controller.sensorBinding(_stickId)) {
                          DirectionBinding() => 'arrows',
                          _ => 'mouse',
                        },
                        valueKey: const Key('pointing-stick-output'),
                      ),
                    ),
                    ListenableBuilder(
                      listenable: _controller,
                      builder: (context, _) => _StatusChip(
                        'Layers',
                        _controller.activeLayerNames.join(' > '),
                        valueKey: const Key('pointing-stick-layer'),
                      ),
                    ),
                    _StatusChip(
                      'Middle',
                      _middleButton == MiddleButtonScrolling.onDevice
                          ? 'scrolls on device'
                          : 'by host',
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  'Stick placement',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: 8),
                SegmentedButton<_StickPlace>(
                  segments: [
                    for (final place in _StickPlace.values)
                      ButtonSegment(value: place, label: Text(place.label)),
                  ],
                  selected: {_place},
                  showSelectedIcon: false,
                  onSelectionChanged: (selected) =>
                      _configure(place: selected.single),
                ),
                // A floating stick takes a size; its own key is full-sized.
                if (_place != _StickPlace.key)
                  Slider(
                    min: UsEnKeymap.minPointingStickSize,
                    max: UsEnKeymap.maxPointingStickSize,
                    divisions: 8,
                    value: _stickSize,
                    label: 'Size ${_stickSize.toStringAsFixed(2)}',
                    semanticFormatterCallback: (size) =>
                        'Trackpoint size ${size.toStringAsFixed(2)}',
                    onChanged: (size) => _configure(stickSize: size),
                  ),
                SwitchListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Middle button scrolls on the device'),
                  subtitle: const Text(
                    'Off leaves it to the host (libinput, TPMiddle). On '
                    'delays the click until release and rules out a '
                    'middle drag.',
                  ),
                  value: _middleButton == MiddleButtonScrolling.onDevice,
                  onChanged: (value) => _configure(
                    middleButton: value
                        ? MiddleButtonScrolling.onDevice
                        : MiddleButtonScrolling.byHost,
                  ),
                ),
                const SizedBox(height: 16),
                Text('Events', style: Theme.of(context).textTheme.titleSmall),
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  height: 132,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: _events.isEmpty
                      ? Text(
                          'No events yet — push the stick.',
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: colorScheme.onSurfaceVariant),
                        )
                      : ListView(
                          children: [
                            for (final event in _events)
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 1,
                                ),
                                child: Text(
                                  _eventText(event),
                                  style: const TextStyle(
                                    fontFamily: 'monospace',
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                          ],
                        ),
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

/// The scene viewport's height.
const _sceneHeight = 210.0;

/// The stick's sensor and region id.
const _stickId = 'stick';

/// One live status value, as a pill.
class _StatusChip extends StatelessWidget {
  const _StatusChip(this.label, this.value, {this.valueKey});

  final String label;
  final String value;
  final Key? valueKey;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(999),
      border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '$label ',
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
        Text(
          value,
          key: valueKey,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ],
    ),
  );
}

/// Paints the scene: a dot grid that wheel events scroll, the pointer's
/// fading trail, and the pointer itself.
class _ScenePainter extends CustomPainter {
  const _ScenePainter({
    required this.cursor,
    required this.trail,
    required this.scroll,
  });

  /// Where the pointer rests.
  final Offset cursor;

  /// The pointer's recent path, oldest first.
  final List<Offset> trail;

  /// How far the wheel has scrolled the grid.
  final Offset scroll;

  static const _spacing = 26.0;

  @override
  void paint(Canvas canvas, Size size) {
    final dot = Paint()..color = Colors.white.withValues(alpha: 0.16);
    final startX = -scroll.dx % _spacing - _spacing;
    final startY = -scroll.dy % _spacing - _spacing;
    for (var x = startX; x <= size.width + _spacing; x += _spacing) {
      for (var y = startY; y <= size.height + _spacing; y += _spacing) {
        canvas.drawCircle(Offset(x, y), 1.4, dot);
      }
    }
    for (var i = 1; i < trail.length; i++) {
      final strength = i / trail.length;
      canvas.drawLine(
        trail[i - 1],
        trail[i],
        Paint()
          ..color = const Color(0xFFC1272D).withValues(alpha: strength * 0.8)
          ..strokeWidth = 2
          ..strokeCap = StrokeCap.round,
      );
    }
    canvas
      ..drawCircle(
        cursor,
        9,
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.fill,
      )
      ..drawCircle(
        cursor,
        9,
        Paint()
          ..color = Colors.black54
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      )
      ..drawCircle(cursor, 3.5, Paint()..color = const Color(0xFFC1272D));
  }

  @override
  bool shouldRepaint(_ScenePainter oldDelegate) =>
      oldDelegate.cursor != cursor ||
      oldDelegate.trail != trail ||
      oldDelegate.scroll != scroll;
}

/// The binding of a rows entry, or null for a gap or a region.
KeyBinding? _bindingOf(RowItem item) => switch (item) {
  KeyBinding binding => binding,
  RowSpan(:final binding) => binding,
  _ => null,
};

/// The letter keys' bindings from the US English rows — labels, alternates
/// and hints included — plus Fn, the punctuation row and the three mouse
/// buttons.
///
/// Slot ids are the letters themselves, so the layout below names its keys
/// the same way.
final _bindings = _buildBindings();

Map<KeyId, KeyBinding> _buildBindings() {
  final bindings = <KeyId, KeyBinding>{};
  for (final row in UsEnKeymap.defaultRows.take(3)) {
    for (final item in row) {
      final binding = _bindingOf(item);
      if (binding?.action case CharacterAction(value: final value)
          when value.length == 1 &&
              'abcdefghijklmnopqrstuvwxyz'.contains(value)) {
        bindings[KeyId(value)] = binding!;
      }
    }
  }
  for (final item in UsEnKeymap.defaultRows[3]) {
    final binding = _bindingOf(item);
    if (binding?.action case CharacterAction(value: ',')) {
      bindings[const KeyId('comma')] = binding!;
    } else if (binding?.action case CharacterAction(value: '.')) {
      bindings[const KeyId('period')] = binding!;
    }
  }
  bindings[const KeyId('shift')] = const KeyBinding.shift();
  bindings[const KeyId('backspace')] = const KeyBinding.backspace();
  bindings[const KeyId('space')] = const KeyBinding.space();
  // An action key, not the seed theme's red primary disc.
  bindings[const KeyId('enter')] = const KeyBinding.enter(role: KeyRole.action);
  bindings[const KeyId('fn')] = const KeyBinding(
    action: KeyboardAction.layerMomentary('fn'),
    label: 'Fn',
    semanticLabel: 'Fn',
  );
  bindings[const KeyId('left')] = const KeyBinding(
    action: KeyboardAction.mouseButton(MouseButton.left),
    semanticLabel: 'Left button',
    labelBuilder: _redStripeLabel,
  );
  bindings[const KeyId('middle')] = const KeyBinding(
    action: KeyboardAction.mouseButton(MouseButton.middle),
    semanticLabel: 'Middle button',
    labelBuilder: _ledDotsLabel,
  );
  bindings[const KeyId('right')] = const KeyBinding(
    action: KeyboardAction.mouseButton(MouseButton.right),
    semanticLabel: 'Right button',
    labelBuilder: _redStripeLabel,
  );
  return bindings;
}

/// The Fn layer: numbers where the top letters were, symbols below them,
/// with Fn, space, enter, backspace and the three mouse buttons kept from
/// the base layer.
final _fnBindings = _buildFnBindings();

Map<KeyId, KeyBinding> _buildFnBindings() {
  KeyBinding character(String label) => KeyBinding(
    action: KeyboardAction.character(label),
    label: label,
    semanticLabel: label,
  );
  final bindings = <KeyId, KeyBinding>{
    for (final slot in const [
      'fn',
      'space',
      'enter',
      'backspace',
      'left',
      'middle',
      'right',
    ])
      KeyId(slot): _bindings[KeyId(slot)]!,
  };
  void assign(String slots, String labels) {
    final slotList = slots.split('');
    final labelList = labels.split('');
    for (var i = 0; i < slotList.length; i++) {
      bindings[KeyId(slotList[i])] = character(labelList[i]);
    }
  }

  assign('qwertyuiop', '1234567890');
  assign('asdfghjkl', r'@#$%^&*()');
  assign('zxcvbnm', '_=\\[];\'');
  bindings[const KeyId('shift')] = character('-');
  bindings[const KeyId('comma')] = character('<');
  bindings[const KeyId('period')] = character('>');
  return bindings;
}

LayoutChild _key(String id, [double flex = 1]) =>
    LayoutChild.flex(KeySlot(KeyId(id)), flex);

LayoutChild _gap(double flex) => LayoutChild.flex(const Gap(), flex);

/// The letters board with the stick at [place] at [size], and the three
/// ThinkPad buttons in a strip below the spacebar row.
KeyboardLayout _layoutFor(_StickPlace place, double size) {
  final home = <LayoutChild>[
    // With a key of its own the stick fills the row exactly (nine letters
    // plus the stick make ten units), so the end spacers go.
    if (place != _StickPlace.key) _gap(0.5),
    for (final id in 'asdfg'.split('')) _key(id),
    if (place == _StickPlace.key)
      LayoutChild.flex(const RegionSlot(_stickId, isKeySized: true), 1),
    for (final id in 'hjkl'.split('')) _key(id),
    if (place != _StickPlace.key) _gap(0.5),
  ];
  return KeyboardLayout.validated(
    'pointing-stick',
    ColumnNode([
      LayoutChild.flex(
        RowNode([for (final id in 'qwertyuiop'.split('')) _key(id)]),
        1,
      ),
      LayoutChild.flex(RowNode(home), 1),
      LayoutChild.flex(
        RowNode([
          _key('shift', 1.5),
          for (final id in 'zxcvbnm'.split('')) _key(id),
          _key('backspace', 1.5),
        ]),
        1,
      ),
      LayoutChild.flex(
        RowNode([
          _key('fn', 1.5),
          _key('comma'),
          _key('space', 5),
          _key('period'),
          _key('enter', 1.5),
        ]),
        1,
      ),
      LayoutChild.flex(
        RowNode([
          LayoutChild.flex(
            KeySlot(
              const KeyId('left'),
              shape: KeyShape.custom(_leftButtonShape),
            ),
            3.8,
          ),
          LayoutChild.flex(
            KeySlot(
              const KeyId('middle'),
              shape: KeyShape.custom(_middleButtonShape),
            ),
            1.9,
          ),
          LayoutChild.flex(
            KeySlot(
              const KeyId('right'),
              shape: KeyShape.custom(_rightButtonShape),
            ),
            3.8,
          ),
        ]),
        0.55,
      ),
    ]),
    floatingRegions: [
      if (place.between != null)
        FloatingRegion(
          _stickId,
          between: [for (final letter in place.between!) KeyId(letter)],
          size: size,
        ),
    ],
  );
}

/// A polygon through fractional points of [rect], for the button shapes.
Path _polygon(Rect rect, List<(double, double)> points) {
  final path = Path();
  for (var i = 0; i < points.length; i++) {
    final (x, y) = points[i];
    final offset = Offset(
      rect.left + x * rect.width,
      rect.top + y * rect.height,
    );
    if (i == 0) {
      path.moveTo(offset.dx, offset.dy);
    } else {
      path.lineTo(offset.dx, offset.dy);
    }
  }
  return path..close();
}

/// The buttons' inner edges are one pair of parallel diagonals: every
/// shape below offsets the same two boundary lines by half the groove,
/// so the left and right buttons are trimmed by the middle one along
/// lines of exactly the same angle.
Path _leftButtonShape(Rect rect) =>
    _polygon(rect, [(0, 0), (0.978, 0), (1.065, 1), (0, 1)]);

/// The middle button: a trapezoid between the same two diagonals.
Path _middleButtonShape(Rect rect) =>
    _polygon(rect, [(-0.005, 0), (1.005, 0), (0.83, 1), (0.17, 1)]);

/// The right button: the left one's mirror.
Path _rightButtonShape(Rect rect) =>
    _polygon(rect, [(0.023, 0), (1, 0), (1, 1), (-0.065, 1)]);

/// The red stripe along the foot of the outer buttons.
Widget _redStripeLabel(BuildContext context, KeyLabelInfo info) {
  final scale = info.scaleFactor;
  return Align(
    alignment: Alignment.bottomCenter,
    child: Container(
      height: 3 * scale,
      margin: EdgeInsets.fromLTRB(10 * scale, 0, 10 * scale, 3 * scale),
      decoration: BoxDecoration(
        color: const Color(0xFFC1272D),
        borderRadius: BorderRadius.circular(2 * scale),
      ),
    ),
  );
}

/// The five indicator lights on the middle button.
Widget _ledDotsLabel(BuildContext context, KeyLabelInfo info) {
  final scale = info.scaleFactor;
  return Align(
    alignment: const Alignment(0, -0.45),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < 5; i++)
          Container(
            width: 5 * scale,
            height: 5 * scale,
            margin: EdgeInsets.symmetric(horizontal: 3.5 * scale),
            decoration: const BoxDecoration(
              color: Color(0xFF9CC8F5),
              shape: BoxShape.circle,
            ),
          ),
      ],
    ),
  );
}

KeyboardKeymap _buildKeymap({
  required _StickPlace place,
  required double size,
  required bool isMouse,
  required MiddleButtonScrolling middleButton,
}) {
  const mouse = MotionBinding.mouse();
  const arrows = DirectionBinding.arrows();
  final layout = _layoutFor(place, size);
  return KeyboardKeymap(
    name: 'pointing-stick',
    defaultLayerName: 'base',
    layouts: {'pointing-stick': layout},
    sensors: {_stickId: PointingStickSensor(middleButton: middleButton)},
    layers: {
      'base': KeyboardLayer(
        name: 'base',
        layoutId: 'pointing-stick',
        bindings: _bindings,
        sensorBindings: {_stickId: isMouse ? mouse : arrows},
      ),
      // Fn swaps the letters for numbers and symbols, keeps the mouse
      // buttons, and turns the stick to arrows (or back to the mouse).
      'fn': KeyboardLayer(
        name: 'fn',
        layoutId: 'pointing-stick',
        bindings: _fnBindings,
        sensorBindings: {_stickId: isMouse ? arrows : mouse},
      ),
    },
  );
}
