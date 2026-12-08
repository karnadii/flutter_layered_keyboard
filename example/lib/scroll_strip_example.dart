import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:material_ui/material_ui.dart';

KeyBinding _key(String id, String value, {String? label}) => KeyBinding(
  action: KeyboardAction.character(value),
  label: label ?? value,
  id: KeyId(id),
);

final _operatorKeys = <KeyBinding>[
  _key('op:+', '+'),
  _key('op:-', '-', label: '−'),
  _key('op:*', '*', label: '×'),
  _key('op:/', '/', label: '÷'),
  _key('op:%', '%'),
  _key('op:=', '='),
  _key('op:(', '('),
  _key('op:)', ')'),
  _key('op:^', '^'),
  _key('op:sqrt', '√'),
];

final _symbolKeys = <KeyBinding>[
  _key('sym:α', 'α'),
  _key('sym:β', 'β'),
  _key('sym:γ', 'γ'),
  _key('sym:δ', 'δ'),
  _key('sym:ε', 'ε'),
  _key('sym:θ', 'θ'),
  _key('sym:λ', 'λ'),
  _key('sym:π', 'π'),
  _key('sym:∑', '∑'),
  _key('sym:∫', '∫'),
  _key('sym:∞', '∞'),
  _key('sym:≠', '≠'),
  _key('sym:≤', '≤'),
  _key('sym:≥', '≥'),
  _key('sym:±', '±'),
  _key('sym:°', '°'),
];

final _digitKeys = <KeyBinding>[
  _key('digit:7', '7'),
  _key('digit:8', '8'),
  _key('digit:9', '9'),
  _key('digit:4', '4'),
  _key('digit:5', '5'),
  _key('digit:6', '6'),
  _key('digit:1', '1'),
  _key('digit:2', '2'),
  _key('digit:3', '3'),
  _key('digit:.', '.'),
  _key('digit:0', '0'),
  const KeyBinding(
    action: KeyboardAction.backspace(),
    label: '⌫',
    icon: KeyboardIcons.backspace,
    id: KeyId('digit:backspace'),
  ),
];

KeyboardLayout _numberPadLayout() => KeyboardLayout.validated(
  'numpad',
  ColumnNode([
    LayoutChild.fixed(
      ScrollNode(
        id: 'symbols',
        axis: Axis.horizontal,
        visibleUnits: 4,
        snapToPages: true,
        children: [for (final key in _symbolKeys) KeySlot(key.id!)],
      ),
      1,
    ),
    LayoutChild.fixed(
      RowNode([
        LayoutChild.fixed(
          ScrollNode(
            id: 'operators',
            axis: Axis.vertical,
            visibleUnits: 4,
            children: [for (final key in _operatorKeys) KeySlot(key.id!)],
          ),
          1,
        ),
        LayoutChild.flex(
          GridNode(
            columns: 3,
            rows: 4,
            cells: [
              for (var i = 0; i < _digitKeys.length; i++)
                GridCell(
                  node: KeySlot(_digitKeys[i].id!),
                  column: i % 3,
                  row: i ~/ 3,
                ),
            ],
          ),
          3,
        ),
      ]),
      4,
    ),
  ]),
);

/// A Gboard-style number pad: the operator column scrolls vertically and the
/// symbol row pages sideways.
final KeyboardKeymap scrollStripNumberPad = KeyboardKeymap(
  name: 'Number pad',
  defaultLayerName: 'numpad',
  layouts: {'numpad': _numberPadLayout()},
  layers: {
    'numpad': KeyboardLayer(
      name: 'numpad',
      layoutId: 'numpad',
      bindings: {
        for (final key in [..._operatorKeys, ..._symbolKeys, ..._digitKeys])
          key.id!: key,
      },
    ),
  },
);

/// Types into a field with the scrolling number pad.
class ScrollStripExampleView extends StatefulWidget {
  /// Creates the example.
  const ScrollStripExampleView({super.key});

  @override
  State<ScrollStripExampleView> createState() => _ScrollStripExampleViewState();
}

class _ScrollStripExampleViewState extends State<ScrollStripExampleView> {
  final TextEditingController _text = TextEditingController();
  final TextInputHandler _handler = TextInputHandler();
  late final LayeredKeyboardController _controller;

  @override
  void initState() {
    super.initState();
    _controller = LayeredKeyboardController(
      keymap: scrollStripNumberPad,
      onKeyEvent: (event) => _handler.applyEventToController(_text, event),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    _handler.dispose();
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final theme = isDark
        ? KeyboardThemes.gboardDark
        : KeyboardThemes.gboardLight;
    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Scroll the operator column, page the symbol row.',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _text,
                  autofocus: true,
                  onTapOutside: (_) {},
                  keyboardType: TextInputType.none,
                  showCursor: true,
                  minLines: 2,
                  maxLines: 4,
                  style: const TextStyle(fontFamily: 'monospace', fontSize: 20),
                  decoration: InputDecoration(
                    labelText: 'Expression',
                    hintText: '12 + 3 × 4',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    suffixIcon: IconButton(
                      onPressed: _text.clear,
                      icon: const Icon(Icons.clear),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        LayeredKeyboard(
          controller: _controller,
          theme: theme,
          bodyUnits: 5,
          spacebarLabel: 'space',
        ),
      ],
    );
  }
}
