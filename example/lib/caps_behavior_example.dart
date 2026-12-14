import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:material_ui/material_ui.dart';

import 'extensions/caps_behavior.dart';

/// The keymap of the caps behaviour page: one letter key with the
/// behaviour, and plain keys around it to type with.
final capsBehaviorKeymap = Keymap(
  name: 'caps-behavior',
  defaultLayerName: 'default',
  layers: [
    KeyboardLayer.rows('default', [
      [
        KeyBinding.behavior(
          const CapsLetterBehavior(letter: 'a', alternate: 'á'),
          label: 'a',
        ),
        KeyBinding.character('b'),
        KeyBinding.character('c'),
      ],
      [KeyBinding.space(), KeyBinding.backspace()],
    ]),
  ],
);

/// A page with a host-made key behaviour.
///
/// Tap `a` to type it, hold it to type `á`, and double-tap it to turn Caps
/// Lock on.
class CapsBehaviorExample extends StatefulWidget {
  /// Creates the caps behaviour page.
  const CapsBehaviorExample({super.key});

  @override
  State<CapsBehaviorExample> createState() => _CapsBehaviorExampleState();
}

class _CapsBehaviorExampleState extends State<CapsBehaviorExample> {
  late final LayeredKeyboardController _controller = LayeredKeyboardController(
    keymap: capsBehaviorKeymap,
    onKeyEvent: _onKeyEvent,
  );
  final TextEditingController _text = TextEditingController();
  String _lastKey = 'none yet';
  bool _capsLock = false;

  void _onKeyEvent(LayeredKeyboardEvent event) {
    if (!mounted || event.type != LayeredKeyboardEventType.keyTap) return;
    setState(() {
      _lastKey = '${event.effectiveAction.runtimeType}';
      _capsLock = _controller.isCapsLockShown;
    });
  }

  @override
  void initState() {
    super.initState();
    _controller.attachTarget(TextEditingControllerTarget(_text));
    _text.addListener(_onTextChanged);
  }

  void _onTextChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _text.removeListener(_onTextChanged);
    _text.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final theme = Theme.of(context).brightness == Brightness.dark
        ? KeyboardTheme.materialDark
        : KeyboardTheme.materialLight;
    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Caps behaviour (your own key behaviour)',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                Text(
                  'Tap a to type it — it waits for a second tap. Hold a to '
                  'type á. Double-tap a for Caps Lock.',
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: scheme.onSurfaceVariant),
                ),
                const SizedBox(height: 16),
                TextField(
                  key: const Key('caps-field'),
                  controller: _text,
                  decoration: const InputDecoration(
                    border: OutlineInputBorder(),
                    hintText: 'Type with the keyboard below',
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _Readout(
                      label: 'Caps Lock',
                      value: _capsLock ? 'on' : 'off',
                      valueKey: const Key('caps-lock'),
                    ),
                    _Readout(
                      label: 'Last key',
                      value: _lastKey,
                      valueKey: const Key('caps-last'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        LayeredKeyboard(
          controller: _controller,
          theme: theme,
          sizing: const KeyboardSizing.stretched(bodyUnits: 2),
        ),
      ],
    );
  }
}

/// One live readout, as a pill.
class _Readout extends StatelessWidget {
  const _Readout({
    required this.label,
    required this.value,
    required this.valueKey,
  });

  final String label;
  final String value;
  final Key valueKey;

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
