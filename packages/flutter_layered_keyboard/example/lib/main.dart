import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:material_ui/material_ui.dart';

/// Runs the core example.
///
/// One text field, typed on with the keyboard `LayeredKeyboardInput`
/// shows for it: the built-in US English keymap, except that the comma
/// key opens a small custom layer of greeting keys, built below with
/// `KeyboardLayer.rows` on top of `UsEnKeymap.defaultRows`.
void main() => runApp(const ExampleApp());

/// The example app: a [LayeredKeyboardInput] around a single field.
class ExampleApp extends StatelessWidget {
  /// Creates the example.
  const ExampleApp({super.key});

  static final Keymap _keymap = _buildKeymap();

  /// The built-in US English keymap, with one key changed.
  ///
  /// The default layer is rebuilt from [UsEnKeymap.defaultRows] with
  /// the comma key rebound to the `greetings` layer, and that layer is
  /// added beside the built-in ones. The rebuilt layer brings a layout
  /// of the same `default` id, so the built-in one is dropped from
  /// [Keymap.layouts] to avoid declaring it twice.
  static Keymap _buildKeymap() {
    final base = UsEnKeymap.standard;
    final rows = UsEnKeymap.defaultRows;
    return base.copyWith(
      name: 'English (US) + greetings',
      layouts: [
        for (final layout in base.layouts)
          if (layout.id != 'default') layout,
      ],
      layers: [
        KeyboardLayer.rows('default', [
          ...rows.take(3),
          [
            rows[3][0],
            const KeyBinding(
              action: KeyboardAction.layerTo('greetings'),
              label: '★',
              semanticLabel: 'Greetings',
            ),
            for (final item in rows[3].skip(2)) item,
          ],
        ]),
        KeyboardLayer.rows('greetings', [
          [
            const RowSpan(
              KeyBinding(
                action: KeyboardAction.macro('Hello! '),
                label: 'Hello',
              ),
              4,
            ),
            const RowSpan(
              KeyBinding(
                action: KeyboardAction.macro('Thanks! '),
                label: 'Thanks',
              ),
              3,
            ),
            const RowSpan(
              KeyBinding(action: KeyboardAction.character('★'), label: '★'),
              3,
            ),
          ],
          [
            const RowSpan(
              KeyBinding(
                action: KeyboardAction.layerTo('default'),
                label: 'ABC',
              ),
              1.5,
            ),
            const RowSpan(KeyBinding.space(), 5),
            const RowSpan(
              KeyBinding(action: KeyboardAction.character(','), label: ','),
              1,
            ),
            const RowSpan(KeyBinding.backspace(), 1.5),
            const RowSpan(KeyBinding.enter(), 1),
          ],
        ]),
        for (final layer in base.layers)
          if (layer.name != 'default') layer,
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Layered keyboard example',
      builder: (context, child) =>
          LayeredKeyboardInput(resolveKeymap: (_) => _keymap, child: child!),
      home: Scaffold(
        appBar: AppBar(title: const Text('Layered keyboard example')),
        body: const Padding(
          padding: EdgeInsets.all(16),
          child: TextField(
            decoration: InputDecoration(
              border: OutlineInputBorder(),
              hintText: 'Tap here and type — try the ★ key',
            ),
          ),
        ),
      ),
    );
  }
}
