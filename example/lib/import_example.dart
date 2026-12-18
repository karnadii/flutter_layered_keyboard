import 'package:material_ui/material_ui.dart';

import 'ergo_example.dart';
import 'import/layout_import_page.dart';
import 'kle_import_example.dart';

/// Which import format the page is showing.
enum ImportFormat {
  /// keyboard-layout-editor.com JSON or raw data.
  kle,

  /// An Ergogen config's points section.
  ergo,
}

/// The "Import" page: import a KLE layout or an Ergogen config, inspect the
/// keys it places and read the source back.
class ImportExample extends StatefulWidget {
  /// Creates the import page, starting on [format].
  const ImportExample({super.key, this.format = ImportFormat.kle});

  /// The format the page opens on.
  final ImportFormat format;

  @override
  State<ImportExample> createState() => _ImportExampleState();
}

class _ImportExampleState extends State<ImportExample> {
  late ImportFormat _format = widget.format;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: Align(
            alignment: Alignment.centerLeft,
            child: SegmentedButton<ImportFormat>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: ImportFormat.kle, label: Text('KLE')),
                ButtonSegment(value: ImportFormat.ergo, label: Text('Ergogen')),
              ],
              selected: {_format},
              onSelectionChanged: (selection) =>
                  setState(() => _format = selection.single),
            ),
          ),
        ),
        Expanded(
          child: switch (_format) {
            ImportFormat.kle => LayoutImportPage(
              key: const ValueKey('import-kle'),
              formatName: 'KLE',
              description:
                  'Paste a layout from keyboard-layout-editor.com — its '
                  'Raw data tab, or the full JSON download — and import it. '
                  'Keys keep the proportions KLE drew them at, and the page '
                  'says which switch each one is; tap a key to inspect it. '
                  'The built-in presets also show the same board as Dart '
                  'builder code.',
              presets: [
                for (final preset in klePresets)
                  (name: preset.name, source: preset.source, dart: preset.dart),
              ],
              importer: importKle,
            ),
            ImportFormat.ergo => LayoutImportPage(
              key: const ValueKey('import-ergo'),
              formatName: 'Ergogen',
              description:
                  'Paste an Ergogen config (its points section; other '
                  'sections are ignored) and import it. Points are placed in '
                  'millimetres and shown at true proportions; tap a key to '
                  'inspect it. The "Small split" preset is written with the '
                  'typed model.',
              presets: [
                for (final preset in ergoPresets)
                  (name: preset.name, source: preset.source, dart: preset.dart),
              ],
              importer: importErgogen,
            ),
          },
        ),
      ],
    );
  }
}
