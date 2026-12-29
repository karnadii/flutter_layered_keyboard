import 'package:flutter/services.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard_devices/flutter_layered_keyboard_devices.dart';
import 'package:material_ui/material_ui.dart';

import 'thinkpad_theme.dart';

/// Typing into this app, on the emulated keyboard's host, or on both.
///
/// No computer is connected: the page plays the host and turns the key
/// presses it would receive back into text, shown on its own little
/// screen under the app's text field.
class HostTypingExample extends StatefulWidget {
  /// Creates the host typing page.
  const HostTypingExample({super.key});

  @override
  State<HostTypingExample> createState() => _HostTypingExampleState();
}

class _HostTypingExampleState extends State<HostTypingExample> {
  final _devices = EmulatedDevices(
    keyboard: const EmulatedKeyboardConfig(
      targetLayout: TargetKeyboardLayout.us,
    ),
  );
  late final _host = SimulatedHost(_devices);
  final _text = TextEditingController();
  final _focusNode = FocusNode(debugLabel: 'App text field');
  final _composer = InputComposer();
  late final TextEditingControllerTarget _target = TextEditingControllerTarget(
    _text,
    focusNode: _focusNode,
  );
  late final _controller = LayeredKeyboardController(
    keymap: UsEnKeymap.standard,
    deviceOutput: _devices.attach(),
    output: KeyboardOutput.both,
    onKeyEvent: _handleKeyEvent,
  );

  /// The newest key events the emulated keyboard sent, for the log.
  final List<String> _events = [];

  @override
  void initState() {
    super.initState();
    _devices.addEventListener(_onDeviceEvent);
  }

  void _onDeviceEvent(EmulatedDeviceEvent event) {
    if (!mounted || event is! EmulatedKeyEvent) return;
    final label = emulatedKeyLabel(event.key)?.label ?? 'key';
    setState(() {
      _events.insert(0, '$label ${event.isPressed ? 'down' : 'up'}');
      if (_events.length > 16) _events.removeLast();
    });
  }

  void _handleKeyEvent(LayeredKeyboardEvent event) {
    // In device output the keys are the other computer's.
    if (_controller.output == KeyboardOutput.emulatedDevices) return;
    _composer.applyEventToTarget(_target, event);
  }

  void _setOutput(KeyboardOutput output) =>
      setState(() => _controller.output = output);

  void _clear() {
    _text.clear();
    _host.clear();
  }

  @override
  void dispose() {
    _devices.removeEventListener(_onDeviceEvent);
    _controller.dispose();
    _host.dispose();
    _devices.dispose();
    _target.dispose();
    _composer.dispose();
    _text.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  String _outputLabel(KeyboardOutput output) => switch (output) {
    KeyboardOutput.textInput => 'This app',
    KeyboardOutput.emulatedDevices => 'PC',
    KeyboardOutput.both => 'Both',
  };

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
                Row(
                  children: [
                    Text(
                      'PC typing',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const Spacer(),
                    TextButton(onPressed: _clear, child: const Text('Clear')),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  key: const Key('app-text'),
                  controller: _text,
                  focusNode: _focusNode,
                  keyboardType: TextInputType.none,
                  maxLines: null,
                  decoration: InputDecoration(
                    labelText: 'This app',
                    floatingLabelBehavior: FloatingLabelBehavior.never,
                    filled: true,
                    fillColor: colorScheme.surfaceContainerHighest,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide.none,
                    ),
                    contentPadding: const EdgeInsets.all(16),
                  ),
                ),
                const SizedBox(height: 12),
                ListenableBuilder(
                  listenable: _host,
                  builder: (context, _) => Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0D1117),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'A PC with a US layout would show',
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: const Color(0xFF9AA0A6)),
                        ),
                        const SizedBox(height: 8),
                        ConstrainedBox(
                          constraints: const BoxConstraints(minHeight: 40),
                          child: Text(
                            _host.text,
                            key: const Key('host-text'),
                            style: const TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 15,
                              color: Color(0xFFC9CDD4),
                            ),
                          ),
                        ),
                        if (_host.isCapsLocked) ...[
                          const SizedBox(height: 8),
                          Text(
                            'Caps Lock is on',
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(color: const Color(0xFFE5534B)),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Keys go to this app, to the simulated PC, or to both — '
                  'compare the two screens. The PC reports its Caps Lock '
                  'light back to the keyboard.',
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: colorScheme.onSurfaceVariant),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _StatusChip(
                      'Output',
                      _outputLabel(_controller.output),
                      valueKey: const Key('pc-output'),
                    ),
                    ListenableBuilder(
                      listenable: _host,
                      builder: (context, _) => _StatusChip(
                        'Caps Lock',
                        _host.isCapsLocked ? 'on' : 'off',
                        valueKey: const Key('pc-caps'),
                      ),
                    ),
                    ValueListenableBuilder<TextEditingValue>(
                      valueListenable: _text,
                      builder: (context, value, _) =>
                          _StatusChip('App', '${value.text.length} chars'),
                    ),
                    ListenableBuilder(
                      listenable: _host,
                      builder: (context, _) =>
                          _StatusChip('PC', '${_host.text.length} chars'),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  'Type into',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: 8),
                SegmentedButton<KeyboardOutput>(
                  segments: const [
                    ButtonSegment(
                      value: KeyboardOutput.textInput,
                      label: Text('This app'),
                    ),
                    ButtonSegment(
                      value: KeyboardOutput.emulatedDevices,
                      label: Text('PC'),
                    ),
                    ButtonSegment(
                      value: KeyboardOutput.both,
                      label: Text('Both'),
                    ),
                  ],
                  selected: {_controller.output},
                  showSelectedIcon: false,
                  onSelectionChanged: (selection) =>
                      _setOutput(selection.single),
                ),
                const SizedBox(height: 16),
                Text('Events', style: Theme.of(context).textTheme.titleSmall),
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  height: 132,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: _events.isEmpty
                      ? Text(
                          'No keys yet — type on the keyboard.',
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: colorScheme.onSurfaceVariant),
                        )
                      : ListView(
                          children: [
                            for (final event in _events)
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 1,
                                ),
                                child: Text(
                                  event,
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

/// A computer with a US layout that receives the keys of emulated devices.
///
/// It understands what typing needs: characters, Shift, Caps Lock, Enter and
/// Backspace.
class SimulatedHost extends ChangeNotifier {
  /// Starts receiving the keys of [devices].
  SimulatedHost(this._devices) {
    _devices.addEventListener(_handleEvent);
  }

  final EmulatedDevices _devices;

  /// The characters of the US layout by the stroke that types them.
  static final Map<TargetKeyStroke, String> _characters = {
    for (final character in [
      '\n',
      for (var code = 0x20; code < 0x7F; code++) String.fromCharCode(code),
    ])
      TargetKeyboardLayout.us.strokesFor(character)!.single: character,
  };

  /// What the computer shows.
  String get text => _text;
  String _text = '';

  /// Whether the computer's Caps Lock is on.
  bool get isCapsLocked => _isCapsLocked;
  bool _isCapsLocked = false;

  /// Empties [text].
  void clear() {
    _text = '';
    notifyListeners();
  }

  void _handleEvent(EmulatedDeviceEvent event) {
    if (event is! EmulatedKeyEvent || !event.isPressed) return;
    switch (event.key) {
      case PhysicalKeyboardKey.capsLock:
        _isCapsLocked = !_isCapsLocked;
        // A computer reports its light back to the keyboard.
        _devices.keyboard.setTargetLeds(
          KeyboardLeds(isCapsLock: _isCapsLocked),
        );
      case PhysicalKeyboardKey.backspace:
        _text = _text.isEmpty ? '' : _text.substring(0, _text.length - 1);
      default:
        _text += _characterOf(event.key);
    }
    notifyListeners();
  }

  String _characterOf(PhysicalKeyboardKey key) {
    final isShifted = _devices.keyboard.state.value.heldKeys.contains(
      PhysicalKeyboardKey.shiftLeft,
    );
    final character =
        _characters[TargetKeyStroke(key, isShifted: isShifted)] ?? '';
    if (!_isCapsLocked) return character;
    final upper = character.toUpperCase();
    return character == upper ? character.toLowerCase() : upper;
  }

  @override
  void dispose() {
    _devices.removeEventListener(_handleEvent);
    super.dispose();
  }
}
