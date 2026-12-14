import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:material_ui/material_ui.dart';

/// The key-groups keymap: a roll D-pad and a chord D-pad side by side over
/// a spacebar and Backspace.
///
/// The left pad is the [KeyGroups.dPad] preset with
/// [KeyGroupTouch.roll]: slide a held touch from one arm to the next and
/// the press follows. The right pad is a partitioned [KeyGroupNode] with
/// [KeyGroupTouch.chord]: aim a touch at a corner between two arms and
/// both neighbours press together. Every arm is an ordinary key typing
/// its letter.
final Keymap keyGroupsKeymap = Keymap(
  name: 'key-groups',
  defaultLayerName: 'default',
  layouts: <KeyboardLayout>[
    KeyboardLayout(
      'groups',
      CanvasNode(
        width: 9,
        height: 4,
        children: <CanvasChild>[
          CanvasChild(
            KeyGroups.dPad(id: 'roll', touch: KeyGroupTouch.roll),
            x: 0,
            y: 0,
            width: 3,
            height: 3,
          ),
          CanvasChild(
            const KeyGroupNode.partitioned(
              id: 'chord',
              sectorIds: <String>[
                'chord.up',
                'chord.right',
                'chord.down',
                'chord.left',
              ],
              touch: KeyGroupTouch.chord,
            ),
            x: 6,
            y: 0,
            width: 3,
            height: 3,
          ),
          const CanvasChild(
            KeySlot('space'),
            x: 3.2,
            y: 3.1,
            width: 2.6,
            height: 0.9,
          ),
          const CanvasChild(
            KeySlot('backspace'),
            x: 6,
            y: 3.1,
            width: 3,
            height: 0.9,
          ),
        ],
      ),
    ),
  ],
  layers: <KeyboardLayer>[
    KeyboardLayer(
      name: 'default',
      layoutId: 'groups',
      bindings: <String, KeyBinding>{
        'roll.up': KeyBinding.character('q', label: 'Q'),
        'roll.right': KeyBinding.character('w', label: 'W'),
        'roll.down': KeyBinding.character('a', label: 'A'),
        'roll.left': KeyBinding.character('s', label: 'S'),
        'chord.up': KeyBinding.character('i', label: 'I'),
        'chord.right': KeyBinding.character('o', label: 'O'),
        'chord.down': KeyBinding.character('k', label: 'K'),
        'chord.left': KeyBinding.character('l', label: 'L'),
        'space': KeyBinding.space(label: '␣'),
        'backspace': const KeyBinding.backspace(),
      },
    ),
  ],
);

/// A page of key groups: roll against chord, with a live event log and a
/// select-mode [KeymapView] whose long press reports the whole group.
class KeyGroupsExample extends StatefulWidget {
  /// Creates the key groups page.
  const KeyGroupsExample({super.key});

  @override
  State<KeyGroupsExample> createState() => _KeyGroupsExampleState();
}

class _KeyGroupsExampleState extends State<KeyGroupsExample> {
  final TextEditingController _text = TextEditingController();
  final FocusNode _focusNode = FocusNode(debugLabel: 'Key groups field');
  final InputComposer _composer = InputComposer();
  final List<String> _log = <String>[];
  String _selectedKey = 'No key selected yet';
  String _selectedGroup = 'No group selected yet';
  late final TextEditingControllerTarget _target = TextEditingControllerTarget(
    _text,
    focusNode: _focusNode,
  );
  late final LayeredKeyboardController _controller = LayeredKeyboardController(
    keymap: keyGroupsKeymap,
    onKeyEvent: _onKeyEvent,
  );

  void _onKeyEvent(LayeredKeyboardEvent event) {
    if (!mounted) return;
    final String label =
        event.binding.label ?? event.effectiveAction.defaultLabel;
    final String line =
        '${event.type.name} · $label · ${event.effectiveAction.defaultLabel}';
    setState(() {
      _log.add(line);
      while (_log.length > 40) {
        _log.removeAt(0);
      }
    });
  }

  void _onKeySelected(KeySelection selection) {
    setState(() {
      _selectedKey =
          'Key ${selection.slotId}'
          '${selection.groupId == null ? '' : ' (group ${selection.groupId})'}';
    });
  }

  void _onGroupSelected(KeyGroupSelection selection) {
    setState(() {
      _selectedGroup =
          'Group ${selection.groupId}: ${selection.memberIds.join(', ')}';
    });
  }

  @override
  void initState() {
    super.initState();
    _controller.attachTarget(_target, composer: _composer);
  }

  @override
  void dispose() {
    _controller.dispose();
    _target.dispose();
    _composer.dispose();
    _text.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  Widget _description(String title, String body) {
    final ThemeData theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(title, style: theme.textTheme.titleSmall),
          const SizedBox(height: 4),
          Text(body, style: theme.textTheme.bodySmall),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final String logText = _log.isEmpty
        ? 'Touch a pad — key events appear here.'
        : _log.sublist(_log.length > 6 ? _log.length - 6 : 0).join('\n');
    return Column(
      children: <Widget>[
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text('Key groups', style: theme.textTheme.titleLarge),
                const SizedBox(height: 12),
                TextField(
                  key: const Key('key-groups-field'),
                  controller: _text,
                  focusNode: _focusNode,
                  autofocus: true,
                  keyboardType: TextInputType.none,
                  decoration: const InputDecoration(
                    labelText: 'Typed by the pads',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  logText,
                  key: const Key('key-groups-log'),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 12),
                _description(
                  'Roll (left pad, Q W A S)',
                  'Press an arm and slide to the next without lifting: '
                      'the first arm releases and the next one presses, '
                      'so a swipe types both letters.',
                ),
                const SizedBox(height: 8),
                _description(
                  'Chord (right pad, I O K L)',
                  'Like roll, and a touch aimed between two neighbours — '
                      'at a diagonal — presses both at once. Try the '
                      'corner between I and O.',
                ),
                const SizedBox(height: 16),
                Text('Select mode', style: theme.textTheme.titleMedium),
                const SizedBox(height: 4),
                Text(
                  'This copy only listens: tap a member to select that '
                  'key, or long-press one to select its whole group.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 8),
                Text(_selectedKey, key: const Key('key-groups-key')),
                const SizedBox(height: 4),
                Text(_selectedGroup, key: const Key('key-groups-group')),
                const SizedBox(height: 12),
                KeymapView(
                  keymap: keyGroupsKeymap,
                  interaction: KeyboardInteraction.select,
                  onKeySelected: _onKeySelected,
                  onGroupSelected: _onGroupSelected,
                ),
                const SizedBox(height: 12),
                OutlinedButton(
                  onPressed: () => setState(() {
                    _text.clear();
                    _log.clear();
                  }),
                  child: const Text('Clear text and log'),
                ),
              ],
            ),
          ),
        ),
        LayeredKeyboard(
          controller: _controller,
          theme: Theme.of(context).brightness == Brightness.dark
              ? KeyboardTheme.materialDark
              : KeyboardTheme.materialLight,
          feedback: KeyboardFeedback.none,
        ),
      ],
    );
  }
}
