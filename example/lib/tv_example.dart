import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:material_ui/material_ui.dart';

import 'thinkpad_theme.dart';

const _pageBackground = Color(0xFF101216);
const _panelBackground = Color(0xFF1B1E24);
const _buttonBackground = Color(0xFF1F2229);
const _borderColor = Color(0xFF060708);
const _onBoard = Color(0xFFC9CDD4);
const _muted = Color(0xFF8A8F98);
const _accent = Color(0xFFC1272D);

/// Typing with a remote control: focus moves between keys with the
/// arrows, and OK presses the highlighted key.
class TVExampleView extends StatefulWidget {
  const TVExampleView({super.key});

  @override
  State<TVExampleView> createState() => _TVExampleViewState();
}

class _TVExampleViewState extends State<TVExampleView> {
  late final LayeredKeyboardController _keyboardController;
  final _composer = InputComposer();

  String _text = '';
  int _cursorPosition = 0;
  int _pressCount = 0;
  String? _lastFocusLabel;
  final List<String> _events = ['Ready — arrows or the remote move focus'];

  @override
  void initState() {
    super.initState();
    _keyboardController = LayeredKeyboardController(
      keymap: UsEnKeymap.standard,
      onKeyEvent: _onKeyEvent,
    );
    _keyboardController.addListener(_onControllerTick);
  }

  @override
  void dispose() {
    _keyboardController.removeListener(_onControllerTick);
    _composer.dispose();
    _keyboardController.dispose();
    super.dispose();
  }

  void _onControllerTick() {
    if (!mounted) return;
    final label = _keyboardController.focusedBinding?.label;
    if (label == _lastFocusLabel) return;
    _lastFocusLabel = label;
    if (label != null && label.isNotEmpty) {
      setState(() => _log('Focused $label'));
    }
  }

  void _log(String entry) {
    _events.insert(0, entry);
    if (_events.length > 30) _events.removeLast();
  }

  void _onKeyEvent(LayeredKeyboardEvent event) {
    if (event.type == LayeredKeyboardEventType.keyTap) {
      final value = _composer.applyToValue(
        TextEditingValue(
          text: _text,
          selection: TextSelection.collapsed(offset: _cursorPosition),
        ),
        event,
      );
      setState(() {
        _text = value.text;
        _cursorPosition = value.selection.baseOffset;
        _pressCount++;
        _log('Pressed ${event.binding.label}');
      });
    }
  }

  void _clear() {
    setState(() {
      _text = '';
      _cursorPosition = 0;
      _log('Cleared');
    });
  }

  void _simulateSelect() {
    final focusedBinding = _keyboardController.focusedBinding;
    if (focusedBinding != null) {
      _keyboardController.tapBinding(focusedBinding);
    }
  }

  @override
  Widget build(BuildContext context) {
    final baseTheme = thinkpadTheme(Theme.of(context).colorScheme.primary);
    // The focused key is drawn with the board's own colors — its
    // pressed-key fill and its red accent — not a one-off orange.
    final theme = baseTheme.copyWith(
      focus: KeyboardFocusTheme(
        keyColor: baseTheme.keyPressedColor,
        highlightColor: baseTheme.keyPressedColor,
        border: BorderSide(
          color: baseTheme.primaryKeyColor ?? _accent,
          width: 2,
        ),
        scale: 1.05,
      ),
    );

    return ColoredBox(
      color: _pageBackground,
      child: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'D-pad',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: _clear,
                        style: TextButton.styleFrom(foregroundColor: _onBoard),
                        child: const Text('Clear'),
                      ),
                    ],
                  ),
                  const Text(
                    'A remote-control keyboard: the arrows move the highlighted key, OK presses it.',
                    style: TextStyle(color: _muted, fontSize: 14),
                  ),
                  const SizedBox(height: 12),
                  _buildTVInput(),
                  const SizedBox(height: 12),
                  _statusChips(),
                  const SizedBox(height: 16),
                  _buildSimulatedDPad(),
                  const SizedBox(height: 16),
                  const Text(
                    'EVENTS',
                    style: TextStyle(color: _muted, fontSize: 12),
                  ),
                  const SizedBox(height: 6),
                  _eventsBox(),
                ],
              ),
            ),
          ),
          LayeredKeyboard(
            controller: _keyboardController,
            behavior: const KeyboardBehavior(enableFocusNavigation: true),
            theme: theme,
          ),
        ],
      ),
    );
  }

  Widget _statusChips() {
    return Wrap(
      spacing: 8,
      runSpacing: 6,
      children: [
        ListenableBuilder(
          listenable: _keyboardController,
          builder: (context, _) {
            final label = _keyboardController.focusedBinding?.label;
            return _chip(
              'Key: ${label == null || label.isEmpty ? '—' : label}',
            );
          },
        ),
        _chip('Cursor: $_cursorPosition'),
        _chip('Pressed: $_pressCount'),
      ],
    );
  }

  Widget _chip(String label) {
    return Chip(
      visualDensity: VisualDensity.compact,
      backgroundColor: _panelBackground,
      side: const BorderSide(color: _borderColor),
      label: Text(label, style: const TextStyle(color: _onBoard)),
    );
  }

  Widget _buildTVInput() {
    final before = _text.substring(0, _cursorPosition);
    final after = _cursorPosition < _text.length
        ? _text.substring(_cursorPosition)
        : '';

    return Focus(
      // Focus starts on the TV, so the first arrow press already has
      // somewhere to move from: down into the keyboard's top row.
      autofocus: true,
      child: Builder(
        builder: (context) {
          final isFocused = Focus.of(context).hasFocus;
          return Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: _panelBackground,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: isFocused ? _accent : _borderColor,
                width: 2,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'ON THE TV',
                  style: TextStyle(color: _muted, fontSize: 11),
                ),
                const SizedBox(height: 8),
                RichText(
                  text: TextSpan(
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontFamily: 'monospace',
                    ),
                    children: [
                      TextSpan(text: before),
                      const WidgetSpan(
                        child: _BlinkingCursor(color: _accent),
                        alignment: PlaceholderAlignment.middle,
                      ),
                      if (after.isEmpty && before.isEmpty)
                        const TextSpan(
                          text: 'Nothing typed yet',
                          style: TextStyle(color: _muted, fontSize: 16),
                        )
                      else
                        TextSpan(text: after),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildSimulatedDPad() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('REMOTE', style: TextStyle(color: _muted, fontSize: 12)),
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
                    backgroundColor: _accent,
                    foregroundColor: Colors.white,
                    shape: const CircleBorder(),
                    padding: const EdgeInsets.all(20),
                    elevation: 0,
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
      ),
    );
  }

  Widget _dpadButton(IconData icon, TraversalDirection direction) {
    return ExcludeFocus(
      child: IconButton(
        onPressed: () {
          FocusManager.instance.primaryFocus?.focusInDirection(direction);
        },
        icon: Icon(icon, color: _onBoard, size: 24),
        style: IconButton.styleFrom(
          backgroundColor: _buttonBackground,
          padding: const EdgeInsets.all(14),
          side: const BorderSide(color: _borderColor),
        ),
      ),
    );
  }

  Widget _eventsBox() {
    return Container(
      height: 118,
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFF0B0C0E),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _borderColor),
      ),
      child: ListView.builder(
        itemCount: _events.length,
        itemBuilder: (context, index) => Text(
          _events[index],
          style: const TextStyle(
            color: _onBoard,
            fontSize: 12,
            fontFamily: 'monospace',
          ),
        ),
      ),
    );
  }
}

class _BlinkingCursor extends StatefulWidget {
  const _BlinkingCursor({required this.color});

  final Color color;

  @override
  State<_BlinkingCursor> createState() => _BlinkingCursorState();
}

class _BlinkingCursorState extends State<_BlinkingCursor>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;
  bool _mediaChecked = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_mediaChecked) return;
    _mediaChecked = true;
    if (!MediaQuery.disableAnimationsOf(context)) {
      _controller = AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 500),
      )..repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bar = Container(width: 2.5, height: 28, color: widget.color);
    final controller = _controller;
    if (controller == null) return bar;
    return FadeTransition(opacity: controller, child: bar);
  }
}
