import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:material_ui/material_ui.dart';

import 'thinkpad_theme.dart';

/// Where the page puts the radial menu.
enum RadialMenuPlace {
  /// On the corner that G, H, V and B share.
  corner('G H V B'),

  /// On the edge between G and V.
  edge('G V'),

  /// In the bottom row, with the size of the keys beside it.
  key('Own key');

  const RadialMenuPlace(this.label);

  /// The name of the place on its button.
  final String label;
}

/// Editing actions in a radial menu, between the letters or as a key,
/// over an editable text field that shows what each action does.
class RadialMenuExample extends StatefulWidget {
  /// Creates the radial menu page.
  const RadialMenuExample({super.key});

  @override
  State<RadialMenuExample> createState() => _RadialMenuExampleState();
}

class _RadialMenuExampleState extends State<RadialMenuExample> {
  static const _menuId = 'edit';

  // No icon: the resting button shows the library's three dots.
  static const _sensor = RadialMenuSensor(semanticLabel: 'Edit actions');

  static const _binding = RadialMenuBinding([
    RadialMenuItem(
      action: KeyboardAction.selectAll(),
      icon: Icons.select_all,
      semanticLabel: 'Select all',
    ),
    RadialMenuItem(
      action: KeyboardAction.undo(),
      icon: Icons.undo,
      semanticLabel: 'Undo',
    ),
    RadialMenuItem(
      action: KeyboardAction.redo(),
      icon: Icons.redo,
      semanticLabel: 'Redo',
    ),
    RadialMenuItem(
      action: KeyboardAction.clear(),
      icon: Icons.clear,
      semanticLabel: 'Clear',
    ),
  ]);

  final _text = TextEditingController(text: 'Flick or hold the menu button');
  final _focusNode = FocusNode(debugLabel: 'Radial menu text field');
  final _undo = UndoHistoryController();
  late final TextEditingControllerTarget _target = TextEditingControllerTarget(
    _text,
    focusNode: _focusNode,
    undoController: _undo,
  );
  late final LayeredKeyboardController _controller = LayeredKeyboardController(
    keymap: _keymapFor(_place, _menuSize),
    onKeyEvent: _onKeyEvent,
  );

  @override
  void initState() {
    super.initState();
    _controller.attachTarget(_target);
  }

  // The edge between G and V: symmetric between the two rows.
  RadialMenuPlace _place = RadialMenuPlace.edge;
  double _menuSize = _defaultMenuSize;

  /// The newest key actions, for the log at the foot of the page.
  final List<String> _actions = [];
  String? _lastAction;

  static KeyboardKeymap _keymapFor(RadialMenuPlace place, double size) =>
      switch (place) {
        RadialMenuPlace.corner => _between(const ['g', 'h', 'v', 'b'], size),
        RadialMenuPlace.edge => _between(const ['g', 'v'], size),
        RadialMenuPlace.key => _asKey(),
      };

  static KeyboardKeymap _between(List<String> letters, double size) =>
      UsEnKeymap.standard.withFloatingRegion(
        FloatingRegion(
          _menuId,
          between: [for (final letter in letters) letter],
          size: size,
        ),
        _sensor,
        binding: _binding,
      );

  /// The letters with the menu as its own key beside the spacebar,
  /// where the emoji key sits in the full layout.
  static KeyboardKeymap _asKey() => UsEnKeymap.standard.copyWith(
    name: 'English (US), menu key',
    sensors: const {_menuId: _sensor},
    layers: [
      KeyboardLayer.rows(
        'default',
        [
          for (final row in UsEnKeymap.defaultRows)
            if (identical(row, UsEnKeymap.defaultRows[3]))
              [
                for (final item in row)
                  if (item is RowSpan &&
                      item.binding.action is SpaceAction) ...[
                    const RowRegion(_menuId),
                    RowSpan(KeyBinding.space(), 4),
                  ] else
                    item,
              ]
            else
              row,
        ],
        sensorBindings: const {_menuId: _binding},
      ),
      for (final layer in UsEnKeymap.standard.layers)
        if (layer.name != 'default') layer,
    ],
  );

  void _configure({RadialMenuPlace? place, double? menuSize}) {
    setState(() {
      _place = place ?? _place;
      _menuSize = menuSize ?? _menuSize;
    });
    _controller.keymap = _keymapFor(_place, _menuSize);
  }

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
    CharacterAction(:final value) => 'type "$value"',
    SpaceAction() => 'space',
    BackspaceAction() => 'backspace',
    EnterAction() => 'enter',
    ShiftAction() => 'shift',
    SelectAllAction() => 'select all',
    UndoAction() => 'undo',
    RedoAction() => 'redo',
    ClearAction() => 'clear',
    CutAction() => 'cut',
    CopyAction() => 'copy',
    PasteAction() => 'paste',
    _ => action.runtimeType.toString().replaceAll('Action', '').toLowerCase(),
  };

  @override
  void dispose() {
    _controller.dispose();
    _target.dispose();
    _text.dispose();
    _focusNode.dispose();
    _undo.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 12,
              children: [
                Text(
                  'Radial menu',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                TextField(
                  key: const Key('radial-menu-text'),
                  controller: _text,
                  focusNode: _focusNode,
                  undoController: _undo,
                  keyboardType: TextInputType.none,
                  minLines: 3,
                  maxLines: 5,
                  decoration: InputDecoration(
                    hintText: 'Type on the keyboard below',
                    filled: true,
                    fillColor: colorScheme.surfaceContainerHighest,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide.none,
                    ),
                    contentPadding: const EdgeInsets.all(16),
                  ),
                ),
                Text(
                  'Flick toward an action, or hold and slide to it. '
                  'Lifting in the middle does nothing.',
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: colorScheme.onSurfaceVariant),
                ),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _StatusChip(
                      'Placement',
                      _place.label,
                      valueKey: const Key('radial-menu-place'),
                    ),
                    _StatusChip(
                      'Last action',
                      _lastAction ?? 'none yet',
                      valueKey: const Key('radial-menu-action'),
                    ),
                    ValueListenableBuilder<TextEditingValue>(
                      valueListenable: _text,
                      builder: (context, value, _) =>
                          _StatusChip('Text', '${value.text.length} chars'),
                    ),
                  ],
                ),
                Text(
                  'Menu placement',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                SegmentedButton<RadialMenuPlace>(
                  segments: [
                    for (final place in RadialMenuPlace.values)
                      ButtonSegment(value: place, label: Text(place.label)),
                  ],
                  selected: {_place},
                  showSelectedIcon: false,
                  onSelectionChanged: (selection) =>
                      _configure(place: selection.single),
                ),
                // A floating menu takes a size; its own key is full-sized.
                if (_place != RadialMenuPlace.key)
                  Slider(
                    min: _minMenuSize,
                    max: _maxMenuSize,
                    divisions: 8,
                    value: _menuSize,
                    label: 'Size ${_menuSize.toStringAsFixed(2)}',
                    semanticFormatterCallback: (size) =>
                        'Radial menu size ${size.toStringAsFixed(2)}',
                    onChanged: (size) => _configure(menuSize: size),
                  ),
                Text('Actions', style: Theme.of(context).textTheme.titleSmall),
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
                          'No actions yet — flick the menu button.',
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
        LayeredKeyboard(
          controller: _controller,
          theme: thinkpadTheme(colorScheme.primary),
        ),
      ],
    );
  }
}

/// The floating menu's size range and starting point, as a fraction of a
/// key's shorter side.
const _defaultMenuSize = 0.8;
const _minMenuSize = 0.5;
const _maxMenuSize = 0.9;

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
