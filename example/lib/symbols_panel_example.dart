import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:material_ui/material_ui.dart';

/// A placeholder "Symbols" panel for the app keyboard.
///
/// It is the shape a real emoji or symbol panel takes: its search box takes
/// the keys through `KeyboardPanelContext.redirectTextTo`, and the letters
/// layer stays below it.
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
  static const List<String> _symbols = [
    '@',
    '#',
    r'$',
    '%',
    '&',
    '*',
    '+',
    '=',
    '(',
    ')',
    '/',
    r'\',
    '<',
    '>',
    '[',
    ']',
    '{',
    '}',
    '~',
    '^',
    '°',
    '±',
    '§',
    '¶',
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

  @override
  Widget build(BuildContext context) {
    final panel = widget.panelContext;
    final theme = panel.theme;
    final scale = panel.scaleFactor;
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: _search,
      builder: (context, value, _) {
        final query = value.text.toLowerCase();
        final shown = _symbols
            .where((symbol) => symbol.toLowerCase().contains(query))
            .toList();
        return ColoredBox(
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
                          value.text.isEmpty ? 'Search symbols' : value.text,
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
                      for (final symbol in shown)
                        InkWell(
                          borderRadius: BorderRadius.circular(10 * scale),
                          onTap: () => _target.commitText(symbol),
                          child: Container(
                            width: 44 * scale,
                            height: 44 * scale,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: theme.keyColor,
                              borderRadius: BorderRadius.circular(10 * scale),
                            ),
                            child: Text(
                              symbol,
                              style: TextStyle(
                                color: theme.textColor,
                                fontSize: 20 * scale,
                              ),
                            ),
                          ),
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
