import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../controller/layered_keyboard_controller.dart';
import '../controller/text_input_handler.dart';
import '../models/key_definition.dart';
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

  static const int _maxMacroDepth = 16;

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
    _perform(client, configuration, event, target: target, depth: 0);
    _capitalize(client, configuration, controller, before, action);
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
    required int depth,
  }) {
    final action = event.effectiveAction;
    switch (action) {
      case MacroSequenceAction(:final actions):
        if (depth >= _maxMacroDepth) return;
        for (final step in actions) {
          final stepEvent = LayeredKeyboardEvent(
            type: LayeredKeyboardEventType.keyTap,
            key: KeyDefinition(action: step),
            layerName: event.layerName,
            character: step is CharacterAction ? step.value : null,
          );
          _perform(
            client,
            configuration,
            stepEvent,
            target: target,
            depth: depth + 1,
          );
        }
      case EnterAction():
        // A multiline field expects the keyboard to type the line break.
        if (configuration.inputAction == TextInputAction.newline) {
          _edit(client, configuration, event, target);
        }
        client.performAction(configuration.inputAction);
      case UndoAction():
        _invoke(const UndoTextIntent(SelectionChangedCause.keyboard));
      case RedoAction():
        _invoke(const RedoTextIntent(SelectionChangedCause.keyboard));
      case SelectAllAction():
        if (!_invoke(
          const SelectAllTextIntent(SelectionChangedCause.keyboard),
        )) {
          _edit(client, configuration, event, target);
        }
      default:
        final intent = _movementIntent(action);
        if (intent == null || !_invoke(intent)) {
          _edit(client, configuration, event, target);
        }
    }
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
    TextInputClientTarget? target,
  ) {
    final before = client.currentTextEditingValue;
    if (before == null) return;
    final after = handler.applyEventToValue(
      before,
      event,
      enableDoubleSpacePeriod: _allowsDoubleSpacePeriod(configuration),
    );
    if (after == before) return;
    if (target != null) {
      target.applyValue(after);
    } else if (configuration.enableDeltaModel &&
        client is DeltaTextInputClient) {
      client.updateEditingValueWithDeltas([textEditingDelta(before, after)]);
    } else {
      TextInput.updateEditingValue(after);
    }
  }

  /// Whether two spaces may end a sentence with a period.
  ///
  /// Obscured and non-prose fields must not gain a `. ` from a habit that only
  /// makes sense in running text.
  static bool _allowsDoubleSpacePeriod(TextInputConfiguration configuration) {
    if (configuration.obscureText || !configuration.autocorrect) return false;
    final index = configuration.inputType.index;
    return index != TextInputType.emailAddress.index &&
        index != TextInputType.url.index &&
        index != TextInputType.webSearch.index &&
        index != TextInputType.number.index &&
        index != TextInputType.phone.index &&
        index != TextInputType.datetime.index &&
        index != TextInputType.twitter.index &&
        index != TextInputType.visiblePassword.index;
  }

  void _capitalize(
    TextInputClient client,
    TextInputConfiguration configuration,
    LayeredKeyboardController controller,
    TextEditingValue before,
    KeyboardAction action,
  ) {
    final after = client.currentTextEditingValue;
    if (after == null) return;
    final capitalization = configuration.textCapitalization;
    final movedCursor =
        _movementIntent(action) != null ||
        action is PageUpAction ||
        action is PageDownAction;
    if (!movedCursor) {
      syncCapitalization(
        client: client,
        configuration: configuration,
        controller: controller,
      );
      return;
    }
    // Moving the cursor only ever releases an automatic capital.
    bool capitalizes(TextEditingValue value) =>
        TextInputHandler.shouldCapitalize(
          value,
          textCapitalization: capitalization,
        );
    if (capitalizes(before) && !capitalizes(after)) controller.setShift(false);
  }
}
