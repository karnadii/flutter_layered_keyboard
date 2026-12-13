import 'dart:math' as math;

import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard_devices/flutter_layered_keyboard_devices.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart' hide Path;
import 'package:material_ui/material_ui.dart';

/// A ThinkPad-style touchpad — three buttons above a matte pad — driving
/// a little map, plus a live device inspector.
///
/// One finger moves the cursor and a tap drops a pin. Holding the left
/// button down and dragging pans the map, as does a double-tap held into
/// a drag; two fingers scroll, pinch and turn it, and three fingers
/// switch city or zoom. Double-tap zooms in at the cursor (two fingers
/// zoom out). The middle button centers the map on the cursor, the
/// right one removes its nearest pin. The system tabs above choose
/// which OS shortcuts the pad's swipes send to the host.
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
    deviceOutput: _devices.attach(),
  );

  final List<EmulatedDeviceEvent> _events = [];

  _TouchpadSystem _system = _TouchpadSystem.macos;

  TouchpadGestureEvent? _gesture;

  /// What the finished gestures left the map at. The scale rides on the
  /// cities' base zoom; the map camera itself does the moving.
  double _scale = 1;
  double _rotation = 0;

  /// Where the pointer rests, in the map viewport.
  Offset? _cursor;
  Size _viewportSize = Size.zero;

  final MapController _mapController = MapController();
  bool _mapReady = false;

  /// Dropped pins, per city.
  final Map<int, List<LatLng>> _pinsByCity = {};
  int _cityIndex = 0;
  bool _leftHeld = false;

  /// Where the left button went down, so a release there drops a pin
  /// but a drag (which pans instead) does not.
  Offset? _leftDownAt;

  List<LatLng> get _pins => _pinsByCity.putIfAbsent(_cityIndex, () => []);

  @override
  void initState() {
    super.initState();
    _devices.addEventListener(_onDeviceEvent);
    _controller.addSensorEventListener(_onSensorEvent);
    _controller.addKeyEventListener(_onKeyEvent);
  }

  void _onKeyEvent(LayeredKeyboardEvent event) {
    if (!mounted || event.type != LayeredKeyboardEventType.keyTap) return;
    if (event.effectiveAction case CustomAction(:final id)) {
      setState(() {
        if (id == 'zoomIn') {
          _zoomAtCursor(1);
        } else if (id == 'zoomOut') {
          _zoomAtCursor(-1);
        }
      });
    }
  }

  /// Zooms by [levels] around the cursor, as a map's double-tap does.
  ///
  /// A zoom-in also takes back the pin a first tap already dropped
  /// there when the double-tap landed just past the click delay.
  void _zoomAtCursor(double levels) {
    if (!_mapReady) return;
    final camera = _mapController.camera;
    if (levels > 0) {
      final at = camera.screenOffsetToLatLng(_cursorPos);
      _pins.removeWhere(
        (pin) => const Distance().as(LengthUnit.Meter, at, pin) < 100,
      );
    }
    final zoom = (camera.zoom + levels).clamp(3.0, 18.0);
    _mapController.moveAndRotate(
      camera.focusedZoomCenter(_cursorPos, zoom),
      zoom,
      camera.rotation,
    );
    _scale = math.pow(2.0, zoom - 13.0).toDouble();
  }

  double get _displayScale =>
      _clampScale(_scale * (_runningGesture?.scale ?? 1));

  double get _displayRotation => _rotation + (_runningGesture?.rotation ?? 0);

  Offset get _cursorPos => _cursor ?? _viewportSize.center(Offset.zero);

  void _onSensorEvent(SensorEvent event) {
    if (!mounted || event is! TouchpadGestureEvent) return;
    var recenter = false;
    setState(() {
      _gesture = event;
      if (event.phase == TouchpadGesturePhase.end && event.fingers == 2) {
        _scale = _clampScale(_scale * event.scale);
        _rotation += event.rotation;
      } else if (event.phase == TouchpadGesturePhase.end &&
          event.fingers >= 3 &&
          event.kind == TouchpadGestureKind.swipe) {
        final offset = event.offset;
        if (offset.dx > 30) {
          _cityIndex = (_cityIndex + 1) % _cities.length;
          _scale = 1;
          _rotation = 0;
          recenter = true;
        } else if (offset.dx < -30) {
          _cityIndex = (_cityIndex - 1 + _cities.length) % _cities.length;
          _scale = 1;
          _rotation = 0;
          recenter = true;
        } else if (offset.dy < -30) {
          _scale = _clampScale(_scale * 1.25);
        } else if (offset.dy > 30) {
          _scale = _clampScale(_scale / 1.25);
        }
      }
    });
    if (recenter) {
      _mapController.moveAndRotate(_cities[_cityIndex].center, 13, 0);
    } else {
      _applyCamera();
    }
  }

  /// Zoom and rotation from the gesture state, around the map center.
  void _applyCamera() {
    if (!_mapReady) return;
    final camera = _mapController.camera;
    final zoom = (13 + math.log(_displayScale) / math.ln2).clamp(3.0, 18.0);
    _mapController.moveAndRotate(
      camera.center,
      zoom,
      _displayRotation * 180 / math.pi,
    );
  }

  /// Pans the map by a viewport-space delta, as a held drag or wheel does.
  void _panBy(Offset delta) {
    if (!_mapReady) return;
    final camera = _mapController.camera;
    final target = camera.screenOffsetToLatLng(
      _viewportSize.center(Offset.zero) - delta,
    );
    _mapController.moveAndRotate(target, camera.zoom, camera.rotation);
  }

  /// The gesture the map follows now.
  TouchpadGestureEvent? get _runningGesture => switch (_gesture) {
    final gesture?
        when gesture.fingers == 2 &&
            (gesture.phase == TouchpadGesturePhase.start ||
                gesture.phase == TouchpadGesturePhase.update) =>
      gesture,
    _ => null,
  };

  double _clampScale(double scale) => scale.clamp(0.4, 3);

  void _removeNearestPin() {
    if (_pins.isEmpty || !_mapReady) return;
    final at = _mapController.camera.screenOffsetToLatLng(_cursorPos);
    var nearest = 0;
    var nearestDistance = double.infinity;
    for (var i = 0; i < _pins.length; i++) {
      final distance = const Distance().as(LengthUnit.Meter, at, _pins[i]);
      if (distance < nearestDistance) {
        nearestDistance = distance;
        nearest = i;
      }
    }
    if (nearestDistance < 300) _pins.removeAt(nearest);
  }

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
      switch (event) {
        case MouseMotionEvent(:final dx, :final dy):
          final size = _viewportSize;
          final moved = _cursorPos + Offset(dx, dy);
          _cursor = Offset(
            moved.dx.clamp(0.0, size.width),
            moved.dy.clamp(0.0, size.height),
          );
          if (_leftHeld) _panBy(Offset(dx, dy));
        case MouseWheelEvent(:final vertical, :final horizontal):
          _panBy(Offset(horizontal * 40, -vertical * 40));
        case EmulatedMouseButtonEvent(
          button: MouseButton.left,
          :final isPressed,
        ):
          _leftHeld = isPressed;
          if (isPressed) {
            _leftDownAt = _cursorPos;
          } else if (_leftDownAt != null &&
              (_cursorPos - _leftDownAt!).distance < 6 &&
              _mapReady) {
            _pins.add(_mapController.camera.screenOffsetToLatLng(_cursorPos));
            _leftDownAt = null;
          } else {
            _leftDownAt = null;
          }
        case EmulatedMouseButtonEvent(
          button: MouseButton.middle,
          isPressed: true,
        ):
          if (_mapReady) {
            final camera = _mapController.camera;
            _mapController.moveAndRotate(
              camera.screenOffsetToLatLng(_cursorPos),
              camera.zoom,
              camera.rotation,
            );
          }
        case EmulatedMouseButtonEvent(
          button: MouseButton.right,
          isPressed: true,
        ):
          _removeNearestPin();
        default:
          break;
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _devices.dispose();
    _mapController.dispose();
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
            // The pad is smooth matte: its dot texture takes the pad color.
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
                      'Touchpad',
                      style: Theme.of(context).textTheme.titleMedium,
                    );
                    final picker = SegmentedButton<_TouchpadSystem>(
                      segments: [
                        for (final system in _TouchpadSystem.values)
                          ButtonSegment(
                            value: system,
                            label: Text(system.label),
                          ),
                      ],
                      selected: {_system},
                      showSelectedIcon: false,
                      onSelectionChanged: (selected) =>
                          _selectSystem(selected.single),
                    );
                    // Title and picker side by side need a wide screen;
                    // stacked, they fit a narrow one.
                    return constraints.maxWidth >= 520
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
                    _viewportSize = Size(constraints.maxWidth, _sceneHeight);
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
                          FlutterMap(
                            mapController: _mapController,
                            options: MapOptions(
                              initialCenter: _cities.first.center,
                              initialZoom: 13,
                              minZoom: 3,
                              maxZoom: 18,
                              backgroundColor: const Color(0xFF0D1117),
                              interactionOptions: const InteractionOptions(
                                flags: InteractiveFlag.none,
                              ),
                              onMapReady: () => _mapReady = true,
                            ),
                            children: [
                              TileLayer(
                                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                                userAgentPackageName: 'com.example.flutter_layered_keyboard_example',
                                tileDisplay: TileDisplay.instantaneous(),
                                errorTileCallback: (_, _, _) {},
                              ),
                              MarkerLayer(
                                markers: [
                                  for (final pin in _pins)
                                    Marker(
                                      point: pin,
                                      width: 20,
                                      height: 20,
                                      child: Container(
                                        width: 14,
                                        height: 14,
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFC1272D),
                                          shape: BoxShape.circle,
                                          border: Border.all(
                                            color: Colors.white,
                                            width: 2,
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              ExpandableAttributionLayer(
                                expandedBuilder: (context) =>
                                    const Text('© OpenStreetMap contributors'),
                              ),
                            ],
                          ),
                          Positioned(
                            left: 12,
                            top: 12,
                            child: Text(
                              '${_cities[_cityIndex].name} · ${_pins.length} pins',
                              key: const Key('city-name'),
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.85),
                                fontWeight: FontWeight.w700,
                                shadows: const [
                                  Shadow(color: Colors.black, blurRadius: 4),
                                ],
                              ),
                            ),
                          ),
                          Positioned(
                            left: cursor.dx - 6,
                            top: cursor.dy - 6,
                            child: Container(
                              width: 12,
                              height: 12,
                              decoration: BoxDecoration(
                                color: Colors.white,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: Colors.black54,
                                  width: 2,
                                ),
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
                  'Drag to move the cursor, tap to drop a pin, double-tap '
                  'to zoom in (two fingers zoom out). Hold the left '
                  'button — or tap twice and keep dragging — to pan; '
                  'pinch, scroll and three-finger swipes explore the map.',
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: colorScheme.onSurfaceVariant),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _StatusChip(
                      'Mouse',
                      mouse.buttons.isEmpty
                          ? 'nothing held'
                          : mouse.buttons
                                .map((button) => button.name)
                                .join(', '),
                    ),
                    ListenableBuilder(
                      listenable: _controller,
                      builder: (context, _) => _StatusChip(
                        'Layers',
                        _controller.activeLayerNames.join(' > '),
                        valueKey: const Key('touchpad-layer'),
                      ),
                    ),
                    _StatusChip(
                      'Gesture',
                      _gestureText,
                      valueKey: const Key('touchpad-gesture'),
                    ),
                  ],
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
                          'No events yet — touch the pad.',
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
        LayeredKeyboard(
          controller: _controller,
          theme: theme,
          sizing: const KeyboardSizing(bodyUnits: 5.2),
        ),
      ],
    );
  }
}

/// The map viewport's height.
const _sceneHeight = 230.0;

/// The system whose shortcuts the touchpad sends.
enum _TouchpadSystem {
  macos('macOS', TouchpadBinding.macos),
  windows('Windows', TouchpadBinding.windows),
  gnome('GNOME', TouchpadBinding.gnome);

  const _TouchpadSystem(this.label, this.gestures);

  final String label;
  final TouchpadBinding gestures;
}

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

/// One real city the three-finger swipe flies to.
class _City {
  const _City(this.name, this.center);

  final String name;
  final LatLng center;
}

const _cities = [
  _City('Kyoto', LatLng(35.0116, 135.7681)),
  _City('Lisbon', LatLng(38.7223, -9.1393)),
  _City('Denver', LatLng(39.7392, -104.9903)),
];

const _layout = KeyboardLayout(
  'touchpad',
  ColumnNode([
    LayoutChild.flex(
      RowNode([
        LayoutChild.flex(
          KeySlot('left', shape: KeyShape.custom(_leftButtonShape)),
          3.8,
        ),
        LayoutChild.flex(
          KeySlot('middle', shape: KeyShape.custom(_middleButtonShape)),
          1.9,
        ),
        LayoutChild.flex(
          KeySlot('right', shape: KeyShape.custom(_rightButtonShape)),
          3.8,
        ),
      ]),
      1,
    ),
    LayoutChild.flex(RegionSlot('pad'), 4.2),
  ]),
);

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

const _bindings = {
  'left': KeyBinding(
    action: KeyboardAction.mouseButton(MouseButton.left),
    semanticLabel: 'Left button',
    labelBuilder: _redStripeLabel,
  ),
  'middle': KeyBinding(
    action: KeyboardAction.mouseButton(MouseButton.middle),
    semanticLabel: 'Middle button',
    labelBuilder: _ledDotsLabel,
  ),
  'right': KeyBinding(
    action: KeyboardAction.mouseButton(MouseButton.right),
    semanticLabel: 'Right button',
    labelBuilder: _redStripeLabel,
  ),
};

KeyboardKeymap _buildKeymap(_TouchpadSystem system) => KeyboardKeymap(
  name: 'touchpad',
  defaultLayerName: 'base',
  layouts: const [_layout],
  sensors: const {
    'pad': TouchpadSensor(
      scrolling: TouchpadScrolling(enableCoasting: true),
      // Fingers land a human beat apart, not together: three fingers
      // in a row still count as one three-finger gesture.
      landingGrace: Duration(milliseconds: 120),
      enableTapAndDrag: true,
      enableDragLock: true,
    ),
  },
  layers: [
    KeyboardLayer(
      name: 'base',
      layoutId: 'touchpad',
      bindings: _bindings,
      // Double-taps zoom at the cursor (answered in _onKeyEvent); the
      // taps themselves must not click through to pin drops.
      sensorBindings: {
        'pad': TouchpadBinding(
          oneFingerDoubleTap: KeyboardAction.custom('zoomIn'),
          twoFingerDoubleTap: KeyboardAction.custom('zoomOut'),
        ).over(system.gestures),
      },
    ),
  ],
);
