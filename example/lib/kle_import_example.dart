import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard_kle/flutter_layered_keyboard_kle.dart';
import 'package:material_ui/material_ui.dart';

import 'import/layout_import_page.dart';

/// A compact board with a stepped ISO-style Enter, in KLE's raw-data
/// form exactly as the site's "Raw data" tab gives it: no outer
/// brackets and unquoted property names.
const kleSteppedEnterSource = '''
{name:"Stepped Enter"},
[{w:1.5},"Esc","1","2","3",{w:2},"Backspace"],
[{w:1.5},"Tab","Q","W","E","R",{x:0.25,w:1.25,w2:1.5,h:2,h2:1,x2:-0.25},"Enter"],
[{w:1.75},"Caps Lock","A","S","D","F"],
[{w:2.25},"Shift","Z","X","C",{w:2.75},""]''';

/// A standard ANSI 60% board in KLE's raw-data form, with shifted
/// legends above the base ones.
const kleAnsi60Source = r'''
{name:"ANSI 60%"},
["~\n`","!\n1","@\n2","#\n3","$\n4","%\n5","^\n6","&\n7","*\n8","(\n9",")\n0","_\n-","+\n=",{w:2},"Backspace"],
[{w:1.5},"Tab","Q","W","E","R","T","Y","U","I","O","P","{\n[","}\n]",{w:1.5},"|\n\\"],
[{w:1.75},"Caps Lock","A","S","D","F","G","H","J","K","L",":\n;","\"\n'",{w:2.25},"Enter"],
[{w:2.25},"Shift","Z","X","C","V","B","N","M","<\n,",">\n.","?\n/",{w:2.75},"Shift"],
[{w:1.25},"Ctrl",{w:1.25},"Win",{w:1.25},"Alt",{w:6.25},"",{w:1.25},"Alt",{w:1.25},"Win",{w:1.25},"Menu",{w:1.25},"Ctrl"]''';

/// Imports a keyboard-layout-editor.com layout.
///
/// `KleLayout.parse` reads the JSON, `toLayout` places its keys (stepped
/// keys become polygons) and `toLayer` binds them from their legends.
ImportedLayout importKle(String source) {
  final kle = KleLayout.parse(source);
  final keymap = Keymap(
    name: kle.metadata.name ?? 'KLE import',
    layers: [kle.toLayer('base', layoutId: 'kle')],
    layouts: [kle.toLayout()],
  );
  keymap.validate();
  return (keymap: keymap, keyCount: kle.keys.length, warnings: const []);
}

/// The "Import KLE" page.
class KleImportExample extends StatelessWidget {
  /// Creates the KLE import page.
  const KleImportExample({super.key});

  @override
  Widget build(BuildContext context) {
    return const LayoutImportPage(
      formatName: 'KLE',
      description:
          'Paste a layout from keyboard-layout-editor.com — its Raw data '
          'tab, or the full JSON download — and import it. Keys keep the '
          'proportions KLE drew them at; tap one to inspect it.',
      presets: [
        (name: 'Stepped Enter', source: kleSteppedEnterSource),
        (name: 'ANSI 60%', source: kleAnsi60Source),
      ],
      importer: importKle,
    );
  }
}
