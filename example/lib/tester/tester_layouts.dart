import 'package:flutter/services.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard_kle/flutter_layered_keyboard_kle.dart';

/// A physical board the tester draws: its keymap, imported from KLE,
/// and what the import made of its keys.
class TesterLayout {
  TesterLayout._(this.name, this.keymap, this.mapping, this.keyCount);

  /// Imports [kleSource] and works out which switch each key is.
  factory TesterLayout.fromKle(String name, String kleSource) {
    final kle = KleLayout.parse(kleSource);
    final mapping = kle.inferPhysicalKeys();
    final layer = kle.toLayer('base', layoutId: 'kle');
    final keymap = Keymap(
      name: name,
      layers: [
        layer.copyWith(
          bindings: {
            for (final entry in layer.bindings.entries)
              entry.key: _stacked(entry.value),
          },
        ),
      ],
      layouts: [kle.toLayout(physicalKeys: mapping.keys)],
    );
    return TesterLayout._(name, keymap, mapping, kle.keys.length);
  }

  /// The layout's name, as in "ANSI".
  final String name;

  /// The board, bound from its legends, with its physical keys on it.
  final Keymap keymap;

  /// The physical key of each slot, and the keys the import could not
  /// place.
  final KlePhysicalKeyMapping mapping;

  /// How many keys the board has.
  final int keyCount;

  /// The slot each physical key lights, from the layout's own map.
  late final Map<PhysicalKeyboardKey, String> slotFor = {
    for (final entry in mapping.keys.entries) entry.value: entry.key,
  };

  /// The keys the import could not place on a switch.
  List<KleKey> get unmapped => mapping.unmapped;
}

/// The full-size US ANSI board, 104 keys.
final ansiTesterLayout = TesterLayout.fromKle('ANSI', _ansiSource);

/// The full-size ISO board, 105 keys: a stepped Enter, a short left
/// Shift with the extra key beside it, and the key left of Enter.
final isoTesterLayout = TesterLayout.fromKle('ISO', _isoSource);

/// [binding] with a two-word lock legend on two lines, as a keycap
/// prints it.
KeyBinding _stacked(KeyBinding binding) {
  final text = binding.primaryLegend?.text;
  if (text != 'Scroll Lock' && text != 'Num Lock') return binding;
  final lines = text!.replaceAll(' ', '\n');
  return binding.copyWith(label: lines, primaryLegend: KeyLegend(lines));
}

const _functionKle = r'''
["Esc",{x:1},"F1","F2","F3","F4",{x:0.5},"F5","F6","F7","F8",{x:0.5},"F9","F10","F11","F12",{x:0.25},"PrtSc","Scroll Lock","Pause"],''';
const _numberKle = r'''
[{y:0.5},"~\n`","!\n1","@\n2","#\n3","$\n4","%\n5","^\n6","&\n7","*\n8","(\n9",")\n0","_\n-","+\n=",{w:2},"Backspace",{x:0.25},"Insert","Home","PgUp",{x:0.25},"Num Lock","/","*","-"],''';
const _modifierKle = r'''
[{w:1.25},"Ctrl",{w:1.25},"Win",{w:1.25},"Alt",{w:6.25},"",{w:1.25},"Alt",{w:1.25},"Win",{w:1.25},"Menu",{w:1.25},"Ctrl",{x:0.25},"←","↓","→",{x:0.25,w:2},"0\nIns",".\nDel"]''';
const _bottomKle =
    r'''"Z","X","C","V","B","N","M","<\n,",">\n.","?\n/",{w:2.75},"Shift",{x:1.25},"↑",{x:1.25},"1\nEnd","2\n↓","3\nPgDn",{h:2},"Enter"],''';
const _qwertyKle = r'''
[{w:1.5},"Tab","Q","W","E","R","T","Y","U","I","O","P","{\n[","}\n]",''';
const _navKle =
    r'''{x:0.25},"Delete","End","PgDn",{x:0.25},"7\nHome","8\n↑","9\nPgUp",{h:2},"+"],''';
const _homeKle = r'''
[{w:1.75},"Caps Lock","A","S","D","F","G","H","J","K","L",":\n;","\"\n'",''';

const _ansiSource =
    '$_functionKle$_numberKle$_qwertyKle'
    r'''{w:1.5},"|\n\\",'''
    '$_navKle$_homeKle'
    r'''{w:2.25},"Enter",{x:3.5},"4\n←","5","6\n→"],'''
    '\n'
    r'''[{w:2.25},"Shift",'''
    '$_bottomKle$_modifierKle';

const _isoSource =
    '$_functionKle$_numberKle$_qwertyKle'
    r'''{x:0.25,w:1.25,h:2,w2:1.5,h2:1,x2:-0.25},"Enter",'''
    '$_navKle$_homeKle'
    r'''"~\n#",{x:4.75},"4\n←","5","6\n→"],'''
    '\n'
    r'''[{w:1.25},"Shift","|\n\\",'''
    '$_bottomKle$_modifierKle';
