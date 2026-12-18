import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:material_ui/material_ui.dart';

import 'math_keyboard.dart';
import 'math_labels.dart';
import 'math_keymap.dart';
import 'math_input_stage.dart';

/// Typing a math expression: the toolbar tabs switch between the
/// pinned home layer and the letters, the trackpoint and arrows move
/// the cursor, the `ƒx` key opens the functions panel, typed names
/// like `sin(` convert as you type, and a long press offers related
/// templates.
class MathExampleView extends StatefulWidget {
  const MathExampleView({super.key});

  @override
  State<MathExampleView> createState() => _MathExampleViewState();
}

class _MathExampleViewState extends State<MathExampleView> {
  final _textController = TextEditingController(text: 'sin(x)^2 + ∫(x) dx');
  final _focusNode = FocusNode(debugLabel: 'Math expression field');
  final _composer = InputComposer(stages: const [MathInputStage()]);
  late final TextEditingControllerTarget _target;
  final _undoController = UndoHistoryController();
  final List<String> _history = [];
  late final LayeredKeyboardController _controller;

  // Square caps throughout: the seed theme rounds layer and primary
  // keys into discs, which reads wrong among the square letter keys.
  static final KeyboardTheme _theme = KeyboardTheme.materialDark.copyWith(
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
    MathActionIds.sum: ('sum(, , )', 5),
    MathActionIds.product: ('prod(, , )', 5),
    MathActionIds.integral: ('int(, , )', 5),
    MathActionIds.doubleIntegral: ('iint(, , )', 5),
    MathActionIds.contourIntegral: ('oint(, , )', 5),
    MathActionIds.derivative: ('diff(, )', 3),
    MathActionIds.partialDerivative: ('partial(, )', 3),
    MathActionIds.limit: ('lim()', 1),
    MathActionIds.matrix: ('[[, ], [, ]]', 10),
    MathActionIds.ans: ('ans', 0),
  };

  @override
  void initState() {
    super.initState();
    // Enter is accent-filled from the theme's own primary color, and
    // pressed in the theme's primary pressed color, so the chosen
    // state stays vivid instead of falling back to the muted action
    // pressed tone; its hint takes the primary text color at full
    // strength for the same reason.
    final primary = _theme.primaryKeyColor;
    final primaryText = _theme.primaryKeyTextColor ?? _theme.textColor;
    final keymap = withMathLabels(
      MathKeymap.withTonalStyles(
        numpadStyle: const KeyStyle(color: Color(0xFF383D44)),
        accentStyle: primary == null
            ? null
            : KeyStyle(
                color: primary,
                pressedColor: _theme.primaryKeyPressedColor ?? primary,
                textColor: primaryText,
                iconColor: primaryText,
                hintTextStyle: TextStyle(color: primaryText),
              ),
      ),
    );
    _controller = LayeredKeyboardController(
      keymap: keymap,
      onKeyEvent: _onKeyEvent,
    );
    _target = TextEditingControllerTarget(
      _textController,
      focusNode: _focusNode,
      undoController: _undoController,
    );
    _controller.attachTarget(_target, composer: _composer);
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

  /// A rows-by-cols matrix of empty cells, cursor in the first cell.
  static String _matrixText(int rows, int cols) {
    final cellRow = '[${List.filled(cols, '').join(', ')}]';
    return '[${List.filled(rows, cellRow).join(', ')}]';
  }

  void _onKeyEvent(LayeredKeyboardEvent event) {
    if (event.type != LayeredKeyboardEventType.keyTap &&
        event.type != LayeredKeyboardEventType.keyRepeat) {
      return;
    }
    final action = event.effectiveAction;
    // Typing into an unfocused field focuses it first, so the cursor
    // shows where the text lands; the snippet path below writes the
    // controller directly and would otherwise stay invisible.
    if (!_focusNode.hasFocus && _focusNode.canRequestFocus) {
      _focusNode.requestFocus();
    }
    if (action is EnterAction) {
      final text = _textController.text.trim();
      if (text.isNotEmpty && (_history.isEmpty || _history.first != text)) {
        _history.insert(0, text);
        if (_history.length > 20) _history.removeLast();
      }
    }
    if (action is DismissKeyboardAction) {
      setState(() => _lastAction = 'dismiss');
      return;
    }
    if (action is NamedCustomAction) {
      final name = action.data?['name'] as String?;
      if (action.id == MathActionIds.fn && name != null) {
        _insertSnippet('$name()', 1);
        setState(() => _lastAction = 'fn:$name');
        return;
      }
      if (action.id == MathActionIds.matrix) {
        final rows = action.data?['rows'] as int? ?? 2;
        final cols = action.data?['cols'] as int? ?? rows;
        final text = _matrixText(rows, cols);
        _insertSnippet(text, text.length - 2);
        setState(() => _lastAction = action.id);
        return;
      }
      final snippet = _snippets[action.id];
      if (snippet != null) {
        _insertSnippet(snippet.$1, snippet.$2);
        setState(() => _lastAction = action.id);
      }
      return;
    }
    // The attached target types, and a panel that redirects the keys (the
    // functions search) receives them instead.
    setState(() => _lastAction = action.runtimeType.toString());
  }

  @override
  void dispose() {
    _target.dispose();
    _composer.dispose();
    _controller.dispose();
    _textController.dispose();
    _focusNode.dispose();
    _undoController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: KeyboardTheme.materialDark.board.backgroundColor,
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
                    focusNode: _focusNode,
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
                      Icon(
                        Icons.touch_app,
                        size: 14,
                        color: _theme.primaryKeyColor ?? Colors.white70,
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
                      Flexible(
                        child: Text(
                          'long-press for alternates',
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.end,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.4),
                            fontSize: 11,
                          ),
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
            functionsHistory: _history,
            onClear: () {
              _textController.clear();
              setState(() => _lastAction = 'clear');
            },
          ),
        ],
      ),
    );
  }
}
