import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:material_ui/material_ui.dart';

/// A keymap an importer built from pasted source, with how many keys it
/// placed and anything the importer warned about.
typedef ImportedLayout = ({Keymap keymap, int keyCount, List<String> warnings});

/// Builds a keymap from pasted source, or throws a format error whose
/// message the page shows.
typedef LayoutImporter = ImportedLayout Function(String source);

/// A named starting source the page offers.
typedef ImportPreset = ({String name, String source});

/// The page the KLE and Ergogen imports share: pick a preset or paste
/// your own source, import it, and inspect the result.
///
/// The result is shown in a `KeymapView` at true units in select mode,
/// so tapping a key reports its slot and binding instead of typing.
/// A bad source is reported in place and the last good import stays.
class LayoutImportPage extends StatefulWidget {
  /// Creates an import page for one format.
  const LayoutImportPage({
    super.key,
    required this.formatName,
    required this.description,
    required this.presets,
    required this.importer,
  });

  /// The format's name, as in "KLE" or "Ergogen".
  final String formatName;

  /// What the page shows and how to get source for it.
  final String description;

  /// The sources offered as starting points; the first is imported
  /// when the page opens.
  final List<ImportPreset> presets;

  /// Turns source into a keymap.
  final LayoutImporter importer;

  @override
  State<LayoutImportPage> createState() => _LayoutImportPageState();
}

class _LayoutImportPageState extends State<LayoutImportPage> {
  late final TextEditingController _source = TextEditingController(
    text: widget.presets.first.source,
  );
  late String? _presetName = widget.presets.first.name;
  ImportedLayout? _imported;
  String? _error;
  KeySelection? _selection;
  final KeyMarks _marks = KeyMarks();

  @override
  void initState() {
    super.initState();
    _import();
  }

  @override
  void dispose() {
    _source.dispose();
    _marks.dispose();
    super.dispose();
  }

  void _import() {
    try {
      final imported = widget.importer(_source.text);
      setState(() {
        _imported = imported;
        _error = null;
        _selection = null;
      });
      _marks.clear();
    } on Exception catch (error) {
      setState(() => _error = '$error');
    } on ArgumentError catch (error) {
      setState(() => _error = '${error.message}');
    }
  }

  void _select(KeySelection selection) {
    _marks.setAll({selection.slotId: const KeyMark.selected()});
    setState(() => _selection = selection);
  }

  void _usePreset(ImportPreset preset) {
    _source.text = preset.source;
    _presetName = preset.name;
    _import();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final imported = _imported;
    final error = _error;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(widget.description, style: theme.textTheme.bodyMedium),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final preset in widget.presets)
              ChoiceChip(
                label: Text(preset.name),
                selected: preset.name == _presetName,
                onSelected: (_) => _usePreset(preset),
              ),
          ],
        ),
        const SizedBox(height: 12),
        TextField(
          key: const Key('import-source-field'),
          controller: _source,
          minLines: 6,
          maxLines: 14,
          onChanged: (_) => setState(() => _presetName = null),
          style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
          decoration: InputDecoration(
            labelText: '${widget.formatName} source',
            border: const OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            FilledButton.icon(
              onPressed: _import,
              icon: const Icon(Icons.download),
              label: Text('Import ${widget.formatName}'),
            ),
            const SizedBox(width: 12),
            if (imported != null)
              Expanded(
                child: Text(
                  'Imported ${imported.keyCount} keys',
                  style: theme.textTheme.bodyMedium,
                ),
              ),
          ],
        ),
        if (error != null) ...[
          const SizedBox(height: 12),
          Text(error, style: TextStyle(color: theme.colorScheme.error)),
        ],
        if (imported != null)
          for (final warning in imported.warnings)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                warning,
                style: TextStyle(color: theme.colorScheme.tertiary),
              ),
            ),
        const SizedBox(height: 16),
        if (imported != null)
          KeymapView(
            keymap: imported.keymap,
            interaction: KeyboardInteraction.select,
            onKeySelected: _select,
            marks: _marks,
          ),
        const SizedBox(height: 12),
        Text(
          _describe(_selection),
          key: const Key('import-selection'),
          style: theme.textTheme.bodySmall,
        ),
      ],
    );
  }

  static String _describe(KeySelection? selection) {
    if (selection == null) return 'Tap a key to inspect it.';
    final binding = selection.binding;
    final label = binding?.label;
    return 'Slot ${selection.slotId}'
        '${label == null || label.isEmpty ? '' : ': "$label"'}'
        '${binding == null ? ' (empty)' : ''}';
  }
}
