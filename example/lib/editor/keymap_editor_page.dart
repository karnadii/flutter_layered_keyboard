import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:material_ui/material_ui.dart';

/// The shared 3 by 10 layout of the editor page's keymap.
final editorLayout = KeyboardLayout(
  'editor',
  ColumnNode([
    for (var row = 0; row < 3; row++)
      LayoutChild.flex(
        RowNode([
          for (var column = 0; column < 10; column++)
            LayoutChild.flex(KeySlot('s${row * 10 + column}'), 1),
        ]),
        1,
      ),
  ]),
);

Map<String, KeyBinding> _slotBindings(List<KeyBinding?> bindings) => {
  for (var i = 0; i < bindings.length; i++)
    if (bindings[i] != null) 's$i': bindings[i]!,
};

/// The small keymap the editor page edits: two layers of a shared
/// 3 by 10 layout, one slot of the lower layer left empty.
Keymap buildEditorKeymap() => Keymap(
  name: 'editor',
  defaultLayerName: 'base',
  layouts: [editorLayout],
  layers: [
    KeyboardLayer(
      name: 'base',
      layoutId: 'editor',
      bindings: _slotBindings([
        for (final letter in 'qwertyuiop'.split(''))
          KeyBinding.character(letter),
        for (final letter in 'asdfghjkl'.split(''))
          KeyBinding.character(letter),
        KeyBinding.character(';', shifted: ':'),
        const KeyBinding.shift(),
        for (final letter in 'zxcvbnm'.split('')) KeyBinding.character(letter),
        const KeyBinding.backspace(),
        KeyBinding.layerTo('lower', label: 'LOW'),
      ]),
    ),
    KeyboardLayer(
      name: 'lower',
      layoutId: 'editor',
      bindings: _slotBindings([
        for (var i = 0; i < 10; i++)
          KeyBinding.character(
            '1234567890'.split('')[i],
            shifted: r'!@#$%^&*()'.split('')[i],
          ),
        for (var i = 0; i < 10; i++)
          KeyBinding.character(
            r'!@#$%^&*()'.split('')[i],
            shifted: '1234567890'.split('')[i],
          ),
        null,
        for (var i = 0; i < 8; i++) const KeyBinding.transparent(),
        KeyBinding.layerTo('base', label: 'LOW'),
      ]),
    ),
  ],
);

/// What a binding looks like in the export.
String _describeBinding(KeyBinding? binding) {
  if (binding == null) return '·';
  return switch (binding.action) {
    CharacterAction(:final character) => character,
    SpaceAction() => 'space',
    EnterAction() => 'enter',
    BackspaceAction() => 'bspc',
    ShiftAction() => 'shift',
    TabAction() => 'tab',
    CapsLockAction() => 'caps',
    LayerToAction(:final layerName) => 'to:$layerName',
    LayerMomentaryAction(:final layerName) => 'mo:$layerName',
    LayerToggleAction(:final layerName) => 'tog:$layerName',
    LayerStickyAction(:final layerName) => 'sl:$layerName',
    HoldTapAction(:final tap, :final hold) =>
      'ht(${_describeBinding(KeyBinding(action: tap))}/'
          '${_describeBinding(KeyBinding(action: hold))})',
    ModifierAction(:final type) => 'mod:${type.name}',
    TransparentAction() => 'trans',
    NoopAction() => 'none',
    MacroAction(:final value) => value,
    _ => binding.label ?? binding.action.defaultLabel,
  };
}

/// A choice in the picker: a binding, or null for an empty slot.
class _Pick {
  const _Pick(this.binding);

  final KeyBinding? binding;
}

/// A keymap editor.
///
/// A [KeymapView] for each layer shows the whole keymap at once.
/// Tapping a key selects it instead of pressing it, marks it
/// selected, and opens a picker of new bindings: letters, layer
/// keys, a hold-tap, transparent and none. Choosing one edits the
/// keymap through `KeyboardLayer.withBinding` and
/// `Keymap.replaceLayer`, marks the key as changed, and the
/// keymap is exported as text below.
///
/// Firmware formats such as a flashed keymap, and talking to a
/// board, belong to the host: this page only edits and exports
/// text. Undo and redo are the host's history of keymaps.
class KeymapEditorPage extends StatefulWidget {
  /// Creates the editor page.
  const KeymapEditorPage({super.key});

  @override
  State<KeymapEditorPage> createState() => _KeymapEditorPageState();
}

class _KeymapEditorPageState extends State<KeymapEditorPage> {
  Keymap _keymap = buildEditorKeymap();
  final Map<String, KeyMarks> _marksByLayer = {
    'base': KeyMarks(),
    'lower': KeyMarks(),
  };
  KeySelection? _selection;

  @override
  void dispose() {
    for (final marks in _marksByLayer.values) {
      marks.dispose();
    }
    super.dispose();
  }

  void _clearSelected(KeySelection? previous) {
    if (previous == null) return;
    final marks = _marksByLayer[previous.layerName];
    if (marks?[previous.slotId]?.kind == KeyMarkKind.selected) {
      marks![previous.slotId] = null;
    }
  }

  Future<void> _onSelected(KeySelection selection) async {
    setState(() {
      _clearSelected(_selection);
      _selection = selection;
      _marksByLayer[selection.layerName]?[selection.slotId] =
          const KeyMark.selected();
    });
    if (selection.isSensor) return;

    final pick = await showDialog<_Pick>(
      context: context,
      builder: (context) => _BindingPicker(selection: selection),
    );
    if (pick == null || !mounted) return;

    setState(() {
      final layer = _keymap.layer(selection.layerName);
      if (layer == null) return;
      _keymap = _keymap.replaceLayer(
        layer.withBinding(selection.slotId, pick.binding),
      );
      _marksByLayer[selection.layerName]?[selection.slotId] =
          const KeyMark.warning();
    });
  }

  String _export() {
    final lines = <String>[
      '# Firmware formats and flashing belong to the host.',
      'keymap ${_keymap.name}',
    ];
    for (final layer in _keymap.layers) {
      lines.add('[${layer.name}]');
      for (var row = 0; row < 3; row++) {
        lines.add(
          [
            for (var column = 0; column < 10; column++)
              _describeBinding(layer.bindings['s${row * 10 + column}']),
          ].join(' '),
        );
      }
    }
    return lines.join('\n');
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
                'Choosing a binding edits the keymap and marks the '
                'key as changed. Firmware keycodes, formats and '
                'flashing a board belong to the host editor.',
              ),
            ],
          ),
        ),
        for (final layer in _keymap.layers) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: Text(
              layer.name,
              style: Theme.of(context).textTheme.titleSmall,
            ),
          ),
          KeymapView(
            keymap: _keymap,
            layerName: layer.name,
            interaction: KeyboardInteraction.select,
            onKeySelected: _onSelected,
            marks: _marksByLayer[layer.name],
            theme: KeyboardTheme.forPlatform(
              Theme.of(context).platform,
              Theme.of(context).brightness,
            ),
          ),
        ],
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Exported keymap',
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: 4),
              SelectableText(_export()),
            ],
          ),
        ),
      ],
    );
  }
}

/// The picker's choices for one selected slot.
class _BindingPicker extends StatelessWidget {
  const _BindingPicker({required this.selection});

  final KeySelection selection;

  void _pick(BuildContext context, KeyBinding? binding) =>
      Navigator.of(context).pop(_Pick(binding));

  @override
  Widget build(BuildContext context) {
    final other = selection.layerName == 'base' ? 'lower' : 'base';
    return AlertDialog(
      title: Text(
        'Assign ${selection.slotId} on the ${selection.layerName} layer',
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Letters'),
            const SizedBox(height: 8),
            Wrap(
              spacing: 4,
              runSpacing: 4,
              children: [
                for (final letter in 'abcdefghijklmnopqrstuvwxyz'.split(''))
                  TextButton(
                    onPressed: () =>
                        _pick(context, KeyBinding.character(letter)),
                    child: Text(letter.toUpperCase()),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            const Text('Layer keys'),
            const SizedBox(height: 8),
            Wrap(
              spacing: 4,
              runSpacing: 4,
              children: [
                TextButton(
                  onPressed: () =>
                      _pick(context, KeyBinding.layerTo(other, label: 'LOW')),
                  child: Text('Layer to $other'),
                ),
                TextButton(
                  onPressed: () => _pick(
                    context,
                    KeyBinding.layerToggle(other, label: 'TOG'),
                  ),
                  child: Text('Toggle $other'),
                ),
                TextButton(
                  onPressed: () => _pick(
                    context,
                    KeyBinding.layerSticky(other, label: 'STKY'),
                  ),
                  child: Text('Sticky $other'),
                ),
                TextButton(
                  onPressed: () => _pick(
                    context,
                    KeyBinding.layerMomentary(other, label: 'MO'),
                  ),
                  child: Text('Hold $other'),
                ),
              ],
            ),
            const SizedBox(height: 16),
            const Text('Hold-tap'),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () => _pick(
                context,
                KeyBinding.holdTap(
                  tap: const KeyboardAction.character('a'),
                  hold: KeyboardAction.layerMomentary(other),
                  label: 'a/$other',
                ),
              ),
              child: Text('Hold-tap a / $other'),
            ),
            const SizedBox(height: 16),
            const Text('Empty and transparent'),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () => _pick(context, const KeyBinding.transparent()),
              child: const Text('Transparent'),
            ),
            TextButton(
              onPressed: () => _pick(context, null),
              child: const Text('None (empty slot)'),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
      ],
    );
  }
}
