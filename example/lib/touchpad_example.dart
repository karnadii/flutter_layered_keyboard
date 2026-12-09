import 'dart:math' as math;

import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:material_ui/material_ui.dart';

/// One region slot with three layers: a full touchpad, a scroll pad and a
/// volume wheel, plus a live device inspector.
///
/// Hold Fn to hand the pad over to scrolling, or tap Vol to turn it into a
/// wheel that steps the volume. The layer readout shows what is active.
///
/// The card follows pinches and turns, as an app's own content can.
class TouchpadExample extends StatefulWidget {
  const TouchpadExample({super.key});

  @override
  State<TouchpadExample> createState() => _TouchpadExampleState();
}

class _TouchpadExampleState extends State<TouchpadExample> {
  late final EmulatedDevices _devices = EmulatedDevices(
    mouse: const EmulatedMouseConfig(buttons: 5, hasHorizontalWheel: true),
  );

  late final LayeredKeyboardController _controller = LayeredKeyboardController(
    keymap: _buildKeymap(_system),
    devices: _devices,
  );

  final List<EmulatedDeviceEvent> _events = [];

  _TouchpadSystem _system = _TouchpadSystem.macos;

  TouchpadGestureEvent? _gesture;

  /// What the finished gestures left the card at.
  double _scale = 1;
  double _rotation = 0;

  @override
  void initState() {
    super.initState();
    _devices.addEventListener(_onDeviceEvent);
    _controller.addRegionEventListener(_onRegionEvent);
  }

  void _onRegionEvent(RegionEvent event) {
    if (!mounted || event is! TouchpadGestureEvent) return;
    setState(() {
      _gesture = event;
      if (event.kind == TouchpadGestureKind.doubleTap) {
        _scale = 1;
        _rotation = 0;
      } else if (event.phase == TouchpadGesturePhase.end &&
          event.fingers == 2) {
        _scale = _clampScale(_scale * event.scale);
        _rotation += event.rotation;
      }
    });
  }

  /// The gesture that the card follows now.
  TouchpadGestureEvent? get _runningGesture => switch (_gesture) {
    final gesture?
        when gesture.fingers == 2 &&
            (gesture.phase == TouchpadGesturePhase.start ||
                gesture.phase == TouchpadGesturePhase.update) =>
      gesture,
    _ => null,
  };

  double _clampScale(double scale) => scale.clamp(0.4, 2);

  void _selectSystem(_TouchpadSystem system) {
    setState(() => _system = system);
    _controller.keymap = _buildKeymap(system);
  }

  String get _gestureText {
    final gesture = _gesture;
    if (gesture == null) return 'none yet';
    final value = switch (gesture.kind) {
      TouchpadGestureKind.pinch => '×${gesture.scale.toStringAsFixed(2)}',
      TouchpadGestureKind.rotate =>
        '${(gesture.rotation * 180 / math.pi).round()}°',
      TouchpadGestureKind.swipe =>
        '${gesture.offset.dx.round()}, ${gesture.offset.dy.round()}',
      TouchpadGestureKind.doubleTap => '',
    };
    return '${gesture.fingers} fingers ${gesture.kind.name} $value'.trim();
  }

  void _onDeviceEvent(EmulatedDeviceEvent event) {
    if (!mounted) return;
    setState(() {
      _events.insert(0, event);
      if (_events.length > 16) _events.removeLast();
    });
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
      '${isPressed ? "down" : "up"} '
          '${emulatedKeyLabel(key)?.label ?? key.usbHidUsage.toRadixString(16)}',
    TouchpadFrameEvent(:final contacts, :final isButtonPressed) =>
      'touchpad ${contacts.length} contact(s)'
          '${isButtonPressed ? ", click" : ""}',
    _ => event.toString(),
  };

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final theme = KeyboardTheme.fromSeed(
      seedColor: colorScheme.primary,
      brightness: colorScheme.brightness,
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
                Text(
                  'Touchpad',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                _InspectorLine(
                  label: 'Mouse',
                  value: mouse.buttons.isEmpty
                      ? 'nothing held'
                      : mouse.buttons.map((button) => button.name).join(', '),
                ),
                ListenableBuilder(
                  listenable: _controller,
                  builder: (context, _) => _InspectorLine(
                    label: 'Layers',
                    valueKey: const Key('touchpad-layer'),
                    value: _controller.activeLayerNames.join(' > '),
                  ),
                ),
                _InspectorLine(
                  label: 'Gesture',
                  valueKey: const Key('touchpad-gesture'),
                  value: _gestureText,
                ),
                const SizedBox(height: 8),
                SegmentedButton<_TouchpadSystem>(
                  segments: [
                    for (final system in _TouchpadSystem.values)
                      ButtonSegment(value: system, label: Text(system.label)),
                  ],
                  selected: {_system},
                  showSelectedIcon: false,
                  onSelectionChanged: (selected) =>
                      _selectSystem(selected.single),
                ),
                const SizedBox(height: 12),
                _GestureCard(
                  scale: _clampScale(_scale * (_runningGesture?.scale ?? 1)),
                  rotation: _rotation + (_runningGesture?.rotation ?? 0),
                ),
                const SizedBox(height: 12),
                Text(
                  'Hold Fn to scroll with the whole pad, tap Vol to turn it '
                  'into a volume wheel. Drag a finger to move the pointer, '
                  'tap to click, use two fingers to scroll, pinch or turn, or '
                  'swipe with three or four. Double tap with two fingers to '
                  'put the card back.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 12),
                Text('Events', style: Theme.of(context).textTheme.titleSmall),
                for (final event in _events)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 1),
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
        ),
        LayeredKeyboard(controller: _controller, theme: theme, bodyUnits: 5),
      ],
    );
  }
}

/// The system whose shortcuts the touchpad sends.
enum _TouchpadSystem {
  macos('macOS', SwipeShortcuts.macos, TouchpadGestures.macos),
  windows('Windows', SwipeShortcuts.windows, TouchpadGestures.windows),
  gnome('GNOME', SwipeShortcuts.gnome, TouchpadGestures.gnome);

  const _TouchpadSystem(this.label, this.swipes, this.gestures);

  final String label;
  final SwipeShortcuts swipes;
  final TouchpadGestures gestures;
}

class _GestureCard extends StatelessWidget {
  const _GestureCard({required this.scale, required this.rotation});

  final double scale;
  final double rotation;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      height: 180,
      clipBehavior: Clip.antiAlias,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Transform.rotate(
        angle: rotation,
        child: Transform.scale(
          key: const Key('touchpad-card'),
          scale: scale,
          child: Container(
            width: 84,
            height: 56,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: colorScheme.primary,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              Icons.landscape,
              size: 28,
              color: colorScheme.onPrimary,
            ),
          ),
        ),
      ),
    );
  }
}

class _InspectorLine extends StatelessWidget {
  const _InspectorLine({
    required this.label,
    required this.value,
    this.valueKey,
  });

  final String label;
  final String value;
  final Key? valueKey;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 80,
            child: Text(label, style: Theme.of(context).textTheme.labelLarge),
          ),
          Expanded(child: Text(value, key: valueKey)),
        ],
      ),
    );
  }
}

const _layout = KeyboardLayout(
  'touchpad',
  ColumnNode([
    LayoutChild.flex(RegionSlot('pad'), 4),
    LayoutChild.flex(
      RowNode([
        LayoutChild.flex(KeySlot(KeyId('left')), 1),
        LayoutChild.flex(KeySlot(KeyId('right')), 1),
        LayoutChild.flex(KeySlot(KeyId('click')), 1),
        LayoutChild.flex(KeySlot(KeyId('fn')), 1),
        LayoutChild.flex(KeySlot(KeyId('vol')), 1),
      ]),
      1,
    ),
  ]),
);

const _bindings = {
  KeyId('left'): KeyBinding(
    action: KeyboardAction.mouseButton(MouseButton.left),
    label: 'L',
  ),
  KeyId('right'): KeyBinding(
    action: KeyboardAction.mouseButton(MouseButton.right),
    label: 'R',
  ),
  KeyId('click'): KeyBinding(
    action: KeyboardAction.touchpadClick(),
    label: '⏺',
  ),
  KeyId('fn'): KeyBinding(
    action: KeyboardAction.layerMomentary('fn'),
    label: 'Fn',
  ),
  KeyId('vol'): KeyBinding(
    action: KeyboardAction.layerToggle('volume'),
    label: 'Vol',
  ),
};

KeyboardKeymap _buildKeymap(_TouchpadSystem system) => KeyboardKeymap(
  name: 'touchpad',
  defaultLayerName: 'base',
  layouts: const {'touchpad': _layout},
  layers: {
    'base': KeyboardLayer(
      name: 'base',
      layoutId: 'touchpad',
      bindings: _bindings,
      regions: {
        'pad': TouchpadRegion(
          mode: TouchpadMode.mouse(
            tapButtons: TouchpadTapButtons.standard,
            scrolling: const TouchpadScrolling(enableCoasting: true),
            swipes: system.swipes,
            gestures: system.gestures,
            clickpadZone: const ClickpadZone(),
          ),
        ),
      },
    ),
    'fn': const KeyboardLayer(
      name: 'fn',
      layoutId: 'touchpad',
      bindings: _bindings,
      regions: {
        'pad': TouchpadRegion(
          mode: TouchpadMode.scroll(),
          layerChange: RegionLayerChange.handOver,
        ),
      },
    ),
    'volume': const KeyboardLayer(
      name: 'volume',
      layoutId: 'touchpad',
      bindings: _bindings,
      regions: {
        'pad': WheelRegion(
          output: WheelOutput.actions(
            increase: KeyboardAction.key(ConsumerKeys.volumeUp),
            decrease: KeyboardAction.key(ConsumerKeys.volumeDown),
          ),
          semanticLabel: 'Volume',
        ),
      },
    ),
  },
);
