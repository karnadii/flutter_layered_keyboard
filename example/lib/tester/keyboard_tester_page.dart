import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:material_ui/material_ui.dart';

/// The 60% US ANSI layout the tester page shows, at true units.
///
/// Every row is fifteen units wide, with 1.25u, 1.5u, 1.75u, 2.25u,
/// 2.75u and 6.25u keys at their real proportions.
final ansiTesterKeymap = Keymap(
  name: 'tester-ansi',
  defaultLayerName: 'base',
  layers: [
    KeyboardLayer.rows('base', [
      [
        const KeyBinding(
          action: KeyboardAction.dismissKeyboard(),
          label: 'Esc',
        ),
        for (final digit in '1234567890'.split(''))
          KeyBinding.character(
            digit,
            shifted: r'!@#$%^&*()'.split('')['1234567890'.indexOf(digit)],
          ),
        KeyBinding.character('-', shifted: '_'),
        KeyBinding.character('=', shifted: '+'),
        const RowSpan(KeyBinding.backspace(), 2),
      ],
      [
        const RowSpan(
          KeyBinding(action: KeyboardAction.tab(), label: 'Tab'),
          1.5,
        ),
        for (final letter in 'qwertyuiop'.split(''))
          KeyBinding.character(letter),
        KeyBinding.character('[', shifted: '{'),
        KeyBinding.character(']', shifted: '}'),
        RowSpan(KeyBinding.character(r'\', shifted: '|'), 1.5),
      ],
      [
        const RowSpan(
          KeyBinding(action: KeyboardAction.capsLock(), label: 'Caps'),
          1.75,
        ),
        for (final letter in 'asdfghjkl'.split(''))
          KeyBinding.character(letter),
        KeyBinding.character(';', shifted: ':'),
        KeyBinding.character("'", shifted: '"'),
        const RowSpan(KeyBinding.enter(), 2.25),
      ],
      [
        const RowSpan(KeyBinding.shift(), 2.25),
        for (final letter in 'zxcvbnm'.split('')) KeyBinding.character(letter),
        KeyBinding.character(',', shifted: '<'),
        KeyBinding.character('.', shifted: '>'),
        KeyBinding.character('/', shifted: '?'),
        const RowSpan(KeyBinding.shift(), 2.75),
      ],
      [
        RowSpan(KeyBinding.modifier(ModifierType.ctrl, label: 'Ctrl'), 1.25),
        RowSpan(KeyBinding.modifier(ModifierType.meta, label: 'Win'), 1.25),
        RowSpan(KeyBinding.modifier(ModifierType.alt, label: 'Alt'), 1.25),
        const RowSpan(KeyBinding.space(), 6.25),
        RowSpan(KeyBinding.modifier(ModifierType.alt, label: 'Alt'), 1.25),
        RowSpan(KeyBinding.modifier(ModifierType.meta, label: 'Win'), 1.25),
        RowSpan(
          KeyBinding(action: KeyboardAction.custom('menu'), label: 'Menu'),
          1.25,
        ),
        RowSpan(KeyBinding.modifier(ModifierType.ctrl, label: 'Ctrl'), 1.25),
      ],
    ]),
  ],
);

/// The D-pad below the ANSI board: one key group, so the tester can
/// mark the group as a whole, on its plate, under its members.
final padTesterKeymap = Keymap(
  name: 'tester-pad',
  defaultLayerName: 'base',
  layouts: [
    KeyboardLayout(
      'pad',
      RowNode([
        LayoutChild.flex(KeyGroups.dPad(id: 'pad', center: 'pad.press'), 1),
      ]),
    ),
  ],
  layers: [
    KeyboardLayer(
      name: 'base',
      layoutId: 'pad',
      bindings: const {
        'pad.up': KeyBinding(action: KeyboardAction.arrowUp(), label: '\u2191'),
        'pad.right': KeyBinding(
          action: KeyboardAction.arrowRight(),
          label: '\u2192',
        ),
        'pad.down': KeyBinding(
          action: KeyboardAction.arrowDown(),
          label: '\u2193',
        ),
        'pad.left': KeyBinding(
          action: KeyboardAction.arrowLeft(),
          label: '\u2190',
        ),
        'pad.press': KeyBinding(action: KeyboardAction.enter(), label: 'OK'),
      },
    ),
  ],
);

/// A keyboard tester: a 60% ANSI keyboard drawn at true units.
///
/// Physical key presses are mirrored onto it with
/// [HardwareKeyMirror]: the key held lights up, and every key that
/// went down stays marked as tested. There is a reset button and a
/// count of the keys tested. On a phone with no physical keyboard
/// there is nothing to press here, and the page says so.
class KeyboardTesterPage extends StatefulWidget {
  /// Creates the tester page.
  const KeyboardTesterPage({super.key});

  @override
  State<KeyboardTesterPage> createState() => _KeyboardTesterPageState();
}

class _KeyboardTesterPageState extends State<KeyboardTesterPage> {
  late final LayeredKeyboardController _controller = LayeredKeyboardController(
    keymap: ansiTesterKeymap,
  );
  final KeyMarks _marks = KeyMarks();
  String? _heldId;

  @override
  void dispose() {
    _marks.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _onKey(String keyId, {required bool isDown}) {
    if (isDown) {
      _marks[keyId] = const KeyMark.success();
      if (_heldId != keyId) setState(() => _heldId = keyId);
    } else if (_heldId == keyId) {
      setState(() => _heldId = null);
    }
  }

  void _reset() {
    _marks.clear();
    _controller.clearShownPressed();
    setState(() => _heldId = null);
  }

  void _togglePadMark() {
    if (_marks['pad'] != null) {
      _marks['pad'] = null;
    } else {
      _marks['pad'] = const KeyMark.success();
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Tested ${_marks.all.length} keys',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 4),
              const Text(
                'Press the physical keys. Each one lights while it is '
                'held and stays marked once it has gone down. On a '
                'phone with no physical keyboard there is nothing to '
                'press here.',
              ),
              const SizedBox(height: 8),
              OverflowBar(
                alignment: MainAxisAlignment.start,
                spacing: 8,
                children: [
                  FilledButton.tonal(
                    onPressed: _reset,
                    child: const Text('Reset'),
                  ),
                  FilledButton.tonal(
                    onPressed: _togglePadMark,
                    child: Text(
                      _marks['pad'] != null
                          ? 'Unmark the D-pad group'
                          : 'Mark the D-pad group',
                    ),
                  ),
                  Text(_heldId == null ? 'No key held' : 'Holding $_heldId'),
                ],
              ),
            ],
          ),
        ),
        HardwareKeyMirror(
          controller: _controller,
          onKey: _onKey,
          child: KeymapView(
            keymap: ansiTesterKeymap,
            controller: _controller,
            marks: _marks,
            theme: KeyboardTheme.forPlatform(
              Theme.of(context).platform,
              Theme.of(context).brightness,
            ),
          ),
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: 180,
          child: KeymapView(
            keymap: padTesterKeymap,
            marks: _marks,
            theme: KeyboardTheme.forPlatform(
              Theme.of(context).platform,
              Theme.of(context).brightness,
            ),
          ),
        ),
        const SizedBox(height: 16),
      ],
    );
  }
}
