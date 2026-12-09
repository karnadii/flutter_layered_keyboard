import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

/// The four gamepad demo styles.
///
/// Each style places shaped keys and touch regions freely on its own
/// [CanvasNode], so together they show the layout features.
enum GamepadStyle {
  /// Asymmetric sticks, the left one above the D-pad.
  offsetSticks('Offset sticks'),

  /// Two sticks side by side, below a D-pad and the face buttons.
  symmetricSticks('Symmetric sticks'),

  /// A wide pad with a screen gap between the two control sides.
  handheld('Handheld'),

  /// Two trackpads under small sticks, with a radial edit menu.
  twinTrackpads('Twin trackpads');

  const GamepadStyle(this.label);

  /// The name shown in the style picker.
  final String label;

  /// The keymap of this style.
  KeyboardKeymap get keymap => switch (this) {
    offsetSticks => _offsetKeymap,
    symmetricSticks => _symmetricKeymap,
    handheld => _handheldKeymap,
    twinTrackpads => _twinTrackpadKeymap,
  };

  /// The layout of this style.
  KeyboardLayout get layout => switch (this) {
    offsetSticks => _offsetLayout,
    symmetricSticks => _symmetricLayout,
    handheld => _handheldLayout,
    twinTrackpads => _twinTrackpadLayout,
  };

  /// The width to height ratio of this style's canvas.
  double get aspectRatio {
    final canvas = layout.root as CanvasNode;
    return canvas.width / canvas.height;
  }
}

/// A round face button [id] at ([x], [y]).
PlacedChild _button(String id, double x, double y, {double size = 1.2}) =>
    PlacedChild(
      KeySlot(KeyId(id), shape: const KeyShape.ellipse()),
      x: x,
      y: y,
      width: size,
      height: size,
    );

/// A pill key [id] at ([x], [y]), for shoulders and Select/Start.
PlacedChild _pill(
  String id,
  double x,
  double y, {
  double width = 1.3,
  double height = 0.8,
}) => PlacedChild(
  KeySlot(KeyId(id), shape: const KeyShape.stadium()),
  x: x,
  y: y,
  width: width,
  height: height,
);

/// A round stick region [id] at ([x], [y]).
PlacedChild _stick(String id, double x, double y, {double size = 2.8}) =>
    _region(
      id,
      x: x,
      y: y,
      width: size,
      height: size,
      shape: const KeyShape.ellipse(),
    );

/// A region [id] at ([x], [y]) with an optional [shape].
PlacedChild _region(
  String id, {
  required double x,
  required double y,
  required double width,
  required double height,
  KeyShape shape = const KeyShape.roundedRectangle(radius: 0.18),
}) => PlacedChild(
  RegionSlot(id, shape: shape),
  x: x,
  y: y,
  width: width,
  height: height,
);

/// A pad with offset sticks: the left stick above the D-pad, the right one
/// below a diamond of face buttons.
final _offsetLayout = KeyboardLayout(
  'offsetSticks',
  CanvasNode(
    width: 12,
    height: 8,
    children: [
      _pill('l1', 0.4, 0.2, width: 3.2, height: 0.7),
      _pill('r1', 8.4, 0.2, width: 3.2, height: 0.7),
      // Face buttons in a diamond on the upper right.
      _button('y', 9.4, 1.0),
      _button('x', 8.1, 2.3),
      _button('b', 10.7, 2.3),
      _button('a', 9.4, 3.6),
      // Left stick above the D-pad.
      _stick('leftStick', 0.6, 1.4),
      _region('dpad', x: 0.5, y: 4.8, width: 3.0, height: 2.8),
      // Right stick below the face buttons, a trigger between them.
      _stick('rightStick', 8.8, 5.0),
      _region(
        'rightTrigger',
        x: 4.4,
        y: 5.4,
        width: 3.2,
        height: 1.6,
        shape: const KeyShape.roundedRectangle(radius: 0.4),
      ),
      // Select and Start between the clusters.
      _pill('select', 4.9, 3.4),
      _pill('start', 6.6, 3.4),
    ],
  ),
);

/// A symmetric pad: D-pad and numbered buttons above, two sticks below and a
/// wide trackpad in the top middle.
final _symmetricLayout = KeyboardLayout(
  'symmetricSticks',
  CanvasNode(
    width: 12,
    height: 8,
    children: [
      _pill('l1', 0.4, 0.2, width: 3.2, height: 0.7),
      _pill('r1', 8.4, 0.2, width: 3.2, height: 0.7),
      // D-pad upper left.
      _region('dpad', x: 0.6, y: 1.1, width: 2.8, height: 2.8),
      // Trackpad across the top middle.
      _region(
        'trackpad',
        x: 3.9,
        y: 1.1,
        width: 4.0,
        height: 2.2,
        shape: const KeyShape.roundedRectangle(radius: 0.12),
      ),
      // Numbered face buttons upper right.
      _button('one', 9.3, 1.1),
      _button('two', 8.1, 2.4),
      _button('three', 10.5, 2.4),
      _button('four', 9.3, 3.7),
      _pill('select', 4.9, 3.9, width: 1.2, height: 0.7),
      _pill('start', 6.5, 3.9, width: 1.2, height: 0.7),
      // Two sticks side by side in the lower middle.
      _stick('leftStick', 3.2, 5.0, size: 2.6),
      _stick('rightStick', 6.2, 5.0, size: 2.6),
    ],
  ),
);

/// A wide handheld: a stick over a D-pad on the left, face buttons over a
/// pointing stick on the right, and an empty screen gap between them.
final _handheldLayout = KeyboardLayout(
  'handheld',
  CanvasNode(
    width: 16,
    height: 8,
    children: [
      _pill('l1', 1.0, 0.2, width: 3.0, height: 0.8),
      _pill('r1', 12.0, 0.2, width: 3.0, height: 0.8),
      // Left side: stick above the D-pad.
      _stick('leftStick', 1.4, 1.2, size: 2.4),
      _region('dpad', x: 1.2, y: 3.9, width: 2.8, height: 2.8),
      // Right side: face buttons above the pointing stick.
      _button('a', 12.45, 1.2, size: 1.1),
      _button('b', 11.3, 2.4, size: 1.1),
      _button('x', 13.6, 2.4, size: 1.1),
      _button('y', 12.45, 3.6, size: 1.1),
      _region(
        'pointingStick',
        x: 11.6,
        y: 5.2,
        width: 3.0,
        height: 1.8,
        shape: const KeyShape.roundedRectangle(radius: 0.3),
      ),
      // The screen gap holds the volume wheel.
      _region(
        'volume',
        x: 5.4,
        y: 1.4,
        width: 1.8,
        height: 4.2,
        shape: const KeyShape.roundedRectangle(radius: 0.5),
      ),
      _pill('select', 7.0, 6.4, width: 1.2, height: 0.7),
      _pill('start', 8.6, 6.4, width: 1.2, height: 0.7),
    ],
  ),
);

/// Twin trackpads: small sticks above two trackpads, a D-pad and face buttons
/// at the top, and a radial edit menu between the sticks.
final _twinTrackpadLayout = KeyboardLayout(
  'twinTrackpads',
  CanvasNode(
    width: 12,
    height: 8,
    children: [
      // D-pad upper left and face buttons upper right.
      _region('dpad', x: 0.6, y: 0.6, width: 2.4, height: 2.4),
      _button('y', 8.9, 0.4, size: 1.1),
      _button('x', 7.9, 1.5, size: 1.1),
      _button('b', 10.0, 1.5, size: 1.1),
      _button('a', 8.9, 2.6, size: 1.1),
      // Small sticks above the trackpads.
      _stick('leftStick', 1.8, 3.4, size: 1.8),
      _stick('rightStick', 7.8, 3.9, size: 1.8),
      // Edit menu between the sticks.
      _region(
        'radial',
        x: 5.3,
        y: 2.8,
        width: 1.4,
        height: 1.8,
        shape: const KeyShape.roundedRectangle(radius: 0.2),
      ),
      // Twin trackpads in the lower half.
      _region(
        'leftTrackpad',
        x: 0.6,
        y: 5.6,
        width: 4.8,
        height: 1.9,
        shape: const KeyShape.roundedRectangle(radius: 0.12),
      ),
      _region(
        'rightTrackpad',
        x: 6.6,
        y: 5.8,
        width: 4.8,
        height: 1.8,
        shape: const KeyShape.roundedRectangle(radius: 0.12),
      ),
    ],
  ),
);

/// A gamepad button key with a short label.
KeyBinding _buttonKey(GamepadButton button, String label) =>
    KeyBinding(action: KeyboardAction.gamepadButton(button), label: label);

/// The A/B/X/Y face buttons, by id.
Map<String, KeyBinding> get _padKeys => {
  'a': _buttonKey(GamepadButton.south, 'A'),
  'b': _buttonKey(GamepadButton.east, 'B'),
  'x': _buttonKey(GamepadButton.west, 'X'),
  'y': _buttonKey(GamepadButton.north, 'Y'),
};

/// A Select pill.
KeyBinding get _select =>
    _buttonKey(GamepadButton.select, 'SELECT').copyWith(role: KeyRole.primary);

/// A Start pill.
KeyBinding get _start =>
    _buttonKey(GamepadButton.start, 'START').copyWith(role: KeyRole.primary);

/// A shoulder pill.
KeyBinding get _l1 => _buttonKey(GamepadButton.leftShoulder, 'L1');
KeyBinding get _r1 => _buttonKey(GamepadButton.rightShoulder, 'R1');

/// A hat D-pad with a south-button centre.
const _hatDPad = DPadRegion(
  output: DPadOutput.hat(),
  centerAction: KeyboardAction.gamepadButton(GamepadButton.south),
  semanticLabel: 'Direction pad',
);

/// Builds a one-layer keymap for [style] and [layout].
KeyboardKeymap _keymap(
  GamepadStyle style,
  KeyboardLayout layout, {
  required Map<String, KeyBinding> keys,
  required Map<String, KeyboardRegion> regions,
}) => KeyboardKeymap(
  name: style.name,
  defaultLayerName: 'default',
  layouts: {layout.id: layout},
  layers: {
    'default': KeyboardLayer(
      name: 'default',
      layoutId: layout.id,
      bindings: {
        for (final entry in keys.entries) KeyId(entry.key): entry.value,
      },
      regions: regions,
    ),
  },
);

final _offsetKeymap = _keymap(
  GamepadStyle.offsetSticks,
  _offsetLayout,
  keys: {'l1': _l1, 'r1': _r1, ..._padKeys, 'select': _select, 'start': _start},
  regions: {
    'leftStick': const JoystickRegion(
      output: StickOutput.leftStick(),
      semanticLabel: 'Left stick',
    ),
    'rightStick': const JoystickRegion(
      output: StickOutput.rightStick(),
      semanticLabel: 'Right stick',
    ),
    'dpad': _hatDPad,
    'rightTrigger': const TriggerRegion(
      target: TriggerTarget.right(),
      semanticLabel: 'Right trigger',
    ),
  },
);

final _symmetricKeymap = _keymap(
  GamepadStyle.symmetricSticks,
  _symmetricLayout,
  keys: {
    'l1': _l1,
    'r1': _r1,
    'one': _buttonKey(GamepadButton.west, '1'),
    'two': _buttonKey(GamepadButton.south, '2'),
    'three': _buttonKey(GamepadButton.east, '3'),
    'four': _buttonKey(GamepadButton.north, '4'),
    'select': _select,
    'start': _start,
  },
  regions: {
    'dpad': _hatDPad,
    'trackpad': const TrackpadRegion(semanticLabel: 'Touch pad'),
    'leftStick': const JoystickRegion(
      output: StickOutput.leftStick(),
      semanticLabel: 'Left stick',
    ),
    'rightStick': const JoystickRegion(
      output: StickOutput.rightStick(),
      semanticLabel: 'Right stick',
    ),
  },
);

final _handheldKeymap = _keymap(
  GamepadStyle.handheld,
  _handheldLayout,
  keys: {'l1': _l1, 'r1': _r1, ..._padKeys, 'select': _select, 'start': _start},
  regions: {
    'leftStick': const JoystickRegion(
      output: StickOutput.leftStick(),
      semanticLabel: 'Left stick',
    ),
    'dpad': _hatDPad,
    'pointingStick': const PointingStickRegion(semanticLabel: 'Pointing stick'),
    'volume': const WheelRegion(
      output: WheelOutput.actions(
        increase: KeyboardAction.key(ConsumerKeys.volumeUp),
        decrease: KeyboardAction.key(ConsumerKeys.volumeDown),
      ),
      semanticLabel: 'Volume',
    ),
  },
);

final _twinTrackpadKeymap = _keymap(
  GamepadStyle.twinTrackpads,
  _twinTrackpadLayout,
  keys: _padKeys,
  regions: {
    'dpad': _hatDPad,
    'leftStick': const JoystickRegion(
      output: StickOutput.leftStick(),
      semanticLabel: 'Left stick',
    ),
    'rightStick': const JoystickRegion(
      output: StickOutput.rightStick(),
      semanticLabel: 'Right stick',
    ),
    'leftTrackpad': const TrackpadRegion(semanticLabel: 'Left trackpad'),
    'rightTrackpad': const TrackpadRegion(semanticLabel: 'Right trackpad'),
    'radial': const RadialMenuRegion(
      semanticLabel: 'Edit actions',
      items: [
        RadialMenuItem(action: KeyboardAction.custom('copy'), label: 'Copy'),
        RadialMenuItem(action: KeyboardAction.custom('paste'), label: 'Paste'),
        RadialMenuItem(
          action: KeyboardAction.custom('selectAll'),
          label: 'Select all',
        ),
        RadialMenuItem(action: KeyboardAction.custom('undo'), label: 'Undo'),
      ],
    ),
  },
);
