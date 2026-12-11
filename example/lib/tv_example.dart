import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:material_ui/material_ui.dart';

import 'thinkpad_theme.dart';

/// Typing with a remote control: focus moves between keys with the arrows.
class TVExampleView extends StatefulWidget {
  const TVExampleView({super.key});

  @override
  State<TVExampleView> createState() => _TVExampleViewState();
}

class _TVExampleViewState extends State<TVExampleView> {
  late final LayeredKeyboardController _keyboardController;
  final TextInputHandler _inputHandler = TextInputHandler();

  String _text = '';
  int _cursorPosition = 0;

  @override
  void initState() {
    super.initState();
    _keyboardController = LayeredKeyboardController(
      keymap: UsEnKeymap.withoutEmojiKey,
      onKeyEvent: _onKeyEvent,
    );
  }

  void _onKeyEvent(LayeredKeyboardEvent event) {
    if (event.type == LayeredKeyboardEventType.keyTap) {
      final value = _inputHandler.applyEventToValue(
        TextEditingValue(
          text: _text,
          selection: TextSelection.collapsed(offset: _cursorPosition),
        ),
        event,
      );
      setState(() {
        _text = value.text;
        _cursorPosition = value.selection.baseOffset;
      });
    }
  }

  @override
  void dispose() {
    _inputHandler.dispose();
    _keyboardController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = thinkpadTheme(Theme.of(context).colorScheme.primary).copyWith(
      focus: const KeyboardFocusTheme(
        keyColor: Color(0xFF424242),
        border: BorderSide(color: Colors.orangeAccent, width: 3),
        scale: 1.08,
        textStyle: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
      ),
      keyElevation: 2,
    );

    return ColoredBox(
      color: const Color(0xFF121212),
      child: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  const Text(
                    'Remote and D-pad',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Move between keys with the arrow keys or the D-pad below.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white54, fontSize: 14),
                  ),
                  const SizedBox(height: 24),
                  _buildTVInput(),
                  const SizedBox(height: 24),
                  _buildSimulatedDPad(),
                ],
              ),
            ),
          ),
          LayeredKeyboard(
            controller: _keyboardController,
            enableFocusNavigation: true,
            theme: theme,
          ),
        ],
      ),
    );
  }

  Widget _buildTVInput() {
    final before = _text.substring(0, _cursorPosition);
    final after = _cursorPosition < _text.length
        ? _text.substring(_cursorPosition)
        : '';

    return Focus(
      child: Builder(
        builder: (context) {
          final isFocused = Focus.of(context).hasFocus;
          return Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            decoration: BoxDecoration(
              color: Colors.grey[900],
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: isFocused ? Colors.orangeAccent : Colors.white10,
                width: 2,
              ),
            ),
            child: RichText(
              text: TextSpan(
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 24,
                  fontFamily: 'monospace',
                ),
                children: [
                  TextSpan(text: before),
                  const WidgetSpan(
                    child: _BlinkingCursor(),
                    alignment: PlaceholderAlignment.middle,
                  ),
                  TextSpan(text: after),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildSimulatedDPad() {
    return Column(
      children: [
        const Text(
          'D-pad',
          style: TextStyle(color: Colors.white38, fontSize: 12),
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(width: 56),
            _dpadButton(Icons.arrow_upward, TraversalDirection.up),
            const SizedBox(width: 56),
          ],
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _dpadButton(Icons.arrow_back, TraversalDirection.left),
            const SizedBox(width: 8),
            ExcludeFocus(
              child: ElevatedButton(
                onPressed: _simulateSelect,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.orangeAccent,
                  foregroundColor: Colors.black,
                  shape: const CircleBorder(),
                  padding: const EdgeInsets.all(20),
                ),
                child: const Text(
                  'OK',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ),
            const SizedBox(width: 8),
            _dpadButton(Icons.arrow_forward, TraversalDirection.right),
          ],
        ),
        _dpadButton(Icons.arrow_downward, TraversalDirection.down),
      ],
    );
  }

  Widget _dpadButton(IconData icon, TraversalDirection direction) {
    return ExcludeFocus(
      child: IconButton(
        onPressed: () {
          FocusManager.instance.primaryFocus?.focusInDirection(direction);
        },
        icon: Icon(icon, color: Colors.white, size: 24),
        style: IconButton.styleFrom(
          backgroundColor: Colors.grey[850],
          padding: const EdgeInsets.all(14),
        ),
      ),
    );
  }

  void _simulateSelect() {
    final focusedKey = _keyboardController.focusedKey;
    if (focusedKey != null) {
      _keyboardController.tapKey(focusedKey);
    }
  }
}

class _BlinkingCursor extends StatefulWidget {
  const _BlinkingCursor();

  @override
  State<_BlinkingCursor> createState() => _BlinkingCursorState();
}

class _BlinkingCursorState extends State<_BlinkingCursor>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _controller,
      child: Container(width: 2.5, height: 28, color: Colors.orangeAccent),
    );
  }
}
