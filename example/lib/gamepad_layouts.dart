import 'package:flutter/widgets.dart' show Axis, BorderSide, Color;
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

/// The four gamepad demo styles.
///
/// Each style places shaped keys and touch sensors freely on its own
/// [CanvasNode], so together they show the layout features. They also
/// differ in behaviour, not only in where things sit: the symmetric pad's
/// sticks have a dead zone and a bent curve, the handheld's left stick
/// floats from where the finger lands, and its throttle stays where the
/// finger leaves it.
enum GamepadStyle {
  /// Asymmetric sticks, the left one above the D-pad.
  offsetSticks('Offset sticks'),

  /// Two sticks side by side, below a D-pad and the face buttons.
  symmetricSticks('Symmetric sticks'),

  /// A wide pad with a screen gap between the two control sides.
  handheld('Handheld'),

  /// Two touchpads under small sticks, with a radial edit menu.
  twinTouchpads('Twin touchpads'),

  /// Key groups: a D-pad formed from its arms, an inverted-T and ABXY
  /// face buttons on a round plate, all ordinary keys.
  keyGroups('Key groups');

  const GamepadStyle(this.label);

  /// The name shown in the style picker.
  final String label;

  /// The keymap of this style.
  Keymap get keymap => switch (this) {
    offsetSticks => _offsetKeymap,
    symmetricSticks => _symmetricKeymap,
    handheld => _handheldKeymap,
    twinTouchpads => _twinTouchpadKeymap,
    keyGroups => _groupsKeymap,
  };

  /// The layout of this style.
  KeyboardLayout get layout => switch (this) {
    offsetSticks => _offsetLayout,
    symmetricSticks => _symmetricLayout,
    handheld => _handheldLayout,
    twinTouchpads => _twinTouchpadLayout,
    keyGroups => _groupsLayout,
  };

  /// The width to height ratio of this style's canvas.
  double get aspectRatio {
    final canvas = layout.root as CanvasNode;
    return canvas.width / canvas.height;
  }
}

/// A round face button [id] at ([x], [y]).
CanvasChild _button(String id, double x, double y, {double size = 1.2}) =>
    CanvasChild(
      KeySlot(id, shape: const KeyShape.ellipse()),
      x: x,
      y: y,
      width: size,
      height: size,
    );

/// A pill key [id] at ([x], [y]), for shoulders and Select/Start.
CanvasChild _pill(
  String id,
  double x,
  double y, {
  double width = 1.3,
  double height = 0.8,
}) => CanvasChild(
  KeySlot(id, shape: const KeyShape.stadium()),
  x: x,
  y: y,
  width: width,
  height: height,
);

/// A round stick sensor [id] at ([x], [y]).
CanvasChild _stick(String id, double x, double y, {double size = 2.8}) =>
    _sensor(
      id,
      x: x,
      y: y,
      width: size,
      height: size,
      shape: const KeyShape.ellipse(),
    );

/// A sensor [id] at ([x], [y]) with an optional [shape].
CanvasChild _sensor(
  String id, {
  required double x,
  required double y,
  required double width,
  required double height,
  KeyShape shape = const KeyShape.roundedRectangle(radius: 0.18),
}) => CanvasChild(
  SensorSlot(id, shape: shape),
  x: x,
  y: y,
  width: width,
  height: height,
);

/// The round D-pad sensor at ([x], [y]).
CanvasChild _dpad(double x, double y, {double size = 2.9}) => _sensor(
  'dpad',
  x: x,
  y: y,
  width: size,
  height: size,
  shape: const KeyShape.ellipse(),
);

/// Four face buttons in a diamond around ([x], [y]), from the top clockwise.
List<CanvasChild> _diamond(
  List<String> ids,
  double x,
  double y, {
  double size = 1.25,
  double spread = 1.25,
}) => [
  _button(ids[0], x - size / 2, y - spread - size / 2, size: size),
  _button(ids[1], x + spread - size / 2, y - size / 2, size: size),
  _button(ids[2], x - size / 2, y + spread - size / 2, size: size),
  _button(ids[3], x - spread - size / 2, y - size / 2, size: size),
];

/// The analog triggers over the shoulder buttons of a 12 wide pad.
List<CanvasChild> get _shoulders => [
  for (final (id, x) in const [('leftTrigger', 0.3), ('rightTrigger', 8.1)])
    _sensor(
      id,
      x: x,
      y: 0.1,
      width: 3.6,
      height: 1.05,
      shape: const KeyShape.stadium(),
    ),
  _pill('l1', 0.3, 1.3, width: 3.6),
  _pill('r1', 8.1, 1.3, width: 3.6),
];

/// A pad with offset sticks: the left stick high and the D-pad low, the face
/// buttons high and the right stick low.
final _offsetLayout = KeyboardLayout(
  'offsetSticks',
  CanvasNode(
    width: 12,
    height: 9,
    children: [
      ..._shoulders,
      _stick('leftStick', 0.3, 2.4, size: 3.2),
      ..._diamond(const ['y', 'b', 'a', 'x'], 9.95, 4.05),
      _pill('home', 5.2, 2.35, width: 1.6, height: 0.75),
      _pill('select', 4.2, 3.6, width: 1.6, height: 0.75),
      _pill('start', 6.2, 3.6, width: 1.6, height: 0.75),
      _dpad(2.4, 5.95),
      _stick('rightStick', 6.7, 5.95, size: 2.9),
    ],
  ),
);

/// A symmetric pad: D-pad and numbered buttons above, two sticks below and a
/// wide touchpad in the top middle.
final _symmetricLayout = KeyboardLayout(
  'symmetricSticks',
  CanvasNode(
    width: 12,
    height: 9,
    children: [
      ..._shoulders,
      _dpad(0.3, 2.5, size: 3.1),
      _sensor(
        'touchpad',
        x: 3.8,
        y: 2.3,
        width: 4.1,
        height: 2.5,
        shape: const KeyShape.roundedRectangle(radius: 0.12),
      ),
      ..._diamond(const ['four', 'three', 'two', 'one'], 9.95, 4.05),
      _pill('home', 4.85, 1.35, width: 1.9, height: 0.7),
      _pill('select', 4.1, 5, width: 1.6, height: 0.7),
      _pill('start', 6.0, 5, width: 1.6, height: 0.7),
      _stick('leftStick', 2.8, 6, size: 2.9),
      _stick('rightStick', 6.2, 6, size: 2.9),
    ],
  ),
);

/// A wide handheld: triggers and shoulders over a stick and D-pad on the
/// left, face buttons over a pointing stick on the right, and the volume
/// wheel and throttle between them.
final _handheldLayout = KeyboardLayout(
  'handheld',
  CanvasNode(
    width: 16,
    height: 9,
    children: [
      _sensor(
        'leftTrigger',
        x: 0.4,
        y: 0.1,
        width: 3.6,
        height: 0.95,
        shape: const KeyShape.stadium(),
      ),
      _sensor(
        'rightTrigger',
        x: 12,
        y: 0.1,
        width: 3.6,
        height: 0.95,
        shape: const KeyShape.stadium(),
      ),
      _pill('home', 7.0, 0.15, width: 2.0, height: 0.85),
      _pill('l1', 0.4, 1.2, width: 3.6, height: 0.9),
      _pill('r1', 12.0, 1.2, width: 3.6, height: 0.9),
      _stick('leftStick', 0.6, 2.4, size: 3.1),
      _sensor(
        'throttle',
        x: 5.3,
        y: 2.4,
        width: 1.4,
        height: 4.4,
        shape: const KeyShape.stadium(),
      ),
      _sensor(
        'volume',
        x: 7.1,
        y: 2.4,
        width: 1.8,
        height: 4.4,
        shape: const KeyShape.stadium(),
      ),
      _dpad(0.7, 5.8),
      ..._diamond(
        const ['y', 'b', 'a', 'x'],
        13.8,
        4.1,
        size: 1.3,
        spread: 1.3,
      ),
      _sensor(
        'pointingStick',
        x: 12.7,
        y: 6.3,
        width: 2.2,
        height: 2.2,
        shape: const KeyShape.ellipse(),
      ),
      _pill('select', 5.9, 7.4, width: 1.9, height: 0.9),
      _pill('start', 8.2, 7.4, width: 1.9, height: 0.9),
    ],
  ),
);

/// Twin touchpads: a full shoulder row, a D-pad and face buttons at the top,
/// two small sticks, and a radial edit menu above two large touchpads.
final _twinTouchpadLayout = KeyboardLayout(
  'twinTouchpads',
  CanvasNode(
    width: 12,
    height: 10.8,
    children: [
      ..._shoulders,
      _dpad(0.3, 2.4),
      _sensor(
        'radial',
        x: 5,
        y: 2.4,
        width: 2,
        height: 2,
        shape: const KeyShape.ellipse(),
      ),
      ..._diamond(
        const ['y', 'b', 'a', 'x'],
        10.1,
        4.0,
        size: 1.25,
        spread: 1.25,
      ),
      _pill('select', 3.9, 4.7, width: 1.4, height: 0.65),
      _pill('home', 5.45, 4.7, width: 1.4, height: 0.65),
      _pill('start', 7.0, 4.7, width: 1.4, height: 0.65),
      _stick('leftStick', 3.4, 5.5, size: 2.2),
      _stick('rightStick', 6.3, 5.5, size: 2.2),
      _sensor(
        'leftTouchpad',
        x: 0.2,
        y: 8.0,
        width: 5.6,
        height: 2.5,
        shape: const KeyShape.roundedRectangle(radius: 0.12),
      ),
      _sensor(
        'rightTouchpad',
        x: 6.2,
        y: 8.0,
        width: 5.6,
        height: 2.5,
        shape: const KeyShape.roundedRectangle(radius: 0.12),
      ),
    ],
  ),
);

/// Key groups: a cross D-pad from its arms on their union plate, an
/// inverted-T of arrows, and ABXY face buttons on a round plate. Every
/// member is an ordinary key: the arms press the gamepad's D-pad buttons
/// and the arrows type arrow keys like any others.
final _groupsLayout = KeyboardLayout(
  'keyGroups',
  CanvasNode(
    width: 11,
    height: 3,
    children: [
      CanvasChild(
        KeyGroupNode(
          id: 'dpad',
          width: 3,
          height: 3,
          outline: const KeyGroupOutline.union(padding: 0.08),
          semanticLabel: 'D-pad',
          members: const [
            CanvasChild(
              KeySlot('dpad.up', shape: KeyShape.roundedRectangle()),
              x: 1,
              y: 0,
              width: 1,
              height: 1,
            ),
            CanvasChild(
              KeySlot('dpad.right', shape: KeyShape.roundedRectangle()),
              x: 2,
              y: 1,
              width: 1,
              height: 1,
            ),
            CanvasChild(
              KeySlot('dpad.down', shape: KeyShape.roundedRectangle()),
              x: 1,
              y: 2,
              width: 1,
              height: 1,
            ),
            CanvasChild(
              KeySlot('dpad.left', shape: KeyShape.roundedRectangle()),
              x: 0,
              y: 1,
              width: 1,
              height: 1,
            ),
          ],
        ),
        x: 0,
        y: 0,
        width: 3,
        height: 3,
      ),
      CanvasChild(
        KeyGroups.invertedT(id: 'arrows'),
        x: 4,
        y: 0.5,
        width: 3,
        height: 2,
      ),
      CanvasChild(
        KeyGroups.diamond(
          id: 'face',
          top: 'y',
          right: 'b',
          bottom: 'a',
          left: 'x',
        ),
        x: 8,
        y: 0,
        width: 3,
        height: 3,
      ),
    ],
  ),
);

/// A D-pad direction key with a short label.
KeyBinding _dpadKey(DPadDirection direction, String label) =>
    KeyBinding(action: KeyboardAction.gamepadDPad(direction), label: label);

final _groupsKeymap = _keymap(
  GamepadStyle.keyGroups,
  _groupsLayout,
  keys: {
    'dpad.up': _dpadKey(DPadDirection.up, '\u2191'),
    'dpad.right': _dpadKey(DPadDirection.right, '\u2192'),
    'dpad.down': _dpadKey(DPadDirection.down, '\u2193'),
    'dpad.left': _dpadKey(DPadDirection.left, '\u2190'),
    'up': const KeyBinding(action: KeyboardAction.arrowUp(), label: '\u2191'),
    'left': const KeyBinding(
      action: KeyboardAction.arrowLeft(),
      label: '\u2190',
    ),
    'down': const KeyBinding(
      action: KeyboardAction.arrowDown(),
      label: '\u2193',
    ),
    'right': const KeyBinding(
      action: KeyboardAction.arrowRight(),
      label: '\u2192',
    ),
    ..._padKeys,
  },
  controls: const {},
);

/// A gamepad button key with a short label.
KeyBinding _buttonKey(GamepadButton button, String label) =>
    KeyBinding(action: KeyboardAction.gamepadButton(button), label: label);

/// A face button in its pad's colour, as an Xbox pad prints them:
/// green A, red B, blue X, yellow Y.
///
/// A face button in its pad's colour, as an Xbox pad prints them: the
/// key style carries the printed base and pressed colours and the label
/// colour, whatever theme the keyboard is showing.
KeyBinding _faceKey(
  GamepadButton button,
  String label,
  Color base,
  Color pressed, {
  Color text = const Color(0xFFFFFFFF),
}) => KeyBinding(
  action: KeyboardAction.gamepadButton(button),
  label: label,
  style: KeyStyle(
    color: base,
    pressedColor: pressed,
    textColor: text,
    border: BorderSide(color: pressed),
  ),
);

/// The A/B/X/Y face buttons, by id.
Map<String, KeyBinding> get _padKeys => {
  'a': _faceKey(
    GamepadButton.south,
    'A',
    const Color(0xFF1E9E4A),
    const Color(0xFF46B96E),
  ),
  'b': _faceKey(
    GamepadButton.east,
    'B',
    const Color(0xFFD83A2E),
    const Color(0xFFE85D52),
  ),
  'x': _faceKey(
    GamepadButton.west,
    'X',
    const Color(0xFF2B6FD4),
    const Color(0xFF5E8FE0),
  ),
  'y': _faceKey(
    GamepadButton.north,
    'Y',
    const Color(0xFFDE9C07),
    const Color(0xFFF2BE45),
    text: const Color(0xFF241A00),
  ),
};

/// A Select pill.
KeyBinding get _select => _buttonKey(GamepadButton.select, 'SEL');

/// A Start pill.
KeyBinding get _start => _buttonKey(GamepadButton.start, 'START');

/// The Home pill, which the page answers with rumble.
KeyBinding get _home => _buttonKey(GamepadButton.home, 'HOME');

/// A shoulder pill.
KeyBinding get _l1 => _buttonKey(GamepadButton.leftShoulder, 'L1');
KeyBinding get _r1 => _buttonKey(GamepadButton.rightShoulder, 'R1');

/// The buttons under the sticks, which have no keycap of their own.
KeyBinding get _l3 => _buttonKey(GamepadButton.leftStickPress, 'L3');
KeyBinding get _r3 => _buttonKey(GamepadButton.rightStickPress, 'R3');

/// The D-pad's centre button, pressed by starting a touch in the middle.
KeyBinding get _centre => _buttonKey(GamepadButton.misc1, 'OK');

/// The triggers' digital clicks, pressed past their threshold.
KeyBinding get _ltClick => _buttonKey(GamepadButton.misc2, 'L2');
KeyBinding get _rtClick => _buttonKey(GamepadButton.misc3, 'R2');

/// A four-way hat D-pad, drawn as a cross.
const _Control _hatCross = (
  DPadSensor(pressKeyId: 'dpadCentre', semanticLabel: 'Direction pad'),
  DirectionBinding.hat(),
);

/// An eight-way hat D-pad, drawn as a disc.
const _Control _hatDisc = (
  DPadSensor(
    directions: 8,
    pressKeyId: 'dpadCentre',
    semanticLabel: 'Direction pad',
  ),
  DirectionBinding.hat(),
);

/// The two analog triggers, which slide sideways along the top edge and
/// click a spare button when pulled most of the way.
const _triggers = <String, _Control>{
  'leftTrigger': (
    TriggerSensor(
      axis: Axis.horizontal,
      pressThreshold: 0.8,
      pressKeyId: 'ltClick',
      label: 'LT',
      semanticLabel: 'Left trigger',
    ),
    MotionBinding.leftTrigger(),
  ),
  'rightTrigger': (
    TriggerSensor(
      axis: Axis.horizontal,
      pressThreshold: 0.8,
      pressKeyId: 'rtClick',
      label: 'RT',
      semanticLabel: 'Right trigger',
    ),
    MotionBinding.rightTrigger(),
  ),
};

/// A sensor with what it does.
typedef _Control = (KeyboardSensor, SensorBinding);

/// The left stick, which clicks on a tap.
const _Control _leftStick = (
  JoystickSensor(pressKeyId: 'l3', label: 'L', semanticLabel: 'Left stick'),
  MotionBinding.leftStick(),
);

/// The right stick, which clicks on a tap.
const _Control _rightStick = (
  JoystickSensor(pressKeyId: 'r3', label: 'R', semanticLabel: 'Right stick'),
  MotionBinding.rightStick(),
);

/// Sticks with a dead zone and a finer centre, as a shooter pad shapes them.
const _Control _leftStickShaped = (
  JoystickSensor(
    response: StickResponse(deadZone: 0.18, exponent: 1.4),
    pressKeyId: 'l3',
    label: 'L',
    semanticLabel: 'Left stick',
  ),
  MotionBinding.leftStick(),
);

/// The shaped right stick.
const _Control _rightStickShaped = (
  JoystickSensor(
    response: StickResponse(deadZone: 0.18, exponent: 1.4),
    pressKeyId: 'r3',
    label: 'R',
    semanticLabel: 'Right stick',
  ),
  MotionBinding.rightStick(),
);

/// A left stick whose centre is where the finger lands.
const _Control _leftStickFloating = (
  JoystickSensor(
    origin: StickOrigin.floating,
    pressKeyId: 'l3',
    label: 'L',
    semanticLabel: 'Left stick',
  ),
  MotionBinding.leftStick(),
);

/// The handheld's throttle: a trigger that stays where the finger leaves
/// it, driving the gamepad's throttle auxiliary axis.
const _Control _throttle = (
  TriggerSensor(
    isSelfCentering: false,
    label: 'THR',
    semanticLabel: 'Throttle',
  ),
  MotionBinding.axis(AuxiliaryAxis.throttle),
);

/// Builds a one-layer keymap for [style] and [layout].
Keymap _keymap(
  GamepadStyle style,
  KeyboardLayout layout, {
  required Map<String, KeyBinding> keys,
  required Map<String, _Control> controls,
}) => Keymap(
  name: style.name,
  defaultLayerName: 'default',
  layouts: [layout],
  layers: [
    KeyboardLayer(
      name: 'default',
      layoutId: layout.id,
      bindings: {for (final entry in keys.entries) entry.key: entry.value},
      sensorBindings: {
        for (final MapEntry(:key, value: (_, binding)) in controls.entries)
          key: binding,
      },
    ),
  ],
  sensors: {
    for (final MapEntry(:key, value: (sensor, _)) in controls.entries)
      key: sensor,
  },
);

final _offsetKeymap = _keymap(
  GamepadStyle.offsetSticks,
  _offsetLayout,
  keys: {
    'l3': _l3,
    'r3': _r3,
    'l1': _l1,
    'r1': _r1,
    ..._padKeys,
    'select': _select,
    'start': _start,
    'home': _home,
    'dpadCentre': _centre,
    'ltClick': _ltClick,
    'rtClick': _rtClick,
  },
  controls: {
    'leftStick': _leftStick,
    'rightStick': _rightStick,
    'dpad': _hatCross,
    ..._triggers,
  },
);

final _symmetricKeymap = _keymap(
  GamepadStyle.symmetricSticks,
  _symmetricLayout,
  keys: {
    'l3': _l3,
    'r3': _r3,
    'l1': _l1,
    'r1': _r1,
    'one': _buttonKey(GamepadButton.west, '1'),
    'two': _buttonKey(GamepadButton.south, '2'),
    'three': _buttonKey(GamepadButton.east, '3'),
    'four': _buttonKey(GamepadButton.north, '4'),
    'select': _select,
    'start': _start,
    'home': _home,
    'dpadCentre': _centre,
    'ltClick': _ltClick,
    'rtClick': _rtClick,
  },
  controls: {
    'dpad': _hatDisc,
    ..._triggers,
    'touchpad': const (
      TouchpadSensor(semanticLabel: 'Touch pad'),
      TouchpadBinding(),
    ),
    'leftStick': _leftStickShaped,
    'rightStick': _rightStickShaped,
  },
);

final _handheldKeymap = _keymap(
  GamepadStyle.handheld,
  _handheldLayout,
  keys: {
    'l3': _l3,
    'l1': _l1,
    'r1': _r1,
    ..._padKeys,
    'select': _select,
    'start': _start,
    'home': _home,
    'dpadCentre': _centre,
    'ltClick': _ltClick,
    'rtClick': _rtClick,
  },
  controls: {
    'leftStick': _leftStickFloating,
    'dpad': _hatCross,
    ..._triggers,
    'throttle': _throttle,
    'pointingStick': const (
      PointingStickSensor(semanticLabel: 'Pointing stick'),
      DirectionBinding.arrows(),
    ),
    'volume': const (
      WheelSensor(semanticLabel: 'Volume'),
      StepBinding(
        increase: KeyboardAction.deviceKey(ConsumerKeys.volumeUp),
        decrease: KeyboardAction.deviceKey(ConsumerKeys.volumeDown),
      ),
    ),
  },
);

final _twinTouchpadKeymap = _keymap(
  GamepadStyle.twinTouchpads,
  _twinTouchpadLayout,
  keys: {
    ..._padKeys,
    'l3': _l3,
    'r3': _r3,
    'l1': _l1,
    'r1': _r1,
    'select': _select,
    'start': _start,
    'home': _home,
    'dpadCentre': _centre,
    'ltClick': _ltClick,
    'rtClick': _rtClick,
  },
  controls: {
    'dpad': _hatDisc,
    ..._triggers,
    'leftStick': _leftStick,
    'rightStick': _rightStick,
    'leftTouchpad': const (
      TouchpadSensor(semanticLabel: 'Left touchpad'),
      TouchpadBinding(),
    ),
    'rightTouchpad': const (
      TouchpadSensor(semanticLabel: 'Right touchpad'),
      TouchpadBinding(),
    ),
    'radial': const (
      RadialMenuSensor(semanticLabel: 'Edit actions'),
      RadialMenuBinding([
        RadialMenuItem(action: KeyboardAction.custom('copy'), label: 'Copy'),
        RadialMenuItem(action: KeyboardAction.custom('paste'), label: 'Paste'),
        RadialMenuItem(
          action: KeyboardAction.custom('selectAll'),
          label: 'Select all',
        ),
        RadialMenuItem(action: KeyboardAction.custom('undo'), label: 'Undo'),
      ]),
    ),
  },
);
