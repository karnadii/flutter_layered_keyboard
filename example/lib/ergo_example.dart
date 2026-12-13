import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard_ergo/flutter_layered_keyboard_ergo.dart';
import 'package:material_ui/material_ui.dart';

/// The Ergogen-style config the page starts from: column stagger,
/// a splayed pinky column, and a thumb fan mirrored to the other
/// half.
const ergoDemoSource = '''
units:
  kx: cx
points:
  zones:
    matrix:
      key: {spread: kx, padding: cy}
      columns:
        pinky: {key: {splay: 8, stagger: 4}, rows: {top: {skip: true}}}
        ring: {key: {stagger: 2}}
        middle: {}
        index: {key: {stagger: -3}}
        inner: {key: {stagger: -5}, rows: {bottom: {skip: true}}}
      rows: {bottom: {}, home: {}, top: {}}
    thumbfan:
      anchor: {ref: matrix_inner_bottom, shift: [-2, -cy]}
      key: {spread: 0, origin: [0, -57]}
      columns:
        inner: {rows: {near: {}, far: {}}}
        home: {key: {splay: -20}, rows: {near: {}, far: {}}}
        outer: {key: {splay: -20}, rows: {near: {}, far: {}}}
  mirror: {ref: matrix_inner_top, distance: 126}
''';

/// A split ergonomic keyboard placed Ergogen-style.
///
/// The config is parsed with `ErgoConfig.parseYaml` from
/// `flutter_layered_keyboard_ergo`, resolved to millimetre points
/// and laid out with `toLayout`. The page binds each point itself
/// (here, its row's initial), as a host would, and shows the
/// result in a `KeymapView` at true units.
class ErgoExample extends StatelessWidget {
  /// Creates the Ergogen placement page.
  const ErgoExample({super.key});

  static final Keymap _keymap = _buildKeymap();
  static final int _pointCount = _countPoints();

  static ErgoResult _resolve() =>
      ErgoConfig.parseYaml(ergoDemoSource).resolve();

  static int _countPoints() => _resolve().points.length;

  static Keymap _buildKeymap() {
    final result = _resolve();
    final bindings = <String, KeyBinding>{
      for (final point in result.points.values)
        point.meta.name: KeyBinding.character(point.meta.row[0].toUpperCase()),
    };
    final keymap = Keymap(
      name: 'ergo-split',
      layers: [
        KeyboardLayer(name: 'base', layoutId: 'ergo', bindings: bindings),
      ],
      layouts: [result.toLayout()],
    );
    keymap.validate();
    return keymap;
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          'A split ergonomic board from an Ergogen-style config: '
          'column stagger, a splayed pinky column and a mirrored '
          'thumb fan — $_pointCount points in all.',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: 16),
        KeymapView(keymap: _keymap, sizing: const KeyboardSizing.units()),
        const SizedBox(height: 16),
      ],
    );
  }
}
