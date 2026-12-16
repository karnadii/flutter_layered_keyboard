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
  /// The comma key of the default layer is rebound to the `greetings`
  /// layer with [KeyboardLayer.withBinding], and that layer is added
  /// with [Keymap.addLayer]. Both edits validate the keymap.
  static Keymap _buildKeymap() {
    final base = UsEnKeymap.standard;
    final defaultLayer = base.defaultLayer;
    final commaSlot = base
        .keyIdsWhere(
          (binding) => binding.action == const KeyboardAction.character(','),
        )
        .first;
    return base
        .replaceLayer(
          defaultLayer.withBinding(
            commaSlot,
            const KeyBinding(
              action: KeyboardAction.layerTo('greetings'),
              label: '★',
              semanticLabel: 'Greetings',
            ),
          ),
        )
        .addLayer(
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
        );
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Layered keyboard example',
      builder: (context, child) =>
          LayeredKeyboardInput(resolveKeymap: (_, _) => _keymap, child: child!),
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
