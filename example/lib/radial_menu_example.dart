import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:material_ui/material_ui.dart';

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

/// Editing actions in a radial menu, between the letters or as a key.
class RadialMenuExample extends StatefulWidget {
  /// Creates the radial menu page.
  const RadialMenuExample({super.key});

  @override
  State<RadialMenuExample> createState() => _RadialMenuExampleState();
}

class _RadialMenuExampleState extends State<RadialMenuExample> {
  static const _menuId = 'edit';

  static const _sensor = RadialMenuSensor(
    icon: Icons.auto_fix_high,
    semanticLabel: 'Edit actions',
  );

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
  final _undo = UndoHistoryController();
  final _handler = TextInputHandler();
  late final LayeredKeyboardController _controller = LayeredKeyboardController(
    keymap: _keymapFor(_place),
    onKeyEvent: (event) => _handler.applyAndCapitalize(
      _text,
      _controller,
      event,
      undoController: _undo,
    ),
  );

  RadialMenuPlace _place = RadialMenuPlace.corner;

  static KeyboardKeymap _keymapFor(RadialMenuPlace place) => switch (place) {
    RadialMenuPlace.corner => _between(const ['g', 'h', 'v', 'b']),
    RadialMenuPlace.edge => _between(const ['g', 'v']),
    RadialMenuPlace.key => _asKey(),
  };

  static KeyboardKeymap _between(List<String> letters) =>
      UsEnKeymap.defaultKeymap.withFloatingRegion(
        FloatingRegion(
          _menuId,
          between: [for (final letter in letters) KeyId(letter)],
          size: 0.8,
        ),
        _sensor,
        binding: _binding,
      );

  /// The letters with the menu in place of the emoji key.
  static KeyboardKeymap _asKey() => UsEnKeymap.defaultKeymap.copyWith(
    name: 'English (US), menu key',
    sensors: const {_menuId: _sensor},
    layers: {
      ...UsEnKeymap.defaultKeymap.layers,
      'default': KeyboardLayer.rows(
        'default',
        [
          for (final row in UsEnKeymap.defaultRows)
            [
              for (final item in row)
                if (item case KeyBinding(action: OpenPanelAction()))
                  const RowRegion(_menuId)
                else
                  item,
            ],
        ],
        sensorBindings: const {_menuId: _binding},
      ),
    },
  );

  void _setPlace(RadialMenuPlace place) {
    setState(() => _place = place);
    _controller.keymap = _keymapFor(place);
  }

  @override
  void dispose() {
    _controller.dispose();
    _handler.dispose();
    _text.dispose();
    _undo.dispose();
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
                Text(
                  'Radial menu',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                SegmentedButton<RadialMenuPlace>(
                  segments: [
                    for (final place in RadialMenuPlace.values)
                      ButtonSegment(value: place, label: Text(place.label)),
                  ],
                  selected: {_place},
                  onSelectionChanged: (selection) =>
                      _setPlace(selection.single),
                ),
                TextField(
                  key: const Key('radial-menu-text'),
                  controller: _text,
                  undoController: _undo,
                  keyboardType: TextInputType.none,
                  minLines: 2,
                  maxLines: 4,
                  decoration: const InputDecoration(
                    border: OutlineInputBorder(),
                  ),
                ),
                Text(
                  'Flick toward an action, or hold and slide to it. Lifting in '
                  'the middle does nothing.',
                  style: Theme.of(context).textTheme.bodySmall,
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
