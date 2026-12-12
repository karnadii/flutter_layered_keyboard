import 'package:flutter/services.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:material_ui/material_ui.dart';

/// An HHKB-style keymap: the 15-unit board of the Happy Hacking Keyboard
/// (US layout) with its Fn layer, a pointing stick at the G/H/B corner, and
/// three mouse buttons below the spacebar, as on the HHKB Studio.
///
/// The base layer follows the printed caps: Esc where `~` usually sits,
/// Ctrl (1.75u) where Caps Lock sits and Delete (1.5u) where Backspace
/// sits, because the board has no room for either where other keyboards
/// put them. Holding Fn — the key at the end of the Shift row — brings
/// the front-face legends, per PFU's manual: F1–F12 on the number row,
/// Insert and Delete on `\` and `` ` ``, Caps Lock on Tab, Print
/// Screen / Scroll Lock / Pause on I / O / P, arrows on `[` `;` `'` `/`,
/// Home / Page Up / End / Page Down on K / L / `,` / `.`, volume and
/// eject on A–F, keypad operators on H / J / N / M, Power on Esc, and
/// Backspace on the Delete key. The Studio's Bluetooth profile keys
/// ride on Fn+Q/W/E as custom actions for the host to answer.
abstract final class HhkbKeymap {
  /// The region and sensor id of the pointing stick.
  static const String stickId = 'pointingStick';

  /// The HHKB board with its Fn layer and mouse buttons.
  static final KeyboardKeymap keymap = _build();

  static KeyboardKeymap _build() {
    final base = _baseBindings();
    return KeyboardKeymap(
      name: 'hhkb',
      defaultLayerName: 'base',
      layouts: {'hhkb': _layout()},
      sensors: {stickId: const PointingStickSensor()},
      layers: {
        'base': KeyboardLayer(
          name: 'base',
          layoutId: 'hhkb',
          bindings: base,
          sensorBindings: {stickId: const MotionBinding.mouse()},
        ),
        'fn': KeyboardLayer(
          name: 'fn',
          layoutId: 'hhkb',
          bindings: _fnBindings(base),
          sensorBindings: {stickId: const MotionBinding.mouse()},
        ),
      },
    );
  }

  /// Every slot of the board, in layout order.
  static const List<String> _slots = [
    'esc',
    '1',
    '2',
    '3',
    '4',
    '5',
    '6',
    '7',
    '8',
    '9',
    '0',
    'minus',
    'equal',
    'backslash',
    'grave',
    'tab',
    'q',
    'w',
    'e',
    'r',
    't',
    'y',
    'u',
    'i',
    'o',
    'p',
    'lbracket',
    'rbracket',
    'delete',
    'ctrl',
    'a',
    's',
    'd',
    'f',
    'g',
    'h',
    'j',
    'k',
    'l',
    'semicolon',
    'apostrophe',
    'enter',
    'shiftL',
    'z',
    'x',
    'c',
    'v',
    'b',
    'n',
    'm',
    'comma',
    'period',
    'slash',
    'shiftR',
    'fn',
    'altL',
    'metaL',
    'space',
    'metaR',
    'altR',
    'mouseL',
    'mouseM',
    'mouseR',
  ];

  static Map<KeyId, KeyBinding> _baseBindings() {
    final bindings = <KeyId, KeyBinding>{};
    void put(String slot, KeyBinding binding) =>
        bindings[KeyId(slot)] = binding;

    KeyBinding letter(String value) => KeyBinding.char(
      value,
      label: value.toUpperCase(),
      shifted: value.toUpperCase(),
      hintLabel: '',
      semanticLabel: value.toUpperCase(),
    );
    KeyBinding dual(String value, String shifted) => KeyBinding.char(
      value,
      label: value,
      shifted: shifted,
      semanticLabel: value,
    );
    KeyBinding key(
      PhysicalKeyboardKey usage,
      String label, {
      String? semanticLabel,
    }) => KeyBinding(
      action: KeyboardAction.key(usage),
      label: label,
      role: KeyRole.action,
      semanticLabel: semanticLabel ?? label,
    );
    KeyBinding modifier(
      ModifierType type,
      String label,
      String semanticLabel,
    ) => KeyBinding(
      action: KeyboardAction.modifier(type),
      label: label,
      role: KeyRole.modifier,
      semanticLabel: semanticLabel,
    );

    put('esc', key(PhysicalKeyboardKey.escape, 'Esc', semanticLabel: 'Escape'));
    const digits = {
      '1': '!',
      '2': '@',
      '3': '#',
      '4': '\$',
      '5': '%',
      '6': '^',
      '7': '&',
      '8': '*',
      '9': '(',
      '0': ')',
    };
    digits.forEach((digit, shifted) => put(digit, dual(digit, shifted)));
    put('minus', dual('-', '_'));
    put('equal', dual('=', '+'));
    put('backslash', dual(r'\', '|'));
    put('grave', dual('`', '~'));

    put(
      'tab',
      const KeyBinding(
        action: KeyboardAction.tab(),
        icon: Symbols.keyboard_tab_rounded,
        label: '',
        role: KeyRole.action,
        semanticLabel: 'Tab',
      ),
    );
    for (final letterValue in 'qwertyuiop'.split('')) {
      put(letterValue, letter(letterValue));
    }
    put('lbracket', dual('[', '{'));
    put('rbracket', dual(']', '}'));
    put(
      'delete',
      const KeyBinding(
        action: KeyboardAction.key(PhysicalKeyboardKey.delete),
        labelBuilder: _deleteLabel,
        label: '',
        role: KeyRole.action,
        semanticLabel: 'Delete',
      ),
    );

    put(
      'ctrl',
      const KeyBinding(
        action: KeyboardAction.modifier(ModifierType.ctrl),
        icon: Symbols.keyboard_control_key_rounded,
        label: '',
        role: KeyRole.modifier,
        semanticLabel: 'Left Control',
      ),
    );
    for (final letterValue in 'asdfghjkl'.split('')) {
      put(letterValue, letter(letterValue));
    }
    put('semicolon', dual(';', ':'));
    put('apostrophe', dual("'", '"'));
    put(
      'enter',
      const KeyBinding.enter(
        label: '',
        icon: KeyboardIcons.enter,
        role: KeyRole.action,
        semanticLabel: 'Return',
      ),
    );

    put(
      'shiftL',
      const KeyBinding.shift(
        label: 'Shift',
        role: KeyRole.modifier,
        semanticLabel: 'Left Shift',
      ),
    );
    for (final letterValue in 'zxcvbnm'.split('')) {
      put(letterValue, letter(letterValue));
    }
    put('comma', dual(',', '<'));
    put('period', dual('.', '>'));
    put('slash', dual('/', '?'));
    put(
      'shiftR',
      const KeyBinding.shift(
        label: 'Shift',
        role: KeyRole.modifier,
        semanticLabel: 'Right Shift',
      ),
    );
    put(
      'fn',
      KeyBinding.layerMomentary(
        'fn',
        label: 'Fn',
        role: KeyRole.layer,
        semanticLabel: 'Fn',
      ),
    );

    put('altL', modifier(ModifierType.alt, 'Alt', 'Left Alt'));
    put('metaL', modifier(ModifierType.meta, 'Cmd', 'Left Command'));
    put('space', const KeyBinding.space(semanticLabel: 'Space'));
    put('metaR', modifier(ModifierType.meta, 'Cmd', 'Right Command'));
    put('altR', modifier(ModifierType.alt, 'Alt', 'Right Alt'));

    put(
      'mouseL',
      KeyBinding(
        action: KeyboardAction.mouseButton(MouseButton.left),
        labelBuilder: _redStripeLabel,
        role: KeyRole.action,
        semanticLabel: 'Left mouse button',
      ),
    );
    put(
      'mouseM',
      KeyBinding(
        action: KeyboardAction.mouseButton(MouseButton.middle),
        labelBuilder: _ledDotsLabel,
        role: KeyRole.action,
        semanticLabel: 'Middle mouse button',
      ),
    );
    put(
      'mouseR',
      KeyBinding(
        action: KeyboardAction.mouseButton(MouseButton.right),
        labelBuilder: _redStripeLabel,
        role: KeyRole.action,
        semanticLabel: 'Right mouse button',
      ),
    );
    return bindings;
  }

  static Map<KeyId, KeyBinding> _fnBindings(Map<KeyId, KeyBinding> base) {
    final bindings = <KeyId, KeyBinding>{
      for (final slot in _slots) KeyId(slot): const KeyBinding.transparent(),
      // Fn itself, the modifiers, the spacebar and the mouse buttons
      // stay what they are on the base layer.
      for (final slot in const [
        'fn',
        'ctrl',
        'shiftL',
        'shiftR',
        'altL',
        'metaL',
        'altR',
        'space',
        'mouseL',
        'mouseM',
        'mouseR',
      ])
        KeyId(slot): base[KeyId(slot)]!,
    };

    void put(String slot, KeyBinding binding) =>
        bindings[KeyId(slot)] = binding;
    KeyBinding key(
      PhysicalKeyboardKey usage,
      String label, {
      String? semanticLabel,
    }) => KeyBinding(
      action: KeyboardAction.key(usage),
      label: label,
      role: KeyRole.action,
      semanticLabel: semanticLabel ?? label,
    );
    KeyBinding action(KeyboardAction action, String label) => KeyBinding(
      action: action,
      label: label,
      role: KeyRole.action,
      semanticLabel: label,
    );

    put('esc', key(PhysicalKeyboardKey.power, 'Power'));
    const functions = [
      PhysicalKeyboardKey.f1,
      PhysicalKeyboardKey.f2,
      PhysicalKeyboardKey.f3,
      PhysicalKeyboardKey.f4,
      PhysicalKeyboardKey.f5,
      PhysicalKeyboardKey.f6,
      PhysicalKeyboardKey.f7,
      PhysicalKeyboardKey.f8,
      PhysicalKeyboardKey.f9,
      PhysicalKeyboardKey.f10,
      PhysicalKeyboardKey.f11,
      PhysicalKeyboardKey.f12,
    ];
    const numberSlots = [
      '1',
      '2',
      '3',
      '4',
      '5',
      '6',
      '7',
      '8',
      '9',
      '0',
      'minus',
      'equal',
    ];
    for (var i = 0; i < functions.length; i++) {
      put(numberSlots[i], key(functions[i], 'F${i + 1}'));
    }
    put('backslash', key(PhysicalKeyboardKey.insert, 'Ins'));
    put('grave', key(PhysicalKeyboardKey.delete, 'Del'));
    put(
      'tab',
      const KeyBinding(
        action: KeyboardAction.capsLock(),
        label: 'Caps',
        role: KeyRole.modifier,
        semanticLabel: 'Caps Lock',
      ),
    );
    for (var i = 0; i < 3; i++) {
      put(
        'qwe'[i],
        KeyBinding(
          action: KeyboardAction.custom('bt${i + 1}'),
          label: 'BT${i + 1}',
          role: KeyRole.action,
          semanticLabel: 'Bluetooth profile ${i + 1}',
        ),
      );
    }
    put('i', key(PhysicalKeyboardKey.printScreen, 'PrtSc'));
    put('o', key(PhysicalKeyboardKey.scrollLock, 'ScrLk'));
    put('p', key(PhysicalKeyboardKey.pause, 'Pause'));
    put('lbracket', action(const KeyboardAction.arrowUp(), '↑'));
    put(
      'delete',
      const KeyBinding.backspace(
        label: '',
        role: KeyRole.action,
        semanticLabel: 'Backspace',
      ),
    );

    put('a', key(PhysicalKeyboardKey.audioVolumeDown, 'Vol−'));
    put('s', key(PhysicalKeyboardKey.audioVolumeUp, 'Vol+'));
    put('d', key(PhysicalKeyboardKey.audioVolumeMute, 'Mute'));
    put('f', key(PhysicalKeyboardKey.eject, 'Eject'));
    put(
      'h',
      KeyBinding.char('*', label: '*', semanticLabel: 'Keypad asterisk'),
    );
    put('j', KeyBinding.char('/', label: '/', semanticLabel: 'Keypad divide'));
    put('k', action(const KeyboardAction.home(), 'Home'));
    put('l', action(const KeyboardAction.pageUp(), 'PgUp'));
    put('semicolon', action(const KeyboardAction.arrowLeft(), '←'));
    put('apostrophe', action(const KeyboardAction.arrowRight(), '→'));
    put(
      'enter',
      const KeyBinding.enter(
        label: '',
        icon: KeyboardIcons.enter,
        role: KeyRole.action,
        semanticLabel: 'Keypad Enter',
      ),
    );

    put('n', KeyBinding.char('+', label: '+', semanticLabel: 'Keypad plus'));
    put('m', KeyBinding.char('-', label: '−', semanticLabel: 'Keypad minus'));
    put('comma', action(const KeyboardAction.end(), 'End'));
    put('period', action(const KeyboardAction.pageDown(), 'PgDn'));
    put('slash', action(const KeyboardAction.arrowDown(), '↓'));
    put('metaR', key(PhysicalKeyboardKey.mediaStop, 'Stop'));
    return bindings;
  }

  static LayoutChild _key(String id, [double flex = 1]) =>
      LayoutChild.flex(KeySlot(KeyId(id)), flex);

  static LayoutChild _gap(double flex) => LayoutChild.flex(const Gap(), flex);

  static KeyboardLayout _layout() {
    return KeyboardLayout.validated(
      'hhkb',
      ColumnNode([
        LayoutChild.flex(
          RowNode([
            _key('esc'),
            for (final digit in '1234567890'.split('')) _key(digit),
            _key('minus'),
            _key('equal'),
            _key('backslash'),
            _key('grave'),
          ]),
          1,
        ),
        LayoutChild.flex(
          RowNode([
            _key('tab', 1.5),
            for (final letterValue in 'qwertyuiop'.split('')) _key(letterValue),
            _key('lbracket'),
            _key('rbracket'),
            _key('delete', 1.5),
          ]),
          1,
        ),
        LayoutChild.flex(
          RowNode([
            _key('ctrl', 1.75),
            for (final letterValue in 'asdfghjkl'.split('')) _key(letterValue),
            _key('semicolon'),
            _key('apostrophe'),
            _key('enter', 2.25),
          ]),
          1,
        ),
        LayoutChild.flex(
          RowNode([
            _key('shiftL', 2.25),
            for (final letterValue in 'zxcvbnm'.split('')) _key(letterValue),
            _key('comma'),
            _key('period'),
            _key('slash'),
            _key('shiftR', 1.75),
            _key('fn'),
          ]),
          1,
        ),
        LayoutChild.flex(
          RowNode([
            _gap(1.5),
            _key('altL'),
            _key('metaL', 1.5),
            _key('space', 6),
            _key('metaR', 1.5),
            _key('altR'),
            _gap(2.5),
          ]),
          1,
        ),
        // The Studio's three mouse buttons, centred under the spacebar.
        LayoutChild.flex(
          RowNode([
            _gap(4.75),
            LayoutChild.flex(
              KeySlot(
                const KeyId('mouseL'),
                shape: KeyShape.custom(_leftButtonShape),
              ),
              1.5,
            ),
            LayoutChild.flex(
              KeySlot(
                const KeyId('mouseM'),
                shape: KeyShape.custom(_middleButtonShape),
              ),
              1.5,
            ),
            LayoutChild.flex(
              KeySlot(
                const KeyId('mouseR'),
                shape: KeyShape.custom(_rightButtonShape),
              ),
              1.5,
            ),
            _gap(5.75),
          ]),
          0.55,
        ),
      ]),
      floatingRegions: const [
        FloatingRegion(
          stickId,
          between: [KeyId('g'), KeyId('h'), KeyId('b')],
          size: 0.5,
        ),
      ],
    );
  }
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

/// How far the buttons' inner diagonals lean over their height, as a
/// share of that height.
const double _buttonLean = 0.45;

/// Half the groove between two buttons, as a share of a button width.
const double _buttonGroove = 0.03;

/// The lean in [_polygon] x fractions for a button [rect]: the height
/// share above, converted through the rect's aspect, so every inner
/// edge leans by the same angle at any board width and the grooves
/// between the buttons stay even. The two grooves oppose each other,
/// as on the touchpad page's buttons: the left groove's diagonals run
/// down to the right, the right groove's down to the left, and the
/// middle button between them is a trapezoid narrowing downward.
double _lean(Rect rect) => _buttonLean * rect.height / rect.width;

/// The left button, trimmed on its right by the left groove's diagonal.
Path _leftButtonShape(Rect rect) {
  final lean = _lean(rect);
  return _polygon(rect, [
    (0, 0),
    (1 - _buttonGroove, 0),
    (1 - _buttonGroove + lean, 1),
    (0, 1),
  ]);
}

/// The middle button: a trapezoid between the two opposing diagonals.
Path _middleButtonShape(Rect rect) {
  final lean = _lean(rect);
  return _polygon(rect, [
    (_buttonGroove, 0),
    (1 - _buttonGroove, 0),
    (1 - _buttonGroove - lean, 1),
    (_buttonGroove + lean, 1),
  ]);
}

/// The right button, trimmed on its left by the right groove's diagonal.
Path _rightButtonShape(Rect rect) {
  final lean = _lean(rect);
  return _polygon(rect, [
    (_buttonGroove, 0),
    (1, 0),
    (1, 1),
    (_buttonGroove - lean, 1),
  ]);
}

/// Forward Delete, drawn as Backspace mirrored: there is no
/// erase-to-the-right glyph in Material Symbols, so the backspace
/// arrow (erase to the left) is flipped to point right, ⌦.
Widget _deleteLabel(BuildContext context, KeyLabelInfo info) => Transform.scale(
  scaleX: -1,
  child: Icon(
    KeyboardIcons.backspace,
    color: info.color,
    size: 24 * info.scaleFactor,
  ),
);

/// The red stripe along the foot of the outer buttons, as on the
/// touchpad page's buttons.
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

/// The five indicator lights on the middle button, as on the touchpad
/// page's middle button — sized to the button, which is narrower here
/// than there, so the row of dots shrinks to fit its width.
Widget _ledDotsLabel(BuildContext context, KeyLabelInfo info) {
  return LayoutBuilder(
    builder: (context, constraints) {
      final scale = info.scaleFactor;
      // Five dots at this spacing measure 60 units at scale 1; never
      // let them exceed the button, with a little air to spare.
      final fit = constraints.maxWidth / 66;
      final s = fit < scale ? fit : scale;
      return Align(
        alignment: const Alignment(0, -0.45),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < 5; i++)
              Container(
                width: 5 * s,
                height: 5 * s,
                margin: EdgeInsets.symmetric(horizontal: 3.5 * s),
                decoration: const BoxDecoration(
                  color: Color(0xFF9CC8F5),
                  shape: BoxShape.circle,
                ),
              ),
          ],
        ),
      );
    },
  );
}
