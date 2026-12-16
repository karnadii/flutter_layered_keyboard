import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:material_ui/material_ui.dart';

import 'math_functions_panel.dart';
import 'math_keymap.dart';

/// A [LayeredKeyboard] for math.
///
/// Layers switch from the bottom-row layer keys of each layout. The
/// toolbar is one custom row: the filled-circle `ƒx` button at the far
/// left opens the functions panel, a spacer follows, and undo, redo
/// and clear cluster at the far right. Every layout is four rows, so
/// the keyboard keeps its height across layers.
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

  /// Called by the toolbar's Clear button, or null to leave it out.
  final VoidCallback? onClear;

  /// Previous expressions offered in the functions panel's History.
  final List<String> functionsHistory;

  final KeyboardTheme? theme;

  @override
  Widget build(BuildContext context) {
    return LayeredKeyboard(
      controller: controller,
      theme: theme,
      panels: MathFunctionsPanel.panels(history: functionsHistory),
      toolbar: ValueListenableBuilder<UndoHistoryValue>(
        valueListenable: undoController,
        builder: (context, history, _) => _MathToolbar(
          controller: controller,
          history: history,
          onClear: onClear,
        ),
      ),
    );
  }
}

/// The math toolbar row: filled `ƒx` circle, spacer, editing buttons.
class _MathToolbar extends StatelessWidget {
  const _MathToolbar({
    required this.controller,
    required this.history,
    required this.onClear,
  });

  final LayeredKeyboardController controller;
  final UndoHistoryValue history;
  final VoidCallback? onClear;

  void _dispatch(KeyboardAction action) {
    controller.tapBinding(KeyBinding(action: action, label: ''));
  }

  @override
  Widget build(BuildContext context) {
    final scale = LayeredKeyboardScope.of(context).scaleFactor;
    return SizedBox(
      height: 44 * scale,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 8 * scale),
        child: Row(
          children: [
            _FilledCircleButton(
              semanticLabel: 'Functions',
              label: 'ƒx',
              feedbackKey: const KeyBinding(
                action: KeyboardAction.openPanel(MathPanelIds.functions),
              ),
              onPressed: () => _dispatch(
                const KeyboardAction.openPanel(MathPanelIds.functions),
              ),
            ),
            const Spacer(),
            KeyboardBarButton(
              icon: KeyboardIcons.undo,
              semanticLabel: 'Undo',
              isEnabled: history.canUndo,
              onPressed: () => _dispatch(const KeyboardAction.undo()),
            ),
            KeyboardBarButton(
              icon: KeyboardIcons.redo,
              semanticLabel: 'Redo',
              isEnabled: history.canRedo,
              onPressed: () => _dispatch(const KeyboardAction.redo()),
            ),
            if (onClear != null)
              KeyboardBarButton(
                icon: KeyboardIcons.delete,
                semanticLabel: 'Clear',
                onPressed: onClear!,
              ),
          ],
        ),
      ),
    );
  }
}

/// A round button with a text label, filled like a panel header's
/// back button (the action surface at rest, its pressed tone while
/// held), for the one prominent action of the math toolbar.
class _FilledCircleButton extends StatefulWidget {
  const _FilledCircleButton({
    required this.semanticLabel,
    required this.label,
    required this.feedbackKey,
    required this.onPressed,
  });

  final String semanticLabel;
  final String label;
  final KeyBinding feedbackKey;
  final VoidCallback onPressed;

  @override
  State<_FilledCircleButton> createState() => _FilledCircleButtonState();
}

class _FilledCircleButtonState extends State<_FilledCircleButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final scope = LayeredKeyboardScope.of(context);
    final theme = scope.theme;
    final scale = scope.scaleFactor;
    final fill = _pressed
        ? (theme.actionKeyPressedColor ?? theme.keyPressedColor)
        : (theme.actionKeyColor ?? theme.keyColor);
    final foreground = theme.actionIconColor ?? theme.textColor;
    return Semantics(
      button: true,
      label: widget.semanticLabel,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) {
          scope.feedback.perform(
            KeyboardFeedbackEvent(
              KeyboardFeedbackType.press,
              key: widget.feedbackKey,
            ),
          );
          setState(() => _pressed = true);
        },
        onTapUp: (_) {
          setState(() => _pressed = false);
          widget.onPressed();
        },
        onTapCancel: () => setState(() => _pressed = false),
        child: Container(
          width: 36 * scale,
          height: 36 * scale,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: fill, shape: BoxShape.circle),
          child: Text(
            widget.label,
            style: TextStyle(
              color: foreground,
              fontSize: 15 * scale,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}
