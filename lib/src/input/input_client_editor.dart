import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../composer/macro_expansion.dart';
import '../controller/layered_keyboard_controller.dart';
import '../controller/text_input_handler.dart';
import '../models/keyboard_action.dart';
import '../models/layered_keyboard_event.dart';
import 'text_editing_delta.dart';
import 'text_input_client_target.dart';

export 'text_editing_delta.dart' show textEditingDelta;

/// Applies key events to the focused text input client, the way a platform
/// keyboard would, so that the field's formatters and callbacks run.
class InputClientEditor {
  /// Creates an editor that computes text changes with [handler].
  InputClientEditor(this.handler);

  /// How keys change text.
  TextInputHandler handler;

  /// Applies [event] to [client], which was attached with [configuration].
  ///
  /// [controller] has its Shift updated for the field's capitalization. When
  /// [target] is given, text edits are written through it so that its value and
  /// external changes stay in step.
  void apply({
    required TextInputClient client,
    required TextInputConfiguration configuration,
    required LayeredKeyboardController controller,
    required LayeredKeyboardEvent event,
    TextInputClientTarget? target,
  }) {
    if (event.type != LayeredKeyboardEventType.keyTap &&
        event.type != LayeredKeyboardEventType.keyRepeat) {
      return;
    }
    final action = event.effectiveAction;
    if (action is ShiftAction ||
        action is CapsLockAction ||
        action is ModifierAction) {
      return;
    }
    final before = client.currentTextEditingValue;
    if (before == null) return;
    final steps = expandMacroSequence(event).toList();
    // A macro of plain text steps reaches the field once, like a single key.
    if (target != null && steps.every(_isPlainTextStep)) {
      target.batch(() {
        for (final step in steps) {
          _perform(client, configuration, step, target: target);
        }
      });
    } else {
      for (final step in steps) {
        _perform(client, configuration, step, target: target);
      }
    }
    _capitalize(client, configuration, controller, before, event);
  }

  /// Turns Shift on or off to suit the cursor position of [client].
  void syncCapitalization({
    required TextInputClient client,
    required TextInputConfiguration configuration,
    required LayeredKeyboardController controller,
  }) {
    final value = client.currentTextEditingValue;
    if (value == null) return;
    handler.syncAutoCapitalization(
      controller,
      value,
      textCapitalization: configuration.textCapitalization,
    );
  }

  void _perform(
    TextInputClient client,
    TextInputConfiguration configuration,
    LayeredKeyboardEvent event, {
    TextInputClientTarget? target,
  }) {
    final action = event.effectiveAction;
    switch (action) {
      case EnterAction():
        // A multiline field expects the keyboard to type the line break.
        if (configuration.inputAction == TextInputAction.newline) {
          _edit(client, configuration, event, target);
        } else {
          // Enter settles a pending multi-tap letter before it submits.
          if (target != null) handler.composer.settlePendingMultiTap(target);
          handler.composer.reset();
        }
        client.performAction(configuration.inputAction);
      case UndoAction():
        handler.composer.reset();
        _invoke(const UndoTextIntent(SelectionChangedCause.keyboard));
      case RedoAction():
        handler.composer.reset();
        _invoke(const RedoTextIntent(SelectionChangedCause.keyboard));
      case SelectAllAction():
        handler.composer.reset();
        if (!_invoke(
          const SelectAllTextIntent(SelectionChangedCause.keyboard),
        )) {
          _edit(client, configuration, event, target, throughComposer: false);
        }
      default:
        final intent = _movementIntent(action);
        if (intent != null) {
          // `arrowRight` with a letter pending only settles it, so two
          // letters of one key can be typed without waiting. In particular
          // the field must not move the cursor for it.
          if (action is ArrowRightAction &&
              handler.composer.hasPendingMultiTap) {
            if (target != null &&
                handler.composer.settleMultiTapOnArrowRight(target)) {
              return;
            }
            if (target == null) {
              _edit(client, configuration, event, target);
              return;
            }
          }
          handler.composer.reset();
          if (_invoke(intent)) return;
          // The field has no handler for it; move the cursor in the value.
          _edit(client, configuration, event, target, throughComposer: false);
          return;
        }
        _edit(client, configuration, event, target);
    }
  }

  static bool _isPlainTextStep(LayeredKeyboardEvent event) {
    final action = event.effectiveAction;
    return action is! EnterAction &&
        action is! UndoAction &&
        action is! RedoAction &&
        action is! SelectAllAction &&
        action is! PageUpAction &&
        action is! PageDownAction &&
        _movementIntent(action) == null;
  }

  // The field knows its own line layout; the text alone does not.
  static Intent? _movementIntent(KeyboardAction action) => switch (action) {
    ArrowLeftAction() => const ExtendSelectionByCharacterIntent(
      forward: false,
      collapseSelection: true,
    ),
    ArrowRightAction() => const ExtendSelectionByCharacterIntent(
      forward: true,
      collapseSelection: true,
    ),
    ArrowUpAction() => const ExtendSelectionVerticallyToAdjacentLineIntent(
      forward: false,
      collapseSelection: true,
    ),
    ArrowDownAction() => const ExtendSelectionVerticallyToAdjacentLineIntent(
      forward: true,
      collapseSelection: true,
    ),
    HomeAction() => const ExtendSelectionToLineBreakIntent(
      forward: false,
      collapseSelection: true,
    ),
    EndAction() => const ExtendSelectionToLineBreakIntent(
      forward: true,
      collapseSelection: true,
    ),
    _ => null,
  };

  /// Whether the focused widget handled [intent].
  static bool _invoke<T extends Intent>(T intent) {
    final context = FocusManager.instance.primaryFocus?.context;
    if (context == null) return false;
    final action = Actions.maybeFind<T>(context, intent: intent);
    if (action == null) return false;
    final enabled = action is ContextAction<T>
        ? action.isEnabled(intent, context)
        : action.isEnabled(intent);
    if (!enabled) return false;
    Actions.maybeInvoke<T>(context, intent);
    return true;
  }

  void _edit(
    TextInputClient client,
    TextInputConfiguration configuration,
    LayeredKeyboardEvent event,
    TextInputClientTarget? target, {
    bool throughComposer = true,
  }) {
    final before = client.currentTextEditingValue;
    if (before == null) return;
    final action = event.effectiveAction;
    final canCompose =
        throughComposer &&
        target != null &&
        action is! PageUpAction &&
        action is! PageDownAction;
    if (canCompose) {
      handler.applyEventToTarget(
        target,
        event,
        textCapitalization: configuration.textCapitalization,
      );
      return;
    }
    final after = handler.applyEventToValue(before, event);
    if (after == before) return;
    if (target != null) {
      target.applyValue(after);
      return;
    }
    if (configuration.enableDeltaModel && client is DeltaTextInputClient) {
      client.updateEditingValueWithDeltas([textEditingDelta(before, after)]);
    } else {
      TextInput.updateEditingValue(after);
    }
  }

  void _capitalize(
    TextInputClient client,
    TextInputConfiguration configuration,
    LayeredKeyboardController controller,
    TextEditingValue before,
    LayeredKeyboardEvent event,
  ) {
    final after = client.currentTextEditingValue;
    if (after == null) return;
    final shift = handler.composer.shiftFor(
      event,
      before: before,
      after: after,
      textCapitalization: configuration.textCapitalization,
    );
    if (shift != null) controller.setShift(shift, isAutomatic: true);
  }
}
