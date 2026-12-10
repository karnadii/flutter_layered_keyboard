import 'package:flutter/services.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:material_ui/material_ui.dart';

/// Typing into this app, on the emulated keyboard's host, or on both.
///
/// No computer is connected: the page plays the host and turns the key presses
/// it would receive back into text.
class HostTypingExample extends StatefulWidget {
  /// Creates the host typing page.
  const HostTypingExample({super.key});

  @override
  State<HostTypingExample> createState() => _HostTypingExampleState();
}

class _HostTypingExampleState extends State<HostTypingExample> {
  final _devices = EmulatedDevices(
    keyboard: const EmulatedKeyboardConfig(hostLayout: HostKeyboardLayout.us),
  );
  late final _host = SimulatedHost(_devices);
  final _text = TextEditingController();
  final _handler = TextInputHandler();
  late final _controller = LayeredKeyboardController(
    keymap: UsEnKeymap.withoutEmojiKey,
    devices: _devices,
    output: KeyboardOutput.both,
    onKeyEvent: _handleKeyEvent,
  );

  void _handleKeyEvent(LayeredKeyboardEvent event) {
    // In device output the keys are the other computer's.
    if (_controller.output == KeyboardOutput.emulatedDevices) return;
    _handler.applyEventToController(_text, event);
  }

  void _setOutput(KeyboardOutput output) =>
      setState(() => _controller.output = output);

  void _clear() {
    _text.clear();
    _host.clear();
  }

  @override
  void dispose() {
    _controller.dispose();
    _host.dispose();
    _devices.dispose();
    _handler.dispose();
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 12,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Type into',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    TextButton(onPressed: _clear, child: const Text('Clear')),
                  ],
                ),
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
                  onSelectionChanged: (selection) =>
                      _setOutput(selection.single),
                ),
                TextField(
                  key: const Key('app-text'),
                  controller: _text,
                  keyboardType: TextInputType.none,
                  maxLines: null,
                  decoration: const InputDecoration(
                    border: OutlineInputBorder(),
                    labelText: 'This app',
                  ),
                ),
                ListenableBuilder(
                  listenable: _host,
                  builder: (context, _) => InputDecorator(
                    decoration: InputDecoration(
                      border: const OutlineInputBorder(),
                      labelText: 'A PC with a US layout would show',
                      helperText: _host.isCapsLocked ? 'Caps Lock is on' : ' ',
                    ),
                    child: Text(_host.text, key: const Key('host-text')),
                  ),
                ),
              ],
            ),
          ),
        ),
        LayeredKeyboard(
          controller: _controller,
          theme: brightness == Brightness.dark
              ? KeyboardThemes.gboardDark
              : KeyboardThemes.gboardLight,
        ),
      ],
    );
  }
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
  static final Map<HostKeyStroke, String> _characters = {
    for (final character in [
      '\n',
      for (var code = 0x20; code < 0x7F; code++) String.fromCharCode(code),
    ])
      HostKeyboardLayout.us.strokeFor(character)!: character,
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
        _devices.keyboard.setHostLeds(KeyboardLeds(isCapsLock: _isCapsLocked));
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
        _characters[HostKeyStroke(key, isShifted: isShifted)] ?? '';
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
