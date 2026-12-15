import 'package:flutter/services.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:material_ui/material_ui.dart';

import '../physical_board.dart';

/// A keymap an importer built from pasted source, with how many keys it
/// placed, anything the importer warned about, and the source it can
/// export back.
typedef ImportedLayout = ({
  Keymap keymap,
  int keyCount,
  List<String> warnings,
  String? exportedSource,
  String? exportedSourceLabel,
});

/// Builds a keymap from pasted source, or throws a format error whose
/// message the page shows.
typedef LayoutImporter = ImportedLayout Function(String source);

/// A named starting source the page offers, and the Dart that builds the
/// same document for the built-in presets.
typedef ImportPreset = ({String name, String source, String? dart});

/// The page the KLE and Ergogen imports share: pick a preset or paste
/// your own source, import it, and inspect the result.
///
/// The board is shown at true units in select mode, so tapping a key
/// reports its slot and binding instead of typing. It sits in a physical
/// case with printed legends, and the keycaps switch between flat and
/// sculpted. A bad source is reported in place and the last good import
/// stays. When the importer can write its source back, the page shows the
/// exported form below the board.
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
  bool _isSculpted = true;
  bool _showDart = false;

  /// The selected preset, while it is still the source in the field.
  ImportPreset? get _preset {
    final name = _presetName;
    if (name == null) return null;
    for (final preset in widget.presets) {
      if (preset.name == name) return preset;
    }
    return null;
  }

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
    _showDart = false;
    _import();
  }

  Future<void> _copy(String source) async {
    await Clipboard.setData(ClipboardData(text: source));
    if (!mounted) return;
    ScaffoldMessenger.maybeOf(context)
        ?.showSnackBar(const SnackBar(content: Text('Source copied')));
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
        if (_preset?.dart case final dart?) ...[
          SegmentedButton<bool>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: false, label: Text('Source')),
              ButtonSegment(value: true, label: Text('Dart')),
            ],
            selected: {_showDart},
            onSelectionChanged: (selection) =>
                setState(() => _showDart = selection.single),
          ),
          const SizedBox(height: 8),
          if (_showDart)
            _codeBlock(dart, key: const Key('import-dart'))
          else
            _sourceField(),
        ] else
          _sourceField(),
        const SizedBox(height: 12),
        Wrap(
          spacing: 12,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            FilledButton.icon(
              onPressed: _import,
              icon: const Icon(Icons.download),
              label: Text('Import ${widget.formatName}'),
            ),
            if (imported != null)
              Text(
                'Imported ${imported.keyCount} keys',
                style: theme.textTheme.bodyMedium,
              ),
          ],
        ),
        if (error != null) ...[
          const SizedBox(height: 12),
          Text(error, style: TextStyle(color: theme.colorScheme.error)),
        ],
        if (imported != null) ...[
          const SizedBox(height: 16),
          SectionHeading(
            'Board',
            trailing: KeycapStyleSwitch(
              isSculpted: _isSculpted,
              onChanged: (value) => setState(() => _isSculpted = value),
            ),
          ),
          KeymapView(
            keymap: imported.keymap,
            interaction: KeyboardInteraction.select,
            onKeySelected: _select,
            marks: _marks,
            sizing: const KeyboardSizing.units(),
            theme: physicalBoardTheme(
              context,
              keycap: _isSculpted ? const SculptedKeycap() : const FlatKeycap(),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _describe(_selection),
            key: const Key('import-selection'),
            style: theme.textTheme.bodySmall,
          ),
          for (final warning in imported.warnings)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.warning_amber,
                    size: 18,
                    color: theme.colorScheme.tertiary,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      warning,
                      style: TextStyle(color: theme.colorScheme.tertiary),
                    ),
                  ),
                ],
              ),
            ),
          if (imported.exportedSource case final source?) ...[
            const SizedBox(height: 16),
            SectionHeading(
              imported.exportedSourceLabel ?? 'Exported source',
              trailing: IconButton(
                tooltip: 'Copy',
                onPressed: () => _copy(source),
                icon: const Icon(Icons.copy),
              ),
            ),
            Container(
              height: 200,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(8),
              ),
              child: SingleChildScrollView(
                child: SelectableText(
                  source,
                  key: const Key('import-export'),
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontFamily: 'monospace',
                  ),
                ),
              ),
            ),
          ],
        ],
      ],
    );
  }

  Widget _sourceField() => TextField(
    key: const Key('import-source-field'),
    controller: _source,
    minLines: 4,
    maxLines: 8,
    onChanged: (_) => setState(() => _presetName = null),
    style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
    decoration: InputDecoration(
      labelText: '${widget.formatName} source',
      border: const OutlineInputBorder(),
    ),
  );

  /// Read-only source, styled like the export block below the board.
  Widget _codeBlock(String code, {Key? key}) {
    final theme = Theme.of(context);
    return Container(
      height: 220,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
      ),
      child: SingleChildScrollView(
        child: SelectableText(
          code,
          key: key,
          style: theme.textTheme.bodySmall?.copyWith(fontFamily: 'monospace'),
        ),
      ),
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
