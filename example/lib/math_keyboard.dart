import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:material_ui/material_ui.dart';

import 'math_functions_panel.dart';
import 'math_keymap.dart';

/// A [LayeredKeyboard] for math.
///
/// The toolbar tabs switch between the pinned home layer and the
/// letters, and its Functions item (like the home layer's `ƒx` key)
/// opens the functions panel; the keyboard keeps one height
/// ([LayeredKeyboard.bodyUnits]) across layers, as a calculator would.
class MathKeyboard extends StatelessWidget {
  const MathKeyboard({
    super.key,
    required this.controller,
    required this.undoController,
    this.onClear,
    this.functionsHistory = const [],
    this.theme,
  });

  final LayeredKeyboardController controller;

  /// The same controller as the edited text field's, for undo and redo.
  final UndoHistoryController undoController;

  /// Called by the toolbar's Clear item, or null to leave it out.
  final VoidCallback? onClear;

  /// Previous expressions offered in the functions panel's History.
  final List<String> functionsHistory;

  final KeyboardTheme? theme;

  @override
  Widget build(BuildContext context) {
    return LayeredKeyboard(
      controller: controller,
      theme: theme,
      bodyUnits: 5,
      panels: MathFunctionsPanel.panels(history: functionsHistory),
      toolbar: ValueListenableBuilder<UndoHistoryValue>(
        valueListenable: undoController,
        builder: (context, history, _) => KeyboardToolbar(
          tabs: const [
            KeyboardToolbarTab.layer(MathLayerIds.numbers, label: '123'),
            KeyboardToolbarTab.layer(MathLayerIds.abc, label: 'ABC'),
          ],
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
            if (onClear != null)
              KeyboardToolbarItem(
                semanticLabel: 'Clear',
                icon: KeyboardIcons.delete,
                onPressed: onClear!,
              ),
          ],
        ),
      ),
    );
  }
}
