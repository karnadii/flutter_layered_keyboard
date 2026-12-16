import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../clipboard/clipboard_actions.dart';
import '../clipboard/clipboard_history.dart';
import '../composer/composer_rules.dart';
import '../composer/input_composer.dart';
import '../composer/macro_expansion.dart';
import '../controller/layered_keyboard_controller.dart';
import '../models/keyboard_action.dart';
import '../models/layered_keyboard_event.dart';
import 'text_editing_delta.dart';
import 'text_input_client_target.dart';
import 'text_target_edits.dart';

export 'text_editing_delta.dart' show textEditingDelta;

/// Applies key events to the focused text input client, the way a platform
/// keyboard would, so that the field's formatters and callbacks run.
class InputClientEditor {
  /// Creates an editor that computes text changes with [composer].
  ///
  /// [clipboardHistory] keeps what cut or copy takes from the field, unless
  /// typing is private. Without it the composer's own history is used, and
  /// without either the actions still use the system clipboard.
  InputClientEditor(this.composer, {this.clipboardHistory});

  /// How keys change text.
  InputComposer composer;

  /// Where texts cut or copied in the field are also kept.
  ClipboardHistory? clipboardHistory;

  ClipboardHistory? get _effectiveClipboard =>
      clipboardHistory ?? composer.clipboardHistory;

  /// Applies [event] to [client], which was attached with [configuration].
  ///
  /// [controller] has its Shift updated for the field's capitalization. When
  /// [target] is given, text edits are written through it so that its value and
  /// external changes stay in step.
  ///
  /// Paste reads the system clipboard asynchronously and lands in the field
  /// when the read finishes, unless [isStillAttached] says the same client
  /// and target are no longer attached by then.
  void apply({
    required TextInputClient client,
    required TextInputConfiguration configuration,
    required LayeredKeyboardController controller,
    required LayeredKeyboardEvent event,
    TextInputClientTarget? target,
    bool Function()? isStillAttached,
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
          _perform(
            client,
            configuration,
            controller,
            step,
            target: target,
            isStillAttached: isStillAttached,
          );
        }
      });
    } else {
      for (final step in steps) {
        _perform(
          client,
          configuration,
          controller,
          step,
          target: target,
          isStillAttached: isStillAttached,
        );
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
    if (configuration.textCapitalization == TextCapitalization.none ||
        controller.isCapsLocked) {
      return;
    }
    controller.setShift(
      shouldCapitalizeAt(value, configuration.textCapitalization),
      isAutomatic: true,
    );
  }

  void _perform(
    TextInputClient client,
    TextInputConfiguration configuration,
    LayeredKeyboardController controller,
    LayeredKeyboardEvent event, {
    TextInputClientTarget? target,
    bool Function()? isStillAttached,
  }) {
    final action = event.effectiveAction;
    switch (action) {
      case EnterAction():
        // A multiline field expects the keyboard to type the line break.
        if (configuration.inputAction == TextInputAction.newline) {
          _edit(client, configuration, event, target);
        } else {
          // Enter settles a pending multi-tap letter before it submits.
          if (target != null) composer.settlePendingMultiTap(target);
          composer.reset();
        }
        client.performAction(configuration.inputAction);
      case UndoAction():
        composer.reset();
        _invoke(const UndoTextIntent(SelectionChangedCause.keyboard));
      case RedoAction():
        composer.reset();
        _invoke(const RedoTextIntent(SelectionChangedCause.keyboard));
      case SelectAllAction():
        composer.reset();
        if (!_invoke(
          const SelectAllTextIntent(SelectionChangedCause.keyboard),
        )) {
          _edit(client, configuration, event, target, throughComposer: false);
        }
      case CutAction():
      case CopyAction():
        _cutOrCopy(client, configuration, controller, event, target);
      case PasteAction():
        _paste(client, configuration, event, target, isStillAttached);
      default:
        final intent = _movementIntent(action);
        if (intent != null) {
          // `arrowRight` with a letter pending only settles it, so two
          // letters of one key can be typed without waiting. In particular
          // the field must not move the cursor for it.
          if (action is ArrowRightAction && composer.hasPendingMultiTap) {
            if (target != null && composer.settleMultiTapOnArrowRight(target)) {
              return;
            }
            if (target == null) {
              _edit(client, configuration, event, target);
              return;
            }
          }
          composer.reset();
          if (_invoke(intent)) return;
          // The field has no handler for it; move the cursor in the value.
          _edit(client, configuration, event, target, throughComposer: false);
          return;
        }
        _edit(client, configuration, event, target);
    }
  }

  /// Cuts or copies the field's selection to the system clipboard.
  ///
  /// A pending multi-tap letter settles first. Nothing is taken from an
  /// obscured field (the effective configuration, so a password field
  /// whose text is shown too), or without a selection.
  void _cutOrCopy(
    TextInputClient client,
    TextInputConfiguration configuration,
    LayeredKeyboardController controller,
    LayeredKeyboardEvent event,
    TextInputClientTarget? target,
  ) {
    final isCut = event.effectiveAction is CutAction;
    if (target == null) {
      // The composer's value path settles a pending letter itself.
      final before = client.currentTextEditingValue;
      if (before == null) return;
      final after = composer.applyToValue(
        before,
        event,
        clipboardHistory: _effectiveClipboard,
        isPrivate: controller.isPrivate,
        isObscured: configuration.obscureText,
      );
      if (after != before) _writeValue(client, configuration, before, after);
      return;
    }
    composer.settlePendingMultiTap(target);
    composer.reset();
    if (configuration.obscureText) return;
    final value = client.currentTextEditingValue;
    if (value == null) return;
    final text = selectedClipboardText(value);
    if (text == null) return;
    setSystemClipboardText(text);
    if (!controller.isPrivate) _effectiveClipboard?.add(text);
    if (isCut) {
      target.replaceRange(_selectionRange(value), '');
    }
  }

  /// Pastes the system clipboard into the field once it is read.
  ///
  /// A pending multi-tap letter settles first. The text lands only while
  /// [isStillAttached] still holds, so a field the user left in between
  /// keeps it out.
  void _paste(
    TextInputClient client,
    TextInputConfiguration configuration,
    LayeredKeyboardEvent event,
    TextInputClientTarget? target,
    bool Function()? isStillAttached,
  ) {
    if (target != null) {
      composer.settlePendingMultiTap(target);
      composer.reset();
    } else {
      // Settle a pending letter through the value path, as cut does.
      _edit(client, configuration, event, target);
    }
    unawaited(_pasteWhenRead(client, configuration, target, isStillAttached));
  }

  Future<void> _pasteWhenRead(
    TextInputClient client,
    TextInputConfiguration configuration,
    TextInputClientTarget? target,
    bool Function()? isStillAttached,
  ) async {
    final text = await readSystemClipboardText();
    if (text == null || text.isEmpty) return;
    if (isStillAttached != null && !isStillAttached()) return;
    if (target != null) {
      // Through the target, so the field's formatters and callbacks run.
      // A disposed target ignores the edit.
      target.commitText(text);
      return;
    }
    final before = client.currentTextEditingValue;
    if (before == null) return;
    final range = hasComposing(before) ? before.composing : editingSpan(before);
    _writeValue(
      client,
      configuration,
      before,
      replaceText(before, range, text),
    );
  }

  static TextRange _selectionRange(TextEditingValue value) {
    final selection = value.selection;
    final length = value.text.length;
    final start = selection.isValid ? selection.start.clamp(0, length) : length;
    final end = selection.isValid ? selection.end.clamp(0, length) : length;
    return TextRange(start: start, end: end);
  }

  /// Writes [after] for [before] to [client] the way a platform keyboard
  /// would.
  static void _writeValue(
    TextInputClient client,
    TextInputConfiguration configuration,
    TextEditingValue before,
    TextEditingValue after,
  ) {
    if (configuration.enableDeltaModel && client is DeltaTextInputClient) {
      client.updateEditingValueWithDeltas([textEditingDelta(before, after)]);
    } else {
      TextInput.updateEditingValue(after);
    }
  }

  static bool _isPlainTextStep(LayeredKeyboardEvent event) {
    final action = event.effectiveAction;
    return action is! EnterAction &&
        action is! UndoAction &&
        action is! RedoAction &&
        action is! SelectAllAction &&
        action is! CutAction &&
        action is! CopyAction &&
        action is! PasteAction &&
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
      composer.applyEventToTarget(
        target,
        event,
        textCapitalization: configuration.textCapitalization,
      );
      return;
    }
    final after = composer.applyToValue(before, event);
    if (after == before) return;
    if (target != null) {
      target.applyValue(after);
      return;
    }
    _writeValue(client, configuration, before, after);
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
    final shift = composer.shiftFor(
      event,
      before: before,
      after: after,
      textCapitalization: configuration.textCapitalization,
    );
    if (shift != null) controller.setShift(shift, isAutomatic: true);
  }
}
