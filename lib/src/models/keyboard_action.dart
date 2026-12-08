import 'package:collection/collection.dart';
import 'package:flutter/foundation.dart';

/// What a key does.
///
/// The layer, hold-tap and macro actions follow the behaviors of ZMK keyboard
/// firmware, named here as `&mo`, `&lt` and so on.
///
/// Minor releases may add subtypes, so give a `switch` over them a default case.
@immutable
sealed class KeyboardAction {
  /// Initializes a [KeyboardAction].
  const KeyboardAction();

  /// Inserts a character string into the text output.
  const factory KeyboardAction.character(String value) = CharacterAction._;

  /// Deletes the previous character.
  const factory KeyboardAction.backspace() = BackspaceAction._;

  /// Deletes the previous word.
  const factory KeyboardAction.deleteWord() = DeleteWordAction._;

  /// Inserts a newline or submits the input.
  const factory KeyboardAction.enter() = EnterAction._;

  /// Inserts a space character.
  const factory KeyboardAction.space() = SpaceAction._;

  /// Toggles the shift state.
  const factory KeyboardAction.shift() = ShiftAction._;

  /// Toggles caps lock.
  const factory KeyboardAction.capsLock() = CapsLockAction._;

  /// Switches to a named layer persistently (ZMK `&to`).
  const factory KeyboardAction.layerTo(String layerName) = LayerToAction._;

  /// Switches to a named layer while held (ZMK `&mo`).
  const factory KeyboardAction.layerMomentary(String layerName) =
      LayerMomentaryAction._;

  /// Toggles an overlay layer on or off on top of the active stack (ZMK `&tog`).
  const factory KeyboardAction.layerToggle(String layerName) =
      LayerToggleAction._;

  /// Activates a one-shot sticky overlay layer for the next non-modifier key
  /// press (ZMK `&sl`).
  const factory KeyboardAction.layerSticky(String layerName) =
      LayerStickyAction._;

  /// Falls through to the underlying active layer at the same grid slot
  /// (ZMK `&trans`).
  const factory KeyboardAction.transparent() = TransparentAction._;

  /// Dual-function key performing [tap] on short press and [hold] when held
  /// past [tappingTerm] (or the controller's default tapping term).
  const factory KeyboardAction.holdTap({
    required KeyboardAction tap,
    required KeyboardAction hold,
    Duration? tappingTerm,
  }) = HoldTapAction._;

  /// Runs [tapAction] when tapped and shows [layerName] while held (`&lt`).
  factory KeyboardAction.layerTap(
    String layerName,
    KeyboardAction tapAction, {
    Duration? tappingTerm,
  }) => HoldTapAction._layerTap(layerName, tapAction, tappingTerm: tappingTerm);

  /// Runs [tapAction] when tapped and holds [modifier] while held (`&mt`).
  factory KeyboardAction.modTap(
    ModifierType modifier,
    KeyboardAction tapAction, {
    Duration? tappingTerm,
  }) => HoldTapAction._modTap(modifier, tapAction, tappingTerm: tappingTerm);

  /// Does nothing (ZMK `&none`).
  const factory KeyboardAction.noop() = NoopAction._;

  /// Moves the cursor left.
  const factory KeyboardAction.arrowLeft() = ArrowLeftAction._;

  /// Moves the cursor right.
  const factory KeyboardAction.arrowRight() = ArrowRightAction._;

  /// Moves the cursor up.
  const factory KeyboardAction.arrowUp() = ArrowUpAction._;

  /// Moves the cursor down.
  const factory KeyboardAction.arrowDown() = ArrowDownAction._;

  /// Moves the cursor to the beginning of the line.
  const factory KeyboardAction.home() = HomeAction._;

  /// Moves the cursor to the end of the line.
  const factory KeyboardAction.end() = EndAction._;

  /// Moves the cursor up one page.
  const factory KeyboardAction.pageUp() = PageUpAction._;

  /// Moves the cursor down one page.
  const factory KeyboardAction.pageDown() = PageDownAction._;

  /// A modifier key (Ctrl, Alt, Meta, Shift).
  const factory KeyboardAction.modifier(ModifierType type) = ModifierAction._;

  /// A user-defined custom action identified by [id].
  ///
  /// The controller emits an event with this action intact; the consumer is
  /// responsible for handling it. Use [data] to attach an arbitrary payload.
  const factory KeyboardAction.custom(String id, {Map<String, Object?>? data}) =
      CustomAction._;

  /// Inserts a tab character.
  const factory KeyboardAction.tab() = TabAction._;

  /// Selects all text.
  const factory KeyboardAction.selectAll() = SelectAllAction._;

  /// Reverts the last text edit.
  ///
  /// `TextInputHandler` applies this through an `UndoHistoryController`.
  const factory KeyboardAction.undo() = UndoAction._;

  /// Restores the last undone text edit.
  ///
  /// `TextInputHandler` applies this through an `UndoHistoryController`.
  const factory KeyboardAction.redo() = RedoAction._;

  /// Clears all text.
  const factory KeyboardAction.clear() = ClearAction._;

  /// Asks to close the keyboard. Your code decides how.
  const factory KeyboardAction.dismiss() = DismissKeyboardAction._;

  /// Opens the panel named [panelId] on the keyboard.
  ///
  /// Panels are declared with `LayeredKeyboard.panels`. Opening the panel that
  /// is already on top does nothing. Unlike a layer, a panel does not change
  /// which layer is active.
  const factory KeyboardAction.openPanel(String panelId) = OpenPanelAction._;

  /// Closes the panel on top, if one is open.
  const factory KeyboardAction.closePanel() = ClosePanelAction._;

  /// Inserts all of [value] at once, such as an email address.
  const factory KeyboardAction.macro(String value) = MacroAction._;

  /// Runs [actions] in order from one tap, such as typing `()` and moving the
  /// cursor between them.
  const factory KeyboardAction.macroSequence(List<KeyboardAction> actions) =
      MacroSequenceAction._;

  // Actions without fields are equal by type, so that a non-const instance
  // equals the const one. Subclasses with fields override this.
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is KeyboardAction && other.runtimeType == runtimeType);

  @override
  int get hashCode => runtimeType.hashCode;

  /// The text a key with this action shows when it has no label.
  String get defaultLabel => switch (this) {
    CharacterAction(:final value) => value,
    BackspaceAction() => '⌫',
    DeleteWordAction() => '⌫W',
    EnterAction() => '↵',
    SpaceAction() => ' ',
    ShiftAction() => '⇧',
    CapsLockAction() => '⇪',
    ModifierAction(:final type) => switch (type) {
      ModifierType.ctrl => 'Ctrl',
      ModifierType.alt => 'Alt',
      ModifierType.meta => 'Meta',
      ModifierType.shift => 'Shift',
    },
    LayerToAction(:final layerName) => layerName,
    LayerMomentaryAction(:final layerName) => layerName,
    LayerToggleAction(:final layerName) => layerName,
    LayerStickyAction(:final layerName) => layerName,
    TransparentAction() => '',
    HoldTapAction(:final tap) => tap.defaultLabel,
    ArrowLeftAction() => '←',
    ArrowRightAction() => '→',
    ArrowUpAction() => '↑',
    ArrowDownAction() => '↓',
    HomeAction() => 'Home',
    EndAction() => 'End',
    PageUpAction() => 'PgUp',
    PageDownAction() => 'PgDn',
    NoopAction() => '',
    CustomAction(:final id) => id,
    TabAction() => '⇥',
    SelectAllAction() => 'Sel All',
    UndoAction() => '↶',
    RedoAction() => '↷',
    ClearAction() => 'Clear',
    DismissKeyboardAction() => 'Dismiss',
    OpenPanelAction(:final panelId) => panelId,
    ClosePanelAction() => 'Close',
    MacroAction(:final value) => value,
    MacroSequenceAction(:final actions) =>
      actions
          .map((a) => a is CharacterAction ? a.value : a.defaultLabel)
          .join(),
  };

  /// The English name screen readers say, such as `Backspace` where
  /// [defaultLabel] is `⌫`.
  String get defaultSemanticLabel => switch (this) {
    CharacterAction(:final value) => value,
    BackspaceAction() => 'Backspace',
    DeleteWordAction() => 'Delete word',
    EnterAction() => 'Enter',
    SpaceAction() => 'Space',
    ShiftAction() => 'Shift',
    CapsLockAction() => 'Caps Lock',
    ModifierAction(:final type) => switch (type) {
      ModifierType.ctrl => 'Control',
      ModifierType.alt => 'Alt',
      ModifierType.meta => 'Meta',
      ModifierType.shift => 'Shift',
    },
    LayerToAction(:final layerName) => 'Switch to $layerName layer',
    LayerMomentaryAction(:final layerName) => 'Hold $layerName layer',
    LayerToggleAction(:final layerName) => 'Toggle $layerName layer',
    LayerStickyAction(:final layerName) => 'Sticky $layerName layer',
    TransparentAction() => '',
    HoldTapAction(:final tap) => tap.defaultSemanticLabel,
    ArrowLeftAction() => 'Left arrow',
    ArrowRightAction() => 'Right arrow',
    ArrowUpAction() => 'Up arrow',
    ArrowDownAction() => 'Down arrow',
    HomeAction() => 'Home',
    EndAction() => 'End',
    PageUpAction() => 'Page up',
    PageDownAction() => 'Page down',
    NoopAction() => 'No action',
    CustomAction(:final id) => id,
    TabAction() => 'Tab',
    SelectAllAction() => 'Select all',
    UndoAction() => 'Undo',
    RedoAction() => 'Redo',
    ClearAction() => 'Clear',
    DismissKeyboardAction() => 'Dismiss keyboard',
    OpenPanelAction(:final panelId) => 'Open $panelId panel',
    ClosePanelAction() => 'Close panel',
    MacroAction(:final value) => value,
    MacroSequenceAction(:final actions) =>
      actions
          .map((a) => a is CharacterAction ? a.value : a.defaultSemanticLabel)
          .where((s) => s.isNotEmpty)
          .join(' '),
  };
}

/// Inserts a character string.
@immutable
final class CharacterAction extends KeyboardAction {
  const CharacterAction._(this.value);

  /// The character to insert.
  final String value;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CharacterAction && other.value == value;

  @override
  int get hashCode => value.hashCode;
}

/// Deletes the previous character.
final class BackspaceAction extends KeyboardAction {
  const BackspaceAction._();
}

/// Deletes the previous word.
final class DeleteWordAction extends KeyboardAction {
  const DeleteWordAction._();
}

/// Inserts a newline.
final class EnterAction extends KeyboardAction {
  const EnterAction._();
}

/// Inserts a space.
final class SpaceAction extends KeyboardAction {
  const SpaceAction._();
}

/// Toggles shift state.
final class ShiftAction extends KeyboardAction {
  const ShiftAction._();
}

/// Toggles caps lock.
final class CapsLockAction extends KeyboardAction {
  const CapsLockAction._();
}

/// Switches to a named layer persistently.
@immutable
final class LayerToAction extends KeyboardAction {
  const LayerToAction._(this.layerName);

  /// The target layer name.
  final String layerName;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is LayerToAction && other.layerName == layerName;

  @override
  int get hashCode => layerName.hashCode;
}

/// Switches to a named layer while held.
@immutable
final class LayerMomentaryAction extends KeyboardAction {
  const LayerMomentaryAction._(this.layerName);

  /// The target layer name.
  final String layerName;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is LayerMomentaryAction && other.layerName == layerName;

  @override
  int get hashCode => layerName.hashCode;
}

/// Toggles an overlay layer on or off on the active layer stack.
@immutable
final class LayerToggleAction extends KeyboardAction {
  const LayerToggleAction._(this.layerName);

  /// The target layer name.
  final String layerName;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is LayerToggleAction && other.layerName == layerName;

  @override
  int get hashCode => layerName.hashCode;
}

/// Activates a one-shot sticky layer consumed after the next key press.
@immutable
final class LayerStickyAction extends KeyboardAction {
  const LayerStickyAction._(this.layerName);

  /// The target layer name.
  final String layerName;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is LayerStickyAction && other.layerName == layerName;

  @override
  int get hashCode => layerName.hashCode;
}

/// Falls through to the underlying active layer at the same slot (`&trans`).
final class TransparentAction extends KeyboardAction {
  const TransparentAction._();
}

/// Dual-role hold-tap action performing [tap] on tap and [hold] when held.
@immutable
final class HoldTapAction extends KeyboardAction {
  const HoldTapAction._({
    required this.tap,
    required this.hold,
    this.tappingTerm,
  });

  HoldTapAction._layerTap(String layerName, this.tap, {this.tappingTerm})
    : hold = LayerMomentaryAction._(layerName);

  HoldTapAction._modTap(ModifierType modifier, this.tap, {this.tappingTerm})
    : hold = ModifierAction._(modifier);

  /// Action dispatched when the key is released before [tappingTerm].
  final KeyboardAction tap;

  /// Action activated when the key is held past [tappingTerm].
  final KeyboardAction hold;

  /// Optional per-key override for the controller's tapping term.
  final Duration? tappingTerm;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is HoldTapAction &&
          other.tap == tap &&
          other.hold == hold &&
          other.tappingTerm == tappingTerm;

  @override
  int get hashCode => Object.hash(tap, hold, tappingTerm);
}

/// Does nothing.
final class NoopAction extends KeyboardAction {
  const NoopAction._();
}

/// Moves the cursor left.
final class ArrowLeftAction extends KeyboardAction {
  const ArrowLeftAction._();
}

/// Moves the cursor right.
final class ArrowRightAction extends KeyboardAction {
  const ArrowRightAction._();
}

/// Moves the cursor up.
final class ArrowUpAction extends KeyboardAction {
  const ArrowUpAction._();
}

/// Moves the cursor down.
final class ArrowDownAction extends KeyboardAction {
  const ArrowDownAction._();
}

/// Moves the cursor to the beginning of the line.
final class HomeAction extends KeyboardAction {
  const HomeAction._();
}

/// Moves the cursor to the end of the line.
final class EndAction extends KeyboardAction {
  const EndAction._();
}

/// Moves the cursor up one page.
final class PageUpAction extends KeyboardAction {
  const PageUpAction._();
}

/// Moves the cursor down one page.
final class PageDownAction extends KeyboardAction {
  const PageDownAction._();
}

/// Types of modifier keys.
enum ModifierType {
  /// Control key.
  ctrl,

  /// Alt (Option) key.
  alt,

  /// Meta (Command/Windows) key.
  meta,

  /// Shift key.
  shift,
}

/// A modifier key action (Ctrl, Alt, Meta, Shift).
///
/// When active, the controller tracks these in its `activeModifiers` set.
@immutable
final class ModifierAction extends KeyboardAction {
  const ModifierAction._(this.type);

  /// The modifier type.
  final ModifierType type;

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is ModifierAction && other.type == type;

  @override
  int get hashCode => type.hashCode;
}

/// A user-defined custom action identified by [id].
///
/// The controller emits a keyboard event with this action intact; consumers
/// should inspect [id] and handle it accordingly. The optional [data] map can
/// carry arbitrary key-value pairs for the handler.
@immutable
final class CustomAction extends KeyboardAction {
  const CustomAction._(this.id, {this.data});

  /// Says which action this is, such as `copy` or `paste`.
  final String id;

  /// Anything else the handler needs.
  final Map<String, Object?>? data;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CustomAction &&
          other.id == id &&
          const DeepCollectionEquality().equals(other.data, data);

  @override
  int get hashCode =>
      Object.hash(id, const DeepCollectionEquality().hash(data));
}

/// Inserts a tab character.
final class TabAction extends KeyboardAction {
  const TabAction._();
}

/// Reverts the last text edit.
final class UndoAction extends KeyboardAction {
  const UndoAction._();
}

/// Restores the last undone text edit.
final class RedoAction extends KeyboardAction {
  const RedoAction._();
}

/// Selects all text.
final class SelectAllAction extends KeyboardAction {
  const SelectAllAction._();
}

/// Clears all text.
final class ClearAction extends KeyboardAction {
  const ClearAction._();
}

/// Dismisses the keyboard.
///
/// Named `DismissKeyboardAction` rather than `DismissAction` to avoid a name
/// clash with Flutter's `DismissAction` widget from `widgets.dart`.
final class DismissKeyboardAction extends KeyboardAction {
  const DismissKeyboardAction._();
}

/// Opens the panel named [panelId].
///
/// The controller applies it to its panel stack, so a key or toolbar item that
/// carries it needs no host code.
@immutable
final class OpenPanelAction extends KeyboardAction {
  const OpenPanelAction._(this.panelId);

  /// The id of the panel in `LayeredKeyboard.panels`.
  final String panelId;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is OpenPanelAction && other.panelId == panelId;

  @override
  int get hashCode => panelId.hashCode;
}

/// Closes the panel on top.
final class ClosePanelAction extends KeyboardAction {
  const ClosePanelAction._();
}

/// Inserts a multi-character string.
@immutable
final class MacroAction extends KeyboardAction {
  const MacroAction._(this.value);

  /// The string to insert.
  final String value;

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is MacroAction && other.value == value;

  @override
  int get hashCode => value.hashCode;
}

/// Executes an ordered sequence of [KeyboardAction]s as a single macro.
@immutable
final class MacroSequenceAction extends KeyboardAction {
  const MacroSequenceAction._(this.actions);

  /// Ordered actions executed when this macro runs.
  final List<KeyboardAction> actions;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MacroSequenceAction &&
          const ListEquality<KeyboardAction>().equals(other.actions, actions);

  @override
  int get hashCode => const ListEquality<KeyboardAction>().hash(actions);
}
