import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:material_ui/material_ui.dart';

import 'math_keymap.dart';

/// A [LayeredKeyboard] for math, with a [KeyboardToolbar] of layer tabs, undo
/// and redo.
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

  static const _tabs = [
    KeyboardToolbarTab.layer(
      MathLayerIds.numbers,
      label: '123',
      semanticLabel: 'Numbers and operators',
    ),
    KeyboardToolbarTab.layer(
      MathLayerIds.functions,
      label: 'f(x)',
      semanticLabel: 'Functions and calculus',
    ),
    KeyboardToolbarTab.layer(
      MathLayerIds.abc,
      label: 'abc',
      semanticLabel: 'Letters',
    ),
    KeyboardToolbarTab.layer(
      MathLayerIds.greek,
      label: 'αβγ',
      semanticLabel: 'Greek letters',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return LayeredKeyboard(
      controller: controller,
      theme: theme,
      toolbar: ValueListenableBuilder<UndoHistoryValue>(
        valueListenable: undoController,
        builder: (context, history, _) => KeyboardToolbar(
          tabs: _tabs,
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
