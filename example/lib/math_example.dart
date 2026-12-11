import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:material_ui/material_ui.dart';

import 'math_keyboard.dart';
import 'math_labels.dart';
import 'math_keymap.dart';

/// Typing a math expression: the bottom-row `fx` and `ABC` keys switch
/// layers, the trackpoint moves the cursor, the `ƒ` key opens quick
/// functions, and a long press offers related templates.
class MathExampleView extends StatefulWidget {
  const MathExampleView({super.key});

  @override
  State<MathExampleView> createState() => _MathExampleViewState();
}

class _MathExampleViewState extends State<MathExampleView> {
  final _textController = TextEditingController(text: 'sin(x)^2 + ∫(x) dx');
  final _handler = TextInputHandler();
  final _undoController = UndoHistoryController();
  late final LayeredKeyboardController _controller;

  // Square caps throughout: the seed theme rounds layer and primary
  // keys into discs, which reads wrong among the square letter keys.
  static final KeyboardTheme _theme = KeyboardThemes.gboardDark.copyWith(
    actionKeyBorderRadius: BorderRadius.circular(6),
    primaryKeyBorderRadius: BorderRadius.circular(6),
    layerKeyBorderRadius: BorderRadius.circular(6),
  );
  String _lastAction = '—';

  static const _snippets = <String, (String text, int cursorBack)>{
    MathActionIds.square: ('^2', 0),
    MathActionIds.cube: ('^3', 0),
    MathActionIds.reciprocal: ('^(-1)', 0),
    MathActionIds.power: ('^()', 1),
    MathActionIds.subscript: ('_()', 1),
    MathActionIds.exp10: ('10^()', 1),
    MathActionIds.expE: ('e^()', 1),
    MathActionIds.exp2: ('2^()', 1),
    MathActionIds.sqrt: ('sqrt()', 1),
    MathActionIds.cbrt: ('cbrt()', 1),
    MathActionIds.nthRoot: ('root(, )', 4),
    MathActionIds.fraction: ('()/()', 4),
    MathActionIds.abs: ('abs()', 1),
    MathActionIds.norm: ('norm()', 1),
    MathActionIds.floor: ('floor()', 1),
    MathActionIds.ceil: ('ceil()', 1),
    MathActionIds.sum: ('sum(, )', 4),
    MathActionIds.product: ('prod(, )', 4),
    MathActionIds.integral: ('int()', 1),
    MathActionIds.doubleIntegral: ('iint()', 1),
    MathActionIds.contourIntegral: ('oint()', 1),
    MathActionIds.derivative: ('diff(, )', 4),
    MathActionIds.partialDerivative: ('partial(, )', 4),
    MathActionIds.limit: ('lim(', 0),
    MathActionIds.matrix: ('[[, ], [, ]]', 9),
    MathActionIds.ans: ('ans', 0),
  };

  @override
  void initState() {
    super.initState();
    final keymap = withMathLabels(
      MathKeymap.withTonalStyles(
        numpadTheme: _theme.copyWith(keyColor: const Color(0xFF383D44)),
        accentTheme: _theme.copyWith(
          actionKeyColor: const Color(0xFF2563EB),
          actionKeyPressedColor: const Color(0xFF1D4ED8),
          actionIconColor: Colors.white,
          textColor: Colors.white,
        ),
      ),
    );
    _controller = LayeredKeyboardController(
      keymap: keymap,
      onKeyEvent: _onKeyEvent,
    );
  }

  void _insertSnippet(String snippet, int cursorBack) {
    final value = _textController.value;
    final start = value.selection.isValid
        ? value.selection.start.clamp(0, value.text.length)
        : value.text.length;
    final end = value.selection.isValid
        ? value.selection.end.clamp(0, value.text.length)
        : value.text.length;
    final nextText =
        value.text.substring(0, start) + snippet + value.text.substring(end);
    final cursor = (start + snippet.length - cursorBack).clamp(
      0,
      nextText.length,
    );
    _textController.value = value.copyWith(
      text: nextText,
      selection: TextSelection.collapsed(offset: cursor),
      composing: TextRange.empty,
    );
  }

  void _onKeyEvent(LayeredKeyboardEvent event) {
    if (event.type != LayeredKeyboardEventType.keyTap &&
        event.type != LayeredKeyboardEventType.keyRepeat) {
      return;
    }
    final action = event.effectiveAction;
    if (action is DismissKeyboardAction) {
      setState(() => _lastAction = 'dismiss');
      return;
    }
    if (action is CustomAction) {
      final name = action.data?['name'] as String?;
      if (action.id == MathActionIds.fn && name != null) {
        _insertSnippet('$name()', 1);
        setState(() => _lastAction = 'fn:$name');
        return;
      }
      final snippet = _snippets[action.id];
      if (snippet != null) {
        _insertSnippet(snippet.$1, snippet.$2);
        setState(() => _lastAction = action.id);
      }
      return;
    }
    _handler.applyEventToController(
      _textController,
      event,
      undoController: _undoController,
    );
    setState(() => _lastAction = action.runtimeType.toString());
  }

  @override
  void dispose() {
    _handler.dispose();
    _controller.dispose();
    _textController.dispose();
    _undoController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: KeyboardThemes.gboardDark.backgroundColor,
      child: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'EXPRESSION',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.5),
                      fontSize: 11,
                      letterSpacing: 1.2,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _textController,
                    undoController: _undoController,
                    autofocus: true,
                    onTapOutside: (_) {},
                    keyboardType: TextInputType.none,
                    showCursor: true,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 24,
                      fontFamily: 'monospace',
                    ),
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: const Color(0xFF24272B),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                      contentPadding: const EdgeInsets.all(16),
                    ),
                    minLines: 2,
                    maxLines: 3,
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      const Icon(
                        Icons.touch_app,
                        size: 14,
                        color: Colors.blueAccent,
                      ),
                      const SizedBox(width: 6),
                      ListenableBuilder(
                        listenable: _controller,
                        builder: (context, _) => Chip(
                          visualDensity: VisualDensity.compact,
                          backgroundColor: Colors.white10,
                          side: BorderSide.none,
                          label: Text(switch (_controller.currentLayerName) {
                            MathLayerIds.functions => 'f(x)',
                            MathLayerIds.abc => 'abc',
                            final name => name,
                          }, style: const TextStyle(color: Colors.white70)),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'last: $_lastAction',
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.65),
                            fontSize: 12,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'long-press for alternates',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.4),
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          MathKeyboard(
            controller: _controller,
            undoController: _undoController,
            theme: _theme,
          ),
        ],
      ),
    );
  }
}
