import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard_kle/flutter_layered_keyboard_kle.dart';
import 'package:material_ui/material_ui.dart';

import 'ergo_example.dart';
import 'kle_import_example.dart';
import 'lock_lights.dart';
import 'physical_board.dart';

/// One board the virtual keyboard can show, with its keymap.
class VirtualBoardOption {
  /// Creates an option named [name].
  const VirtualBoardOption({required this.name, required this.keymap});

  /// The name on the switch, as in "KLE 60%".
  final String name;

  /// The board's typing keymap: a base layer and a held fn layer.
  final Keymap keymap;
}

/// The boards the page switches between.
final List<VirtualBoardOption> virtualBoardOptions = [
  VirtualBoardOption(name: 'KLE 60%', keymap: buildKleTypingKeymap()),
  VirtualBoardOption(name: 'Ergogen 36', keymap: buildErgoTypingKeymap()),
];

/// The name of the held layer.
const virtualKeyboardFnLayer = 'fn';

/// The digits the fn layer types over the top letter row.
const _fnDigits = {
  'q': '1',
  'w': '2',
  'e': '3',
  'r': '4',
  't': '5',
  'y': '6',
  'u': '7',
  'i': '8',
  'o': '9',
  'p': '0',
  'a': '-',
  's': '=',
  'd': '[',
  'f': ']',
  'g': ';',
  'h': "'",
};

/// A typing keymap over the KLE 60% board.
///
/// The import binds the legends; this turns Ctrl, Alt, Win and Menu into a
/// real modifier row with a held fn key, and adds the fn layer: digits over
/// the letters and the lock keys on J, K and L.
Keymap buildKleTypingKeymap() {
  final kle = KleDocument.parse(kleAnsi60Source).resolve();
  final mapping = kle.inferPhysicalKeys();
  final base = <String, KeyBinding>{
    for (final entry in kle.toLayer('base', layoutId: 'kle').bindings.entries)
      entry.key: _kleTypingBinding(entry.value),
  };
  return Keymap(
    name: 'KLE 60%',
    layouts: [kle.toLayout(id: 'kle', physicalKeys: mapping.keys)],
    layers: [
      KeyboardLayer(name: 'base', layoutId: 'kle', bindings: base),
      _fnLayer('kle', base),
    ],
  );
}

/// The KLE import's binding, with the keys a typing board needs.
KeyBinding _kleTypingBinding(KeyBinding binding) {
  return switch (binding.label?.toLowerCase()) {
    'ctrl' => KeyBinding.modifier(
      ModifierType.ctrl,
      label: 'Ctrl',
      role: KeyRole.modifier,
    ),
    'alt' => KeyBinding.modifier(
      ModifierType.alt,
      label: 'Alt',
      role: KeyRole.modifier,
    ),
    'win' => KeyBinding.modifier(
      ModifierType.meta,
      label: 'Win',
      role: KeyRole.modifier,
    ),
    'menu' => KeyBinding.layerMomentary(
      virtualKeyboardFnLayer,
      label: 'Fn',
      role: KeyRole.layer,
    ),
    _ => binding,
  };
}

/// A typing keymap over the Ergogen split.
///
/// The import binds a QWERTY split; this puts Shift and Fn on the thumbs,
/// Enter and Backspace beside them, and Ctrl, Alt and Meta on the left
/// pinky column. The fn layer is the import's own digits and lock keys.
Keymap buildErgoTypingKeymap() {
  final imported = importErgogen(ergoSplit36Source);
  final layout = imported.keymap.layouts.single;
  final base = <String, KeyBinding>{
    ...imported.keymap.defaultLayer.bindings,
    'thumbfan_near_thumb': const KeyBinding.space(),
    'thumbfan_home_thumb': const KeyBinding.enter(role: KeyRole.action),
    'thumbfan_far_thumb': const KeyBinding.shift(
      label: 'Shift',
      role: KeyRole.modifier,
    ),
    'mirror_thumbfan_near_thumb': const KeyBinding.enter(role: KeyRole.action),
    'mirror_thumbfan_home_thumb': const KeyBinding.backspace(),
    'mirror_thumbfan_far_thumb': KeyBinding.layerMomentary(
      virtualKeyboardFnLayer,
      label: 'Fn',
      role: KeyRole.layer,
    ),
    'matrix_pinky_top': KeyBinding.modifier(
      ModifierType.ctrl,
      label: 'Ctrl',
      role: KeyRole.modifier,
    ),
    'matrix_pinky_home': KeyBinding.modifier(
      ModifierType.alt,
      label: 'Alt',
      role: KeyRole.modifier,
    ),
    'matrix_pinky_bottom': KeyBinding.modifier(
      ModifierType.meta,
      label: 'Win',
      role: KeyRole.modifier,
    ),
  };
  return Keymap(
    name: 'Ergogen 36',
    layouts: [layout],
    layers: [
      KeyboardLayer(name: 'base', layoutId: layout.id, bindings: base),
      _fnLayer(layout.id, base),
    ],
  );
}

/// The held layer over [base]: transparent everywhere, with digits over the
/// letters and the three lock keys on J, K and L.
KeyboardLayer _fnLayer(String layoutId, Map<String, KeyBinding> base) {
  final bindings = <String, KeyBinding>{
    for (final slot in base.keys) slot: const KeyBinding.transparent(),
  };
  for (final entry in base.entries) {
    final action = entry.value.action;
    if (action is CharacterAction) {
      final digit = _fnDigits[action.character.toLowerCase()];
      if (digit != null) {
        bindings[entry.key] = KeyBinding.character(digit, label: digit);
      }
    }
  }
  void bind(String label, KeyBinding binding) {
    for (final entry in base.entries) {
      if (entry.value.label?.toLowerCase() == label) {
        bindings[entry.key] = binding;
        return;
      }
    }
  }

  bind('j', KeyBinding(action: KeyboardAction.custom('numLock'), label: 'Num'));
  bind(
    'k',
    KeyBinding(action: KeyboardAction.custom('scrollLock'), label: 'Scr'),
  );
  bind('l', KeyBinding(action: KeyboardAction.capsLock(), label: 'Caps'));
  return KeyboardLayer(
    name: virtualKeyboardFnLayer,
    layoutId: layoutId,
    bindings: bindings,
  );
}

/// A virtual keyboard typing into a text field: the same board from a KLE
/// layout and from an Ergogen layout, switched with a button.
///
/// It is a real keyboard, not a picture: Shift, Backspace, Enter,
/// Ctrl/Alt/Meta, Caps Lock and the held Fn layer all work on the text
/// field, which is edited through `attachTarget` and a
/// `TextEditingControllerTarget` like the other typing examples. The lock
/// lights show the board's own state, not the system keyboard's.
class VirtualKeyboardExample extends StatefulWidget {
  /// Creates the virtual keyboard page.
  const VirtualKeyboardExample({super.key});

  @override
  State<VirtualKeyboardExample> createState() => _VirtualKeyboardExampleState();
}

class _VirtualKeyboardExampleState extends State<VirtualKeyboardExample> {
  int _boardIndex = 0;
  bool _isSculpted = true;

  final TextEditingController _text = TextEditingController();
  final FocusNode _focus = FocusNode(debugLabel: 'Virtual keyboard field');
  final InputComposer _composer = InputComposer();
  late final TextEditingControllerTarget _target = TextEditingControllerTarget(
    _text,
    focusNode: _focus,
  );
  late final LayeredKeyboardController _controller = LayeredKeyboardController(
    keymap: virtualBoardOptions.first.keymap,
    onKeyEvent: _onKeyEvent,
  );
  late KeyboardTextAttachment _attachment;

  /// What the last key event was, for the line under the field.
  final ValueNotifier<String> _lastEvent = ValueNotifier(
    'Tap a key on the board',
  );

  /// The board's own Num and Scroll Lock state; Caps is the controller's.
  final ValueNotifier<({bool num, bool scroll})> _locks = ValueNotifier((
    num: false,
    scroll: false,
  ));

  @override
  void initState() {
    super.initState();
    _attachment = _controller.attachTarget(_target, composer: _composer);
  }

  @override
  void dispose() {
    _attachment.detach();
    _controller.dispose();
    _composer.dispose();
    _target.dispose();
    _focus.dispose();
    _text.dispose();
    _lastEvent.dispose();
    _locks.dispose();
    super.dispose();
  }

  void _onKeyEvent(LayeredKeyboardEvent event) {
    if (event.type != LayeredKeyboardEventType.keyTap &&
        event.type != LayeredKeyboardEventType.keyRepeat) {
      return;
    }
    final locks = _locks.value;
    switch (event.effectiveAction) {
      case NamedCustomAction(id: 'numLock'):
        _locks.value = (num: !locks.num, scroll: locks.scroll);
      case NamedCustomAction(id: 'scrollLock'):
        _locks.value = (num: locks.num, scroll: !locks.scroll);
      default:
        break;
    }
    final modifiers = event.modifiers.map((modifier) => modifier.name).toList()
      ..sort();
    _lastEvent.value =
        '${event.type.name} · layer ${event.layerName} · '
        '${event.effectiveAction.runtimeType}'
        '${modifiers.isEmpty ? '' : ' · ${modifiers.join(' + ')}'}';
  }

  void _useBoard(int index) {
    if (index == _boardIndex) return;
    setState(() {
      _boardIndex = index;
      _controller.keymap = virtualBoardOptions[index].keymap;
    });
    _lastEvent.value = 'Switched to ${virtualBoardOptions[index].name}';
  }

  /// The physical board's theme, with the page's colour around the case:
  /// the case is the board's edge, so no surface shows beside it.
  KeyboardTheme _boardTheme(BuildContext context) {
    final theme = physicalBoardTheme(
      context,
      keycap: _isSculpted ? const SculptedKeycap() : const FlatKeycap(),
    );
    final page = Theme.of(context).scaffoldBackgroundColor;
    return theme.copyWith(
      board: theme.board.copyWith(
        backgroundColor: page,
        outerBackgroundColor: page,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final board = virtualBoardOptions[_boardIndex];
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('A real virtual keyboard', style: theme.textTheme.titleLarge),
        const SizedBox(height: 4),
        Text(
          'Type into the field with the board below. It is built from a KLE '
          'layout, or from an Ergogen placement, with the same wiring: '
          'Shift, Backspace, Enter, the modifiers, Caps Lock and a held Fn '
          'layer all reach the text.',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 12,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            SegmentedButton<int>(
              showSelectedIcon: false,
              segments: [
                for (var i = 0; i < virtualBoardOptions.length; i++)
                  ButtonSegment(
                    value: i,
                    label: Text(virtualBoardOptions[i].name),
                  ),
              ],
              selected: {_boardIndex},
              onSelectionChanged: (selection) => _useBoard(selection.single),
            ),
            KeycapStyleSwitch(
              isSculpted: _isSculpted,
              onChanged: (value) => setState(() => _isSculpted = value),
            ),
          ],
        ),
        const SizedBox(height: 12),
        TextField(
          key: const Key('virtual-keyboard-field'),
          controller: _text,
          focusNode: _focus,
          autofocus: true,
          onTapOutside: (_) {},
          keyboardType: TextInputType.none,
          showCursor: true,
          minLines: 3,
          maxLines: 6,
          decoration: InputDecoration(
            labelText: 'Type here',
            hintText:
                'Shift, Backspace, Enter, Ctrl and Fn all work on this '
                'field.',
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 16,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            ValueListenableBuilder<String>(
              valueListenable: _lastEvent,
              builder: (context, value, _) => Text(
                value,
                key: const Key('virtual-keyboard-event'),
                style: theme.textTheme.bodySmall,
              ),
            ),
            ListenableBuilder(
              listenable: _controller,
              builder: (context, _) => Text(
                'Layer ${_controller.currentLayerName}',
                key: const Key('virtual-keyboard-layer'),
                style: theme.textTheme.bodySmall,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        ListenableBuilder(
          listenable: _controller,
          builder: (context, _) =>
              ValueListenableBuilder<({bool num, bool scroll})>(
                valueListenable: _locks,
                builder: (context, locks, _) => LockLights(
                  isCapsLock: _controller.isCapsLocked,
                  isNumLock: locks.num,
                  isScrollLock: locks.scroll,
                  note:
                      'The board’s own state: its Caps Lock key, and '
                      'Fn+J, Fn+K and Fn+L for Num, Scroll and Caps.',
                ),
              ),
        ),
        const SizedBox(height: 8),
        SectionHeading(
          'Board · ${board.name}',
          trailing: Text(
            'Hold Fn for digits and the lock keys',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        LayeredKeyboard(
          controller: _controller,
          theme: _boardTheme(context),
          sizing: const KeyboardSizing.units(maxUnitSize: 52),
        ),
      ],
    );
  }
}
