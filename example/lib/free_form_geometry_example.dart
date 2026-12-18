import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:material_ui/material_ui.dart';

/// The letters, in QWERTY order, for the tessellation tiles.
const String _letters = 'qwertyuiopasdfghjklzxcvbnm';

/// Which free-form keyboard the page shows.
enum _GeometryMode {
  /// The split, tilted halves with the shaped keys.
  split('Split'),

  /// Triangle tiles from [Tessellations.triangles].
  triangles('Triangles'),

  /// Rhombus tiles from [Tessellations.rhombi].
  rhombi('Rhombi'),

  /// Hexagon tiles from [Tessellations.hexagons].
  hexagons('Hexagons');

  const _GeometryMode(this.label);

  /// The name shown in the switch.
  final String label;
}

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

/// The outline of the custom-shaped key: a chevron pointing right, drawn
/// [inset] inside its cell.
Path _chevronOutline(Rect cell, double inset) {
  final Rect rect = cell.deflate(inset);
  final Path path = Path()
    ..moveTo(rect.left, rect.top + rect.height * 0.12)
    ..lineTo(rect.left + rect.width * 0.62, rect.top + rect.height * 0.12)
    ..lineTo(rect.right, rect.top + rect.height * 0.5)
    ..lineTo(rect.left + rect.width * 0.62, rect.bottom - rect.height * 0.12)
    ..lineTo(rect.left, rect.bottom - rect.height * 0.12)
    ..lineTo(rect.left + rect.width * 0.38, rect.top + rect.height * 0.5)
    ..close();
  return path;
}

/// The split keymap: two halves of ordinary keys, each turned about the
/// shared [pivot] at the gap's bottom, so the halves tilt toward each
/// other like an ergonomic keyboard's. The bottom row is one key of each
/// shaped kind: a [KeyShape.polygon], a [KeyShape.regularPolygon] and a
/// [CustomKeyShape.outline].
final Keymap freeFormSplitKeymap = _buildSplitKeymap();

Keymap _buildSplitKeymap() {
  const Offset pivot = Offset(5.4, 2.4);
  final Map<String, KeyBinding> bindings = <String, KeyBinding>{};
  final List<CanvasChild> children = <CanvasChild>[];

  void half({
    required double originX,
    required double rotation,
    required List<String> topRow,
    required List<String> bottomRow,
    required String idPrefix,
  }) {
    final List<List<String>> rows = <List<String>>[topRow, bottomRow];
    for (int row = 0; row < rows.length; row++) {
      for (int column = 0; column < rows[row].length; column++) {
        final String id = '$idPrefix${row}_$column';
        final String letter = rows[row][column];
        bindings[id] = KeyBinding.character(
          letter,
          label: letter.toUpperCase(),
        );
        children.add(
          CanvasChild(
            KeySlot(id),
            x: originX + column * 1.12,
            y: row * 1.02,
            width: 1.02,
            height: 0.92,
            rotation: rotation,
            pivot: pivot,
          ),
        );
      }
    }
  }

  half(
    originX: 0.1,
    rotation: -9,
    topRow: const <String>['q', 'w', 'e', 'r'],
    bottomRow: const <String>['a', 's', 'd', 'f'],
    idPrefix: 'left',
  );
  half(
    originX: 5.7,
    rotation: 9,
    topRow: const <String>['y', 'u', 'i', 'o'],
    bottomRow: const <String>['h', 'j', 'k', 'l'],
    idPrefix: 'right',
  );
  const double shapedY = 2.75;
  const double shapedHeight = 1.05;
  bindings['polygon'] = KeyBinding.character('★', label: '★');
  children.add(
    CanvasChild(
      const KeySlot(
        'polygon',
        shape: KeyShape.polygon(<Offset>[
          Offset(0.5, 0),
          Offset(1, 0.35),
          Offset(0.85, 1),
          Offset(0.15, 1),
          Offset(0, 0.35),
        ]),
      ),
      x: 0.1,
      y: shapedY,
      width: 1.15,
      height: shapedHeight,
    ),
  );
  bindings['octagon'] = KeyBinding.character('◆', label: '◆');
  children.add(
    CanvasChild(
      const KeySlot(
        'octagon',
        shape: KeyShape.regularPolygon(sides: 8, rotation: 22.5),
      ),
      x: 1.45,
      y: shapedY,
      width: 1.15,
      height: shapedHeight,
    ),
  );
  bindings['chevron'] = KeyBinding.character('»', label: '»');
  children.add(
    CanvasChild(
      KeySlot('chevron', shape: CustomKeyShape.outline(_chevronOutline)),
      x: 2.8,
      y: shapedY,
      width: 1.3,
      height: shapedHeight,
    ),
  );
  bindings['space'] = KeyBinding.space(label: '␣');
  children.add(
    const CanvasChild(
      KeySlot('space'),
      x: 4.4,
      y: shapedY,
      width: 3.0,
      height: shapedHeight,
    ),
  );
  bindings['backspace'] = const KeyBinding.backspace();
  children.add(
    const CanvasChild(
      KeySlot('backspace'),
      x: 7.6,
      y: shapedY,
      width: 1.6,
      height: shapedHeight,
    ),
  );
  return Keymap(
    name: 'free-form-split',
    defaultLayerName: 'default',
    layouts: <KeyboardLayout>[
      KeyboardLayout('split', CanvasNode.fitted(children, padding: 0.1)),
    ],
    layers: <KeyboardLayer>[
      KeyboardLayer(name: 'default', layoutId: 'split', bindings: bindings),
    ],
  );
}

/// A tessellation keymap of [rows] by [columns] tiles typing the letters,
/// with a spacebar and Backspace as its last two tiles.
Keymap _tessellationKeymap(String name, CanvasNode canvas, int columns) {
  final int total = canvas.children.length;
  final Map<String, KeyBinding> bindings = <String, KeyBinding>{};
  for (int i = 0; i < total; i++) {
    final String id = 'k${i ~/ columns}_${i % columns}';
    if (i == total - 2) {
      bindings[id] = KeyBinding.space(label: '␣');
    } else if (i == total - 1) {
      bindings[id] = const KeyBinding.backspace();
    } else {
      final String letter = _letters[i];
      bindings[id] = KeyBinding.character(letter, label: letter.toUpperCase());
    }
  }
  return Keymap(
    name: name,
    defaultLayerName: 'default',
    layouts: <KeyboardLayout>[KeyboardLayout(name, canvas)],
    layers: <KeyboardLayer>[
      KeyboardLayer(name: 'default', layoutId: name, bindings: bindings),
    ],
  );
}

/// The triangle tiling keymap.
final Keymap freeFormTrianglesKeymap = _tessellationKeymap(
  'triangles',
  Tessellations.triangles(
    rows: 3,
    columns: 7,
    idOf: (int row, int column) => 'k${row}_$column',
  ),
  7,
);

/// The rhombus tiling keymap.
final Keymap freeFormRhombiKeymap = _tessellationKeymap(
  'rhombi',
  Tessellations.rhombi(
    rows: 3,
    columns: 6,
    idOf: (int row, int column) => 'k${row}_$column',
  ),
  6,
);

/// A page of free-form geometry: a split keyboard tilted with
/// [CanvasChild.rotation] and [CanvasChild.pivot], shaped keys, and the
/// triangle and rhombus [Tessellations] behind a switch.
///
/// Every key types into the field above it, so the rotated and shaped
/// keys' hit testing is the real hit testing.
class FreeFormGeometryExample extends StatefulWidget {
  /// Creates the free-form geometry page.
  const FreeFormGeometryExample({super.key});

  @override
  State<FreeFormGeometryExample> createState() =>
      _FreeFormGeometryExampleState();
}

class _FreeFormGeometryExampleState extends State<FreeFormGeometryExample> {
  _GeometryMode _mode = _GeometryMode.split;
  final TextEditingController _text = TextEditingController();
  final FocusNode _focusNode = FocusNode(debugLabel: 'Free-form field');
  final InputComposer _composer = InputComposer();
  late final TextEditingControllerTarget _target = TextEditingControllerTarget(
    _text,
    focusNode: _focusNode,
  );
  late final LayeredKeyboardController _controller = LayeredKeyboardController(
    keymap: freeFormSplitKeymap,
  );

  Keymap _keymapFor(_GeometryMode mode) => switch (mode) {
    _GeometryMode.split => freeFormSplitKeymap,
    _GeometryMode.triangles => freeFormTrianglesKeymap,
    _GeometryMode.rhombi => freeFormRhombiKeymap,
    _GeometryMode.hexagons => hexagonKeymap,
  };

  void _selectMode(_GeometryMode mode) {
    setState(() => _mode = mode);
    _controller.keymap = _keymapFor(mode);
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

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Column(
      children: <Widget>[
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Free-form geometry',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 12),
                TextField(
                  key: const Key('free-form-field'),
                  controller: _text,
                  focusNode: _focusNode,
                  autofocus: true,
                  keyboardType: TextInputType.none,
                  decoration: const InputDecoration(
                    labelText: 'Typed on free-form keys',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Tap the tilted halves — each key is a CanvasChild turned '
                  'about one shared pivot, so the halves lean toward each '
                  'other and still type where they lie. The bottom row '
                  'shows a polygon pentagon, a regular octagon and a '
                  'custom chevron outline. Switch to Triangles, Rhombi or '
                  'Hexagons for the edge-to-edge tessellations.',
                  style: Theme.of(context).textTheme.bodyMedium
                      ?.copyWith(color: scheme.onSurfaceVariant),
                ),
                const SizedBox(height: 12),
                SegmentedButton<_GeometryMode>(
                  segments: <ButtonSegment<_GeometryMode>>[
                    for (final _GeometryMode mode in _GeometryMode.values)
                      ButtonSegment<_GeometryMode>(
                        value: mode,
                        label: Text(mode.label),
                      ),
                  ],
                  selected: <_GeometryMode>{_mode},
                  onSelectionChanged: (Set<_GeometryMode> selected) =>
                      _selectMode(selected.single),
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
