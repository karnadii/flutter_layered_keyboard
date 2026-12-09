import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:material_ui/material_ui.dart';

/// A "Symbols" panel for the app keyboard, shaped like a real emoji or
/// symbol picker.
///
/// - The letters below the panel type into its search box, through
///   `KeyboardPanelContext.redirectTextTo`, so "dol" finds the dollar sign.
/// - Tapping a symbol inserts it into the text field being edited, which
///   keeps focus the whole time.
final KeyboardPanel symbolsPanel = KeyboardPanel(
  semanticLabel: 'Symbols',
  keyLayerName: 'default',
  builder: (context, panel) => SymbolsPanel(panelContext: panel),
);

/// The content of [symbolsPanel].
class SymbolsPanel extends StatefulWidget {
  /// Creates the panel content for [panelContext].
  const SymbolsPanel({super.key, required this.panelContext});

  /// What the panel may do with the keyboard.
  final KeyboardPanelContext panelContext;

  @override
  State<SymbolsPanel> createState() => _SymbolsPanelState();
}

class _SymbolsPanelState extends State<SymbolsPanel> {
  /// Each symbol with its Unicode-style name, which the search matches and a
  /// screen reader speaks.
  static const List<(String, String)> _symbols = [
    ('@', 'at'),
    ('#', 'number sign'),
    (r'$', 'dollar sign'),
    ('€', 'euro sign'),
    ('£', 'pound sign'),
    ('¥', 'yen sign'),
    ('%', 'percent sign'),
    ('&', 'ampersand'),
    ('*', 'asterisk'),
    ('+', 'plus sign'),
    ('−', 'minus sign'),
    ('×', 'multiplication sign'),
    ('÷', 'division sign'),
    ('=', 'equals sign'),
    ('≠', 'not equal to'),
    ('±', 'plus-minus sign'),
    ('(', 'left parenthesis'),
    (')', 'right parenthesis'),
    ('[', 'left square bracket'),
    (']', 'right square bracket'),
    ('{', 'left curly bracket'),
    ('}', 'right curly bracket'),
    ('<', 'less-than sign'),
    ('>', 'greater-than sign'),
    ('/', 'slash'),
    (r'\', 'backslash'),
    ('~', 'tilde'),
    ('^', 'caret'),
    ('°', 'degree sign'),
    ('§', 'section sign'),
    ('¶', 'pilcrow sign'),
    ('©', 'copyright sign'),
    ('®', 'registered sign'),
    ('™', 'trade mark sign'),
    ('•', 'bullet'),
    ('…', 'ellipsis'),
    ('→', 'rightwards arrow'),
    ('←', 'leftwards arrow'),
    ('✓', 'check mark'),
  ];

  final TextEditingController _search = TextEditingController();
  late final TextEditingControllerTarget _target;

  @override
  void initState() {
    super.initState();
    _target = TextEditingControllerTarget(
      _search,
      // Enter in the search closes the panel instead of typing a line break.
      onAction: (_) => widget.panelContext.close(),
    );
    // The main field keeps focus; the keys edit this target instead.
    widget.panelContext.redirectTextTo(_target);
  }

  @override
  void dispose() {
    widget.panelContext.redirectTextTo(null);
    _target.dispose();
    _search.dispose();
    super.dispose();
  }

  /// Inserts [symbol] into the field being edited, not into the search.
  ///
  /// The field's target edits through its `TextInputClient`, so its
  /// formatters and callbacks run as for a typed key.
  void _insert(String symbol) {
    LayeredKeyboardInput.maybeOf(context)?.textTarget.value?.commitText(symbol);
  }

  @override
  Widget build(BuildContext context) {
    final panel = widget.panelContext;
    final theme = panel.theme;
    final scale = panel.scaleFactor;
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: _search,
      builder: (context, value, _) {
        final query = value.text.toLowerCase();
        final shown = [
          for (final (symbol, name) in _symbols)
            if (query.isEmpty || symbol == query || name.contains(query))
              (symbol, name),
        ];
        // The keyboard sits outside the app's Scaffold, so the panel brings
        // the Material its ink buttons draw on.
        return Material(
          color: theme.backgroundColor,
          child: Column(
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(
                  8 * scale,
                  8 * scale,
                  4 * scale,
                  4 * scale,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Container(
                        height: 40 * scale,
                        alignment: Alignment.centerLeft,
                        padding: EdgeInsets.symmetric(horizontal: 12 * scale),
                        decoration: BoxDecoration(
                          color: theme.keyColor,
                          borderRadius: theme.keyBorderRadius,
                        ),
                        child: Text(
                          value.text.isEmpty
                              ? 'Search symbols, like "dollar"'
                              : value.text,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: value.text.isEmpty
                                ? theme.hintColor ?? theme.textColor
                                : theme.textColor,
                            fontSize: 15 * scale,
                          ),
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: panel.close,
                      tooltip: 'Close symbols',
                      icon: Icon(
                        Icons.close,
                        color: theme.textColor,
                        size: 20 * scale,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: EdgeInsets.symmetric(horizontal: 8 * scale),
                  child: Wrap(
                    spacing: 8 * scale,
                    runSpacing: 8 * scale,
                    children: [
                      for (final (symbol, name) in shown)
                        _SymbolButton(
                          symbol: symbol,
                          name: name,
                          theme: theme,
                          scale: scale,
                          onTap: () => _insert(symbol),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// One symbol of the panel, spoken by its name.
class _SymbolButton extends StatelessWidget {
  const _SymbolButton({
    required this.symbol,
    required this.name,
    required this.theme,
    required this.scale,
    required this.onTap,
  });

  final String symbol;
  final String name;
  final KeyboardTheme theme;
  final double scale;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(10 * scale);
    return Semantics(
      button: true,
      label: name,
      excludeSemantics: true,
      child: InkWell(
        borderRadius: radius,
        onTap: onTap,
        child: Container(
          width: 44 * scale,
          height: 44 * scale,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: theme.keyColor,
            borderRadius: radius,
          ),
          child: Text(
            symbol,
            style: TextStyle(color: theme.textColor, fontSize: 20 * scale),
          ),
        ),
      ),
    );
  }
}
