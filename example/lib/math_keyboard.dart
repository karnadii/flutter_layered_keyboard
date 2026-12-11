import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:material_ui/material_ui.dart';

/// A [LayeredKeyboard] for math.
///
/// Layers switch from keys in the keymap's own bottom row (`fx`, `ABC`,
/// `123` back home), so the toolbar only carries undo and redo — the
/// always-visible home layout never leaves the screen to switch tabs.
class MathKeyboard extends StatelessWidget {
  const MathKeyboard({
    super.key,
    required this.controller,
    required this.undoController,
    this.theme,
  });

  final LayeredKeyboardController controller;

  /// The same controller as the edited text field's, for undo and redo.
  final UndoHistoryController undoController;

  final KeyboardTheme? theme;

  @override
  Widget build(BuildContext context) {
    return LayeredKeyboard(
      controller: controller,
      theme: theme,
      toolbar: ValueListenableBuilder<UndoHistoryValue>(
        valueListenable: undoController,
        builder: (context, history, _) => KeyboardToolbar(
          items: [
            KeyboardToolbarItem(
              semanticLabel: 'Undo',
              icon: KeyboardIcons.undo,
              action: const KeyboardAction.undo(),
              enabled: history.canUndo,
            ),
            KeyboardToolbarItem(
              semanticLabel: 'Redo',
              icon: KeyboardIcons.redo,
              action: const KeyboardAction.redo(),
              enabled: history.canRedo,
            ),
          ],
        ),
      ),
    );
  }
}
