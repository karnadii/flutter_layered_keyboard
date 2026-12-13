import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:material_ui/material_ui.dart';

import 'keypad_text_keymap.dart';
import 'thinkpad_theme.dart';

/// A Nokia-style phone keypad, as it would look with a touch screen.
///
/// The message sits on a little phone screen with a status bar and the
/// three softkey labels of a Series 40 phone: Options cycles the input
/// mode (abc, 123, symbols), Select settles the letter being cycled —
/// as the Navi key's right press did — and Clear deletes, or clears
/// the line when held. The pad itself is twelve big keys: press a key
/// again to cycle its letters, ending in its digit, and hold it to type
/// the digit at once.
class PhoneKeypadExample extends StatefulWidget {
  /// Creates the phone keypad page.
  const PhoneKeypadExample({super.key});

  @override
  State<PhoneKeypadExample> createState() => _PhoneKeypadExampleState();
}

class _PhoneKeypadExampleState extends State<PhoneKeypadExample> {
  final _message = TextEditingController();
  final _focusNode = FocusNode(debugLabel: 'Keypad message field');
  final _composer = InputComposer();
  late final TextEditingControllerTarget _target = TextEditingControllerTarget(
    _message,
    focusNode: _focusNode,
  );
  late final LayeredKeyboardController _controller = LayeredKeyboardController(
    keymap: KeypadTextKeymap.standard,
    onKeyEvent: _onKeyEvent,
  );

  @override
  void initState() {
    super.initState();
    _controller.attachTarget(_target, composer: _composer);
  }

  /// The newest key actions, for the log at the foot of the page.
  final List<String> _actions = [];
  String? _lastAction;

  void _onKeyEvent(LayeredKeyboardEvent event) {
    if (event.type != LayeredKeyboardEventType.keyTap || !mounted) return;
    final name = _actionName(event.effectiveAction);
    setState(() {
      _lastAction = name;
      _actions.insert(0, name);
      if (_actions.length > 16) _actions.removeLast();
    });
  }

  /// A short name for [action], as the log shows it.
  static String _actionName(KeyboardAction action) => switch (action) {
    CharacterAction(character: final value) => 'type "$value"',
    SpaceAction() => 'space',
    BackspaceAction() => 'backspace',
    EnterAction() => 'enter',
    ShiftAction() => 'shift',
    ArrowRightAction() => 'right',
    LayerToAction(:final layerName) => 'mode $layerName',
    _ => action.runtimeType.toString().replaceAll('Action', '').toLowerCase(),
  };

  /// Types a synthetic tap of [action] into the message, as the
  /// softkeys do: Select settles the letter, Clear deletes.
  void _typeAction(KeyboardAction action) {
    _composer.applyEventToTarget(
      _target,
      LayeredKeyboardEvent(
        type: LayeredKeyboardEventType.keyTap,
        binding: KeyBinding(action: action),
        layerName: _controller.activeLayerNames.last,
      ),
    );
  }

  /// The Options softkey: abc, then 123, then symbols, then back.
  void _cycleMode() {
    final mode = switch (_controller.activeLayerNames.last) {
      'digits' => 'symbols',
      'symbols' => 'default',
      _ => 'digits',
    };
    _controller.resetLayers();
    if (mode != 'default') _controller.toggleLayer(mode);
  }

  String get _modeLabel => switch (_controller.activeLayerNames.last) {
    'digits' => '123',
    'symbols' => '*',
    _ => 'abc',
  };

  @override
  void dispose() {
    _controller.dispose();
    _target.dispose();
    _composer.dispose();
    _message.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final theme = thinkpadTheme(colorScheme.primary);

    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Phone keypad',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 12),
                // The phone screen: status bar, editor, softkey labels.
                Container(
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: const Color(0xFF0D1117),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                        child: Row(
                          children: [
                            for (final height in const [4.0, 7.0, 10.0, 13.0])
                              Container(
                                width: 3,
                                height: height,
                                margin: const EdgeInsets.only(right: 2),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.8),
                                  borderRadius: BorderRadius.circular(1),
                                ),
                              ),
                            const Spacer(),
                            ListenableBuilder(
                              listenable: _controller,
                              builder: (context, _) => Text(
                                _modeLabel,
                                key: const Key('keypad-mode'),
                                style: const TextStyle(
                                  color: Color(0xFF9AA0A6),
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Container(
                              width: 22,
                              height: 11,
                              padding: const EdgeInsets.all(1.5),
                              decoration: BoxDecoration(
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.8),
                                ),
                                borderRadius: BorderRadius.circular(3),
                              ),
                              child: Container(
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.8),
                                  borderRadius: BorderRadius.circular(1),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      TextField(
                        key: const Key('app-text'),
                        controller: _message,
                        focusNode: _focusNode,
                        autofocus: true,
                        keyboardType: TextInputType.none,
                        textCapitalization: TextCapitalization.sentences,
                        minLines: 2,
                        maxLines: 4,
                        cursorColor: const Color(0xFFC1272D),
                        style: const TextStyle(color: Color(0xFFC9CDD4)),
                        decoration: const InputDecoration(
                          hintText: 'Message',
                          hintStyle: TextStyle(color: Color(0xFF9AA0A6)),
                          border: InputBorder.none,
                          contentPadding: EdgeInsets.fromLTRB(16, 8, 16, 12),
                        ),
                      ),
                      Container(
                        decoration: const BoxDecoration(
                          border: Border(
                            top: BorderSide(color: Color(0xFF23262D)),
                          ),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: InkWell(
                                onTap: _cycleMode,
                                child: const Padding(
                                  padding: EdgeInsets.symmetric(vertical: 10),
                                  child: Text(
                                    'Options',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: Color(0xFFC9CDD4),
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            Expanded(
                              child: InkWell(
                                onTap: () =>
                                    _typeAction(KeyboardAction.arrowRight()),
                                child: const Padding(
                                  padding: EdgeInsets.symmetric(vertical: 10),
                                  child: Text(
                                    'Select',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: Color(0xFFC9CDD4),
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            Expanded(
                              child: InkWell(
                                onTap: () =>
                                    _typeAction(KeyboardAction.backspace()),
                                onLongPress: () => setState(_message.clear),
                                child: const Padding(
                                  padding: EdgeInsets.symmetric(vertical: 10),
                                  child: Text(
                                    'Clear',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: Color(0xFFC9CDD4),
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Press a key again to cycle its letters; another key, '
                  'Select, or waiting settles the letter. Hold a key for '
                  'its digit. Options cycles abc, 123 and symbols.',
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: colorScheme.onSurfaceVariant),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ListenableBuilder(
                      listenable: _controller,
                      builder: (context, _) => _StatusChip(
                        'Mode',
                        _modeLabel,
                        valueKey: const Key('keypad-mode-chip'),
                      ),
                    ),
                    ListenableBuilder(
                      listenable: _controller,
                      builder: (context, _) => _StatusChip(
                        'Last action',
                        _lastAction ?? 'none yet',
                        valueKey: const Key('keypad-action'),
                      ),
                    ),
                    ValueListenableBuilder<TextEditingValue>(
                      valueListenable: _message,
                      builder: (context, value, _) =>
                          _StatusChip('Message', '${value.text.length} chars'),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text('Actions', style: Theme.of(context).textTheme.titleSmall),
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  height: 132,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: _actions.isEmpty
                      ? Text(
                          'No keys yet — tap the pad.',
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: colorScheme.onSurfaceVariant),
                        )
                      : ListView(
                          children: [
                            for (final action in _actions)
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 1,
                                ),
                                child: Text(
                                  action,
                                  style: const TextStyle(
                                    fontFamily: 'monospace',
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                          ],
                        ),
                ),
              ],
            ),
          ),
        ),
        LayeredKeyboard(controller: _controller, theme: theme),
      ],
    );
  }
}

/// One live status value, as a pill.
class _StatusChip extends StatelessWidget {
  const _StatusChip(this.label, this.value, {this.valueKey});

  final String label;
  final String value;
  final Key? valueKey;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(999),
      border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '$label ',
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
        Text(
          value,
          key: valueKey,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ],
    ),
  );
}
