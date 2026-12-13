import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:material_ui/material_ui.dart';

/// The keymap the editor page shows: a few keys to select.
final editorKeymap = Keymap(
  name: 'editor',
  defaultLayerName: 'default',
  layers: [
    KeyboardLayer.rows('default', [
      [
        KeyBinding.character('a'),
        KeyBinding.character('b'),
        KeyBinding.character('c'),
        KeyBinding.character('d'),
      ],
      [
        KeyBinding.character('e'),
        KeyBinding.character('f'),
        KeyBinding.character('g'),
        KeyBinding.character('h'),
      ],
    ]),
  ],
);

/// A keymap editor page.
///
/// The keyboard is in select mode: tapping a key selects it instead
/// of typing, and the selection is marked with
/// `KeyMark.selected()`. What a selection means next — assigning a
/// new binding, and saving or flashing the keymap to firmware —
/// belongs to the host; this page only shows the selection and
/// demonstrates marking a changed key.
class EditorExample extends StatefulWidget {
  /// Creates the editor page.
  const EditorExample({super.key});

  @override
  State<EditorExample> createState() => _EditorExampleState();
}

class _EditorExampleState extends State<EditorExample> {
  late final LayeredKeyboardController _controller = LayeredKeyboardController(
    keymap: editorKeymap,
  );
  final KeyMarks _marks = KeyMarks();
  KeySelection? _selection;

  @override
  void dispose() {
    _marks.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _onSelected(KeySelection selection) {
    setState(() {
      final previous = _selection;
      if (previous != null && previous.slotId != selection.slotId) {
        _marks[previous.slotId] = null;
      }
      _selection = selection;
      _marks[selection.slotId] = const KeyMark.selected();
    });
  }

  void _markChanged() {
    final selection = _selection;
    if (selection == null) return;
    setState(() => _marks[selection.slotId] = const KeyMark.warning());
  }

  @override
  Widget build(BuildContext context) {
    final selection = _selection;
    final what = selection == null
        ? 'Tap a key to select it.'
        : 'Selected ${selection.slotId}'
              '${selection.binding == null ? ' (empty)' : ''} '
              'on the ${selection.layerName} layer';
    return ListView(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(what, style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 4),
              const Text(
                'Selecting runs no action and sends no event. '
                'Assigning bindings, and every firmware format and '
                'flashing step, belong to the host editor.',
              ),
              const SizedBox(height: 8),
              FilledButton.tonal(
                onPressed: selection == null ? null : _markChanged,
                child: const Text('Mark selected as changed'),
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
          interaction: KeyboardInteraction.select,
          onKeySelected: _onSelected,
          marks: _marks,
          feedback: KeyboardFeedback.none,
        ),
        const SizedBox(height: 16),
      ],
    );
  }
}
