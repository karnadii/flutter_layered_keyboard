import 'package:flutter/widgets.dart'
    show
        BorderSide,
        BoxFit,
        Brightness,
        Color,
        EdgeInsets,
        FittedBox,
        Text,
        TextAlign,
        TextStyle;
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

/// The control deck of the handheld, as one shared layout.
///
/// The arrangement follows modern vertical retro handhelds: D-pad and face
/// buttons in the upper thumb spots, sticks demoted to the lower corners,
/// and system buttons in the center column. Every cartridge layer uses
/// this same layout; what changes per layer is what the controls *do*.
final KeyboardLayout layerBoyLayout = KeyboardLayout(
  'deck',
  CanvasNode(
    width: 12,
    height: 7,
    children: [
      _dpad(0.4, 0.45, size: 3.1),
      _stick('leftStick', 0.65, 4.1, size: 2.6),
      ..._diamond(
        const ['y', 'a', 'b', 'x'],
        9.6,
        2.1,
        size: 1.35,
        spread: 1.3,
      ),
      _stick('rightStick', 8.95, 4.1, size: 2.6),
      _button('fn', 5.35, 1.75, size: 1.3),
      _pill('select', 4.35, 4.35, width: 1.55, height: 1.15),
      _pill('start', 6.1, 4.35, width: 1.55, height: 1.15),
    ],
  ),
);

/// The left half of the deck in landscape, held like the left grip
/// of a split controller: stick up top, D-pad below it, Select as a
/// small pill at the bottom inner corner, screen in the middle.
final KeyboardLayout layerBoyLayoutLeft = KeyboardLayout(
  'deckLeft',
  CanvasNode(
    width: 6,
    height: 9,
    children: [
      _stick('leftStick', 0.45, 0.35, size: 2.6),
      _dpad(0.7, 4.5, size: 3.4),
      _pill('select', 0.5, 7.95, width: 1.5, height: 0.8),
    ],
  ),
);

/// The right half of the deck in landscape, held like the right
/// grip: face diamond up top, right stick below it, FN at the top
/// inner corner and Start as a small pill at the bottom inner
/// corner, screen in the middle.
final KeyboardLayout layerBoyLayoutRight = KeyboardLayout(
  'deckRight',
  CanvasNode(
    width: 6,
    height: 9,
    children: [
      ..._diamond(
        const ['y', 'a', 'b', 'x'],
        3.5,
        2.3,
        size: 1.25,
        spread: 1.25,
      ),
      _button('fn', 0.25, 0.25, size: 1.15),
      _stick('rightStick', 1.75, 5.35, size: 2.5),
      _pill('start', 3.9, 7.95, width: 1.5, height: 0.8),
    ],
  ),
);

/// A round button [id] at ([x], [y]).
PlacedChild _button(String id, double x, double y, {double size = 1.2}) =>
    PlacedChild(
      KeySlot(KeyId(id), shape: const KeyShape.ellipse()),
      x: x,
      y: y,
      width: size,
      height: size,
    );

/// A pill button [id] at ([x], [y]), for Select and Start.
PlacedChild _pill(
  String id,
  double x,
  double y, {
  double width = 1.55,
  double height = 1.15,
}) => PlacedChild(
  KeySlot(KeyId(id), shape: const KeyShape.stadium()),
  x: x,
  y: y,
  width: width,
  height: height,
);

/// A round stick region [id] at ([x], [y]).
PlacedChild _stick(String id, double x, double y, {double size = 2.7}) =>
    PlacedChild(
      RegionSlot(id, shape: const KeyShape.ellipse()),
      x: x,
      y: y,
      width: size,
      height: size,
    );

/// The four-way D-pad region at ([x], [y]).
PlacedChild _dpad(double x, double y, {double size = 3.1}) => PlacedChild(
  RegionSlot('dpad', shape: const KeyShape.ellipse()),
  x: x,
  y: y,
  width: size,
  height: size,
);

/// Four face buttons in a diamond around ([x], [y]), from the top clockwise.
List<PlacedChild> _diamond(
  List<String> ids,
  double x,
  double y, {
  double size = 1.35,
  double spread = 1.3,
}) => [
  _button(ids[0], x - size / 2, y - spread - size / 2, size: size),
  _button(ids[1], x + spread - size / 2, y - size / 2, size: size),
  _button(ids[2], x - size / 2, y + spread - size / 2, size: size),
  _button(ids[3], x - spread - size / 2, y - size / 2, size: size),
];

/// The button colors of a key in [base], pressed toward [pressed].
KeyboardTheme _faceTheme(Color base, Color pressed, Color text) =>
    KeyboardTheme.fromSeed(
      seedColor: base,
      brightness: Brightness.dark,
    ).copyWith(
      keyColor: base,
      keyPressedColor: pressed,
      textColor: text,
      actionKeyColor: base,
      actionKeyPressedColor: pressed,
      actionKeyTextColor: text,
      keyBorder: BorderSide(color: pressed),
      // Square spacing, so an ellipse slot gives a round button.
      keySpacing: 4,
      horizontalKeySpacing: 4,
      verticalKeySpacing: 4,
    );

/// A label builder drawing [label] in the bundled pixel font.
///
/// Sizes step down as labels grow, so START fits its pill without
/// shrinking the single letters on the face buttons.
KeyLabelBuilder _pixelLabel(String label) => (context, info) {
  final size =
      (label.length <= 1
          ? 15.0
          : label.length <= 3
          ? 10.0
          : 8.0) *
      info.scaleFactor;
  return FittedBox(
    fit: BoxFit.scaleDown,
    child: Text(
      label,
      maxLines: 1,
      softWrap: false,
      textAlign: TextAlign.center,
      style: TextStyle(
        fontFamily: 'PressStart2P',
        fontSize: size,
        height: 1,
        color: info.color,
      ),
    ),
  );
};

/// A face button in its printed color, as modern handhelds color them.
KeyBinding _faceKey(
  String actionId,
  String label,
  Color base,
  Color pressed, {
  Color text = const Color(0xFFFFFFFF),
  String? caption,
}) => KeyBinding(
  action: KeyboardAction.custom(actionId),
  label: label,
  labelBuilder: _pixelLabel(label),
  caption: caption,
  semanticLabel: '$label button',
  themeOverride: _faceTheme(base, pressed, text),
);

/// A dark system button: FN, Select or Start.
KeyBinding _darkKey(
  String actionId,
  String label,
  String semanticLabel, {
  String? caption,
}) => _faceKey(
  actionId,
  label,
  const Color(0xFF232327),
  const Color(0xFF45454C),
  text: const Color(0xFFE8E8EC),
  caption: caption,
);

/// The directions every stick-like control reports: named game inputs.
///
/// The same binding serves the menu layer (navigate) and the snake layer
/// (steer); the shell interprets the ids by what is on screen.
const DirectionBinding _gameDirections = DirectionBinding(
  up: KeyboardAction.custom('up'),
  down: KeyboardAction.custom('down'),
  left: KeyboardAction.custom('left'),
  right: KeyboardAction.custom('right'),
);

const Map<String, SensorBinding> _sensorBindings = {
  'dpad': _gameDirections,
  'leftStick': _gameDirections,
  'rightStick': _gameDirections,
};

/// Breakout binds the same hardware to the emulated gamepad instead:
/// the sticks report their lean continuously and the D-pad reports as a
/// hat, so the paddle follows a thumb smoothly. The face buttons stay
/// custom actions, like every other layer.
const Map<String, SensorBinding> _breakoutSensorBindings = {
  'dpad': DirectionBinding.hat(),
  'leftStick': MotionBinding.leftStick(),
  'rightStick': MotionBinding.rightStick(),
};

/// The deck's sensors: a four-way D-pad and two four-way sticks.
///
/// Four-way everywhere, so no control can emit a diagonal the game did not
/// ask for. Sticks add a dead zone, so a resting thumb reads as centered.
const Map<String, KeyboardSensor> layerBoySensors = {
  'dpad': DPadSensor(directions: 4, semanticLabel: 'Direction pad'),
  'leftStick': JoystickSensor(
    directions: 4,
    response: StickResponse(deadZone: 0.25),
    semanticLabel: 'Left stick',
  ),
  'rightStick': JoystickSensor(
    directions: 4,
    response: StickResponse(deadZone: 0.25),
    semanticLabel: 'Right stick',
  ),
};

/// The bindings of one layer; the [fn] layer remaps A to slow motion.
///
/// Captions name what each button does on this cartridge, printed
/// under its letter: the deck teaches itself, so the screen does not
/// have to spend play-field height on control hints.
Map<KeyId, KeyBinding> _bindings({required bool fn, required String layer}) {
  final aCaption = fn
      ? 'SLOW'
      : switch (layer) {
          'snake' => 'BOOST',
          'breakout' => 'LAUNCH',
          'tetris' => 'TURN',
          '2048' => null,
          _ => 'PLAY',
        };
  final bCaption = fn
      ? null
      : switch (layer) {
          'snake' => 'PAUSE',
          'tetris' => 'TURN',
          '2048' => 'PAUSE',
          _ => null,
        };
  return {
    'x': _faceKey(
      'x',
      'X',
      const Color(0xFF2B6FD4),
      const Color(0xFF5E8FE0),
      caption: layer == 'tetris' ? 'HOLD' : null,
    ),
    'y': _faceKey(
      'y',
      'Y',
      const Color(0xFF1E9E4A),
      const Color(0xFF46B96E),
      caption: layer == 'tetris' ? 'DROP' : null,
    ),
    'a': _faceKey(
      fn ? 'aFn' : 'a',
      'A',
      const Color(0xFFD83A2E),
      const Color(0xFFE85D52),
      caption: aCaption,
    ),
    'b': _faceKey(
      'b',
      'B',
      const Color(0xFFDE9C07),
      const Color(0xFFF2BE45),
      text: const Color(0xFF241A00),
      caption: bCaption,
    ),
    'fn': KeyBinding(
      action: const KeyboardAction.layerMomentary('fn'),
      label: 'FN',
      labelBuilder: _pixelLabel('FN'),
      semanticLabel: 'Function layer',
      themeOverride: _faceTheme(
        const Color(0xFF232327),
        const Color(0xFF45454C),
        const Color(0xFFE8E8EC),
      ),
    ),
    'select': _darkKey(
      'select',
      'SEL',
      'Select',
      caption: fn ? null : (layer == 'menu' ? 'SHELL' : 'EJECT'),
    ),
    'start': _darkKey(
      'start',
      'START',
      'Start',
      caption: fn ? null : (layer == 'menu' ? 'PLAY' : 'PAUSE'),
    ),
  }.map((id, binding) => MapEntry(KeyId(id), binding));
}

/// Builds one keymap over [layout], declaring only the [sensorIds]
/// and [keyIds] that layout actually holds — the split landscape
/// halves each carry just their own grip's sensors and keys, which
/// keymap validation requires.
KeyboardKeymap _buildKeymap({
  required KeyboardLayout layout,
  required Set<String> sensorIds,
  required Set<String> keyIds,
}) {
  Map<String, SensorBinding> pickBindings(Map<String, SensorBinding> all) => {
    for (final entry in all.entries)
      if (sensorIds.contains(entry.key)) entry.key: entry.value,
  };
  final directions = pickBindings(_sensorBindings);
  final breakoutBindings = pickBindings(_breakoutSensorBindings);
  KeyboardLayer layer(
    String name, {
    required bool fn,
    required Map<String, SensorBinding> sensorBindings,
  }) => KeyboardLayer(
    name: name,
    layoutId: layout.id,
    bindings: {
      for (final entry in _bindings(fn: fn, layer: name).entries)
        if (keyIds.contains(entry.key.value)) entry.key: entry.value,
    },
    sensorBindings: sensorBindings,
  );
  return KeyboardKeymap(
    name: 'layerboy',
    defaultLayerName: 'menu',
    layouts: {layout.id: layout},
    layers: {
      'menu': layer('menu', fn: false, sensorBindings: directions),
      'snake': layer('snake', fn: false, sensorBindings: directions),
      'breakout': layer(
        'breakout',
        fn: false,
        sensorBindings: breakoutBindings,
      ),
      'tetris': layer('tetris', fn: false, sensorBindings: directions),
      '2048': layer('2048', fn: false, sensorBindings: directions),
      // No sensor bindings here: while FN is held, each sensor falls
      // through to the cartridge below, so Breakout keeps its gamepad
      // sticks while FN+A slows time. Only A's binding changes.
      'fn': layer(
        'fn',
        fn: true,
        sensorBindings: const <String, SensorBinding>{},
      ),
    },
    sensors: {
      for (final entry in layerBoySensors.entries)
        if (sensorIds.contains(entry.key)) entry.key: entry.value,
    },
  );
}

/// The handheld's keymap: menu, snake, breakout, tetris and 2048
/// cartridges over one deck, with the FN layer floating above all of
/// them while held.
final KeyboardKeymap layerBoyKeymap = _buildKeymap(
  layout: layerBoyLayout,
  sensorIds: const {'dpad', 'leftStick', 'rightStick'},
  keyIds: const {'x', 'y', 'a', 'b', 'fn', 'select', 'start'},
);

/// The landscape left half's keymap: same layers as the portrait
/// deck, over [layerBoyLayoutLeft] with only its grip's sensors and
/// Select declared. Driven by a second controller sharing devices.
final KeyboardKeymap layerBoyKeymapLeft = _buildKeymap(
  layout: layerBoyLayoutLeft,
  sensorIds: const {'dpad', 'leftStick'},
  keyIds: const {'select'},
);

/// The landscape right half's keymap, over [layerBoyLayoutRight].
final KeyboardKeymap layerBoyKeymapRight = _buildKeymap(
  layout: layerBoyLayoutRight,
  sensorIds: const {'rightStick'},
  keyIds: const {'fn', 'x', 'y', 'a', 'b', 'start'},
);

/// The deck theme over a shell of [shellColor].
KeyboardTheme layerBoyDeckTheme(Color shellColor) {
  final seed = KeyboardTheme.fromSeed(
    seedColor: const Color(0xFF232327),
    brightness: Brightness.dark,
  );
  return seed.copyWith(
    backgroundColor: shellColor,
    horizontalKeySpacing: 4,
    verticalKeySpacing: 4,
    keyPadding: const EdgeInsets.all(1),
    region: KeyboardRegionTheme(
      backgroundColor: const Color(0xFF2A2A30),
      pressedColor: const Color(0xFF55555F),
      accentColor: const Color(0xFFFFFFFF),
      border: BorderSide(color: const Color(0xFF131316)),
    ),
  );
}
