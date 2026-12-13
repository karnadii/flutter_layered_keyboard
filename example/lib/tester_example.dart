import 'package:flutter/services.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:material_ui/material_ui.dart';

/// The keys the tester page shows: letters, space and the keys a
/// physical keyboard is checked with.
final testerKeymap = Keymap(
  name: 'tester',
  defaultLayerName: 'default',
  layers: [
    KeyboardLayer.rows('default', [
      [
        KeyBinding.character('q'),
        KeyBinding.character('w'),
        KeyBinding.character('e'),
        KeyBinding.character('r'),
        KeyBinding.character('t'),
        KeyBinding.character('y'),
        KeyBinding.character('u'),
        KeyBinding.character('i'),
        KeyBinding.character('o'),
        KeyBinding.character('p'),
      ],
      [
        KeyBinding.character('a'),
        KeyBinding.character('s'),
        KeyBinding.character('d'),
        KeyBinding.character('f'),
        KeyBinding.character('g'),
        KeyBinding.character('h'),
        KeyBinding.character('j'),
        KeyBinding.character('k'),
        KeyBinding.character('l'),
      ],
      [
        const KeyBinding.shift(),
        KeyBinding.character('z'),
        KeyBinding.character('x'),
        KeyBinding.character('c'),
        KeyBinding.character('v'),
        KeyBinding.character('b'),
        KeyBinding.character('n'),
        KeyBinding.character('m'),
        const KeyBinding.backspace(),
      ],
      [const KeyBinding.space(), const KeyBinding.enter()],
    ]),
  ],
);

/// A keyboard tester.
///
/// Physical key presses light up the on-screen keys through
/// `showPressed`, and every key that went down stays marked with
/// `KeyMark.success()`. The keyboard is in display mode: touches on
/// it do nothing. On a phone with no physical keyboard, tap Reset
/// and read the keys instead — nothing here can be typed.
class TesterExample extends StatefulWidget {
  /// Creates the tester page.
  const TesterExample({super.key});

  @override
  State<TesterExample> createState() => _TesterExampleState();
}

class _TesterExampleState extends State<TesterExample> {
  late final LayeredKeyboardController _controller = LayeredKeyboardController(
    keymap: testerKeymap,
  );
  final KeyMarks _marks = KeyMarks();
  String? _heldId;

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_onHardwareKey);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_onHardwareKey);
    _marks.dispose();
    _controller.dispose();
    super.dispose();
  }

  /// The slot [logicalKey] lights on the current layer: a letter by
  /// its character, and space, Enter, Backspace and Shift by role.
  String? _keyIdFor(LogicalKeyboardKey logicalKey) {
    final label = logicalKey.keyLabel.toLowerCase();
    for (final entry in _controller.currentLayer.bindings.entries) {
      final action = entry.value.action;
      if (action is CharacterAction && action.character == label) {
        return entry.key;
      }
      if (label == ' ' && action is SpaceAction) return entry.key;
      if (logicalKey == LogicalKeyboardKey.enter && action is EnterAction) {
        return entry.key;
      }
      if (logicalKey == LogicalKeyboardKey.backspace &&
          action is BackspaceAction) {
        return entry.key;
      }
      if (logicalKey == LogicalKeyboardKey.shift && action is ShiftAction) {
        return entry.key;
      }
    }
    return null;
  }

  bool _onHardwareKey(KeyEvent event) {
    final id = _keyIdFor(event.logicalKey);
    if (id == null) return false;
    if (event is KeyUpEvent) {
      _controller.showPressed(id, isPressed: false);
      if (_heldId == id) {
        setState(() => _heldId = null);
      }
    } else {
      _controller.showPressed(id, isPressed: true);
      _marks[id] = const KeyMark.success();
      if (_heldId != id) setState(() => _heldId = id);
    }
    return false;
  }

  void _reset() {
    _marks.clear();
    _controller.clearShownPressed();
    setState(() => _heldId = null);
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
                'device with no physical keyboard there is nothing to '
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
                  Text(_heldId == null ? 'No key held' : 'Holding $_heldId'),
                ],
              ),
            ],
          ),
        ),
        LayeredKeyboard(
          controller: _controller,
          theme: KeyboardTheme.forPlatform(
            Theme.of(context).platform,
            Theme.of(context).brightness,
          ),
          interaction: KeyboardInteraction.display,
          marks: _marks,
          feedback: KeyboardFeedback.none,
        ),
        const SizedBox(height: 16),
      ],
    );
  }
}
