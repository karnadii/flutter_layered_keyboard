import 'package:flutter/services.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:material_ui/material_ui.dart';

import '../physical_board.dart';
import 'editor_board.dart';
import 'editor_keycodes.dart';

/// The formats the editor exports to.
enum _ExportFormat {
  qmk('QMK', exportQmk),
  zmk('ZMK', exportZmk),
  json('JSON', exportJson);

  const _ExportFormat(this.label, this.export);

  final String label;
  final String Function(EditorLayers layers) export;
}

/// One assignment, kept so it can be undone.
typedef _Edit = ({int layer, int row, int column, EditorKeycode previous});

/// A keymap editor in the style of VIA, built on a `KeymapView`.
///
/// Pick a layer, tap a key on the board, then tap a keycode in the
/// palette to assign it; the selection moves on to the next key, so a
/// row can be typed in one go. The keymap is the page's own model, a
/// grid of `EditorKeycode`s, from which it builds the preview keymap
/// and exports QMK, ZMK or JSON. A real editor wires its own firmware
/// the same way: its keycodes, its exporter and, to load a keymap,
/// its parser.
class KeymapEditorPage extends StatefulWidget {
  /// Creates the keymap editor page.
  const KeymapEditorPage({super.key});

  @override
  State<KeymapEditorPage> createState() => _KeymapEditorPageState();
}

class _KeymapEditorPageState extends State<KeymapEditorPage> {
  EditorLayers _layers = defaultEditorLayers();
  late Keymap _keymap = editorKeymap(_layers);
  final List<_Edit> _history = [];
  final KeyMarks _marks = KeyMarks();
  int _layer = 0;
  int? _selected;
  KeycodeCategory _category = KeycodeCategory.basic;
  _ExportFormat _format = _ExportFormat.qmk;

  @override
  void dispose() {
    _marks.dispose();
    super.dispose();
  }

  (int, int) _position(int index) {
    var rest = index;
    for (var r = 0; r < editorBoard.slotRows.length; r++) {
      final length = editorBoard.slotRows[r].length;
      if (rest < length) return (r, rest);
      rest -= length;
    }
    throw RangeError.index(index, editorBoard.slots);
  }

  EditorKeycode? get _selectedKeycode {
    final selected = _selected;
    if (selected == null) return null;
    final (row, column) = _position(selected);
    return _layers[_layer][row][column];
  }

  void _select(int? index) {
    _marks.setAll({
      if (index != null) editorBoard.slots[index]: const KeyMark.selected(),
    });
    setState(() => _selected = index);
  }

  void _set(int layer, int row, int column, EditorKeycode code) {
    _layers = [
      for (var n = 0; n < _layers.length; n++)
        n != layer
            ? _layers[n]
            : [
                for (var r = 0; r < _layers[n].length; r++)
                  r != row
                      ? _layers[n][r]
                      : [
                          for (var c = 0; c < _layers[n][r].length; c++)
                            c == column ? code : _layers[n][r][c],
                        ],
              ],
    ];
    _keymap = editorKeymap(_layers);
  }

  void _assign(EditorKeycode code) {
    final selected = _selected;
    if (selected == null) return;
    final (row, column) = _position(selected);
    final previous = _layers[_layer][row][column];
    if (previous == code) return;
    setState(() {
      _history.add((
        layer: _layer,
        row: row,
        column: column,
        previous: previous,
      ));
      _set(_layer, row, column, code);
    });
    final next = selected + 1;
    _select(next < editorBoard.slots.length ? next : null);
  }

  void _undo() {
    if (_history.isEmpty) return;
    final edit = _history.removeLast();
    setState(() {
      _layer = edit.layer;
      _set(edit.layer, edit.row, edit.column, edit.previous);
    });
    var index = edit.column;
    for (var r = 0; r < edit.row; r++) {
      index += editorBoard.slotRows[r].length;
    }
    _select(index);
  }

  void _resetAll() {
    setState(() {
      _layers = defaultEditorLayers();
      _keymap = editorKeymap(_layers);
      _history.clear();
    });
    _select(null);
  }

  Future<void> _copyExport() async {
    await Clipboard.setData(ClipboardData(text: _format.export(_layers)));
    if (!mounted) return;
    ScaffoldMessenger.maybeOf(
      context,
    )?.showSnackBar(SnackBar(content: Text('${_format.label} keymap copied')));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final selected = _selected;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          'Pick a layer, tap a key, then tap a keycode below to assign '
          'it. The keycodes and the QMK and ZMK exports are this '
          "example's own wiring: a real editor brings its firmware's.",
          style: theme.textTheme.bodyMedium,
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text('Layer', style: theme.textTheme.titleMedium),
            for (var n = 0; n < editorLayerCount; n++)
              ChoiceChip(
                label: Text('$n'),
                selected: n == _layer,
                onSelected: (_) => setState(() => _layer = n),
              ),
            const SizedBox(width: 8),
            OutlinedButton.icon(
              onPressed: _history.isEmpty ? null : _undo,
              icon: const Icon(Icons.undo),
              label: const Text('Undo'),
            ),
            OutlinedButton.icon(
              onPressed: _resetAll,
              icon: const Icon(Icons.restart_alt),
              label: const Text('Reset keymap'),
            ),
          ],
        ),
        const SizedBox(height: 12),
        KeymapView(
          keymap: _keymap,
          layerName: '$_layer',
          interaction: KeyboardInteraction.select,
          marks: _marks,
          sizing: const KeyboardSizing.units(),
          theme: physicalBoardTheme(context),
          onKeySelected: (selection) =>
              _select(editorBoard.slots.indexOf(selection.slotId)),
        ),
        const SizedBox(height: 8),
        Text(
          selected == null
              ? 'No key selected'
              : 'Layer $_layer, key ${selected + 1}: '
                    '${_selectedKeycode!.id}',
          key: const Key('editor-selection'),
          style: theme.textTheme.bodySmall,
        ),
        const SizedBox(height: 16),
        _Palette(
          category: _category,
          onCategory: (category) => setState(() => _category = category),
          onKeycode: selected == null ? null : _assign,
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Text('Export', style: theme.textTheme.titleMedium),
            const SizedBox(width: 12),
            SegmentedButton<_ExportFormat>(
              segments: [
                for (final format in _ExportFormat.values)
                  ButtonSegment(value: format, label: Text(format.label)),
              ],
              selected: {_format},
              onSelectionChanged: (formats) =>
                  setState(() => _format = formats.single),
            ),
            const Spacer(),
            IconButton(
              tooltip: 'Copy',
              onPressed: _copyExport,
              icon: const Icon(Icons.copy),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Container(
          height: 240,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(8),
          ),
          child: SingleChildScrollView(
            child: SelectableText(
              _format.export(_layers),
              key: const Key('editor-export'),
              style: theme.textTheme.bodySmall?.copyWith(
                fontFamily: 'monospace',
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _Palette extends StatelessWidget {
  const _Palette({
    required this.category,
    required this.onCategory,
    required this.onKeycode,
  });

  final KeycodeCategory category;
  final ValueChanged<KeycodeCategory> onCategory;

  /// Null while no key is selected, which disables the palette.
  final ValueChanged<EditorKeycode>? onKeycode;

  @override
  Widget build(BuildContext context) {
    final onKeycode = this.onKeycode;
    final keys = Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final code in editorKeycodes[category]!)
          SizedBox(
            width: 68,
            height: 48,
            child: OutlinedButton(
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.all(4),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              onPressed: onKeycode == null ? null : () => onKeycode(code),
              child: _KeycodeLabel(code.label.isEmpty ? code.id : code.label),
            ),
          ),
      ],
    );
    // The categories sit beside the keys, or above them on a phone.
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 560) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final option in KeycodeCategory.values)
                    ChoiceChip(
                      label: Text(option.label),
                      selected: option == category,
                      onSelected: (_) => onCategory(option),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              keys,
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 120,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final option in KeycodeCategory.values)
                    ListTile(
                      dense: true,
                      title: Text(option.label),
                      selected: option == category,
                      onTap: () => onCategory(option),
                    ),
                ],
              ),
            ),
            Expanded(child: keys),
          ],
        );
      },
    );
  }
}

/// A keycode's name on its palette key: two words on two lines, one long
/// word scaled to fit.
class _KeycodeLabel extends StatelessWidget {
  const _KeycodeLabel(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    final text = Text(label, textAlign: TextAlign.center, maxLines: 2);
    return label.contains(' ')
        ? text
        : FittedBox(fit: BoxFit.scaleDown, child: text);
  }
}
