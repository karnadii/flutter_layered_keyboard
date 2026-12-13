import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:material_ui/material_ui.dart';

/// The letters, in QWERTY order, on the hexagon tiles.
const _letters = 'qwertyuiopasdfghjklzxcvbnm';

/// A letters keyboard whose keys are hexagons tiling edge to edge.
///
/// [Tessellations.hexagons] fills a canvas with pointy-top hexagon slots;
/// each is a polygon key, so the spacing follows its outline and every
/// shared edge keeps exactly one key spacing. The last two tiles are the
/// spacebar and Backspace.
final Keymap hexagonKeymap = Keymap(
  name: 'hexagons',
  defaultLayerName: 'default',
  layouts: [
    KeyboardLayout(
      'hexagons',
      Tessellations.hexagons(
        rows: 4,
        columns: 7,
        idOf: (row, column) => 'k${row}_$column',
      ),
    ),
  ],
  layers: [
    KeyboardLayer(
      name: 'default',
      layoutId: 'hexagons',
      bindings: {
        for (var i = 0; i < _letters.length; i++)
          'k${i ~/ 7}_${i % 7}': KeyBinding.character(
            _letters[i],
            label: _letters[i].toUpperCase(),
          ),
        'k3_5': KeyBinding.space(label: '␣'),
        'k3_6': KeyBinding.backspace(),
      },
    ),
  ],
);

/// A page typing into its own text field from a hexagon letters keyboard.
class HexagonExample extends StatefulWidget {
  /// Creates the hexagon letters page.
  const HexagonExample({super.key});

  @override
  State<HexagonExample> createState() => _HexagonExampleState();
}

class _HexagonExampleState extends State<HexagonExample> {
  final _text = TextEditingController();
  final _focusNode = FocusNode(debugLabel: 'Hexagon field');
  final _composer = InputComposer();
  late final TextEditingControllerTarget _target = TextEditingControllerTarget(
    _text,
    focusNode: _focusNode,
  );
  late final LayeredKeyboardController _controller = LayeredKeyboardController(
    keymap: hexagonKeymap,
  );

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

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Hexagon letters',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 12),
                TextField(
                  key: const Key('hexagon-field'),
                  controller: _text,
                  focusNode: _focusNode,
                  autofocus: true,
                  keyboardType: TextInputType.none,
                  decoration: const InputDecoration(
                    labelText: 'Typed on hexagons',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Every shared edge of the tiling keeps one key spacing, '
                  'slanted edges included: the gap follows the outline '
                  'instead of shrinking a rectangle around it.',
                  style: Theme.of(context).textTheme.bodyMedium
                      ?.copyWith(color: scheme.onSurfaceVariant),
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
