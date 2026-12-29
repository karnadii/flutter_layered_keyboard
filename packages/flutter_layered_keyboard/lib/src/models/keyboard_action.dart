import 'package:collection/collection.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show IconData;
import 'package:meta/meta.dart' show experimental;

import '../behaviors/key_behavior.dart';
import '../devices/gamepad_button.dart';
import '../devices/device_output.dart';
import '../devices/emulated_key.dart';
import '../devices/mouse_button.dart';
import '../devices/engines/hat_switch_composer.dart';

/// How a [KeyboardAction.holdTap] key decides between its tap and hold
/// actions while undecided.
///
/// A minor release may add values: end a `switch` with a default case.
enum HoldTapFlavor {
  /// Time only: the hold activates when [HoldTapAction.tappingTerm] expires,
  /// as firmware's default mode does. A second key pressed inside the term
  /// is not affected by the undecided key.
  tapPreferred,

  /// Interruption: pressing another key while the hold-tap is undecided
  /// activates the hold first, so that press sees the layer or modifier
  /// held. On a touch keyboard this is what makes a fast two-finger chord
  /// on a layer-tap or mod-tap key land on the held side.
  holdPreferred,
}

/// What a key does.
///
/// The layer, hold-tap and macro actions follow the behaviors of ZMK keyboard
/// firmware, named here as `&mo`, `&lt` and so on.
///
/// A minor release may add subtypes: end a `switch` with a default case.
@immutable
sealed class KeyboardAction {
  /// Initializes a [KeyboardAction].
  const KeyboardAction();

  /// Inserts a character string into the text output.
  const factory KeyboardAction.character(String character) = CharacterAction._;

  /// Types the next of [characters] each time the key is pressed again, as on
  /// a phone keypad: the first press inserts `characters[0]`, the next
  /// replaces it with the following one, and after the last comes the first.
  ///
  /// The replacement only happens for text input. Where the output is a host,
  /// which cannot take a shown letter back, the key types its last character
  /// instead.
  const factory KeyboardAction.multiTap(List<String> characters) =
      MultiTapAction._;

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

  /// Dual-function key performing [tap] on short press and [hold] when held.
  ///
  /// The decision waits out [tappingTerm] (or the controller's default), or
  /// less when [flavor] is [HoldTapFlavor.holdPreferred] and another key is
  /// pressed first. When [requirePriorIdle] is set and another key was
  /// pressed more recently than that, the key always taps: fast rolling
  /// typing past a dual-function key cannot strand a layer or modifier.
  ///
  /// This one action covers ZMK's layer-tap (`&lt`, written "layer-tap"):
  /// tap types, hold shows a layer until the key is released.
  ///
  /// ```dart
  /// KeyboardAction.holdTap(
  ///   tap: KeyboardAction.space(),
  ///   hold: KeyboardAction.layerMomentary('nav'),
  /// )
  /// ```
  ///
  /// It also covers ZMK's mod-tap (`&mt`, written "mod-tap"): tap types,
  /// hold keeps a modifier down until the key is released.
  ///
  /// ```dart
  /// KeyboardAction.holdTap(
  ///   tap: KeyboardAction.tab(),
  ///   hold: KeyboardAction.modifier(ModifierType.ctrl),
  /// )
  /// ```
  const factory KeyboardAction.holdTap({
    required KeyboardAction tap,
    required KeyboardAction hold,
    Duration? tappingTerm,
    HoldTapFlavor? flavor,
    Duration? requirePriorIdle,
  }) = HoldTapAction._;

  /// Runs [behavior] for the press, letting it decide over time what the
  /// press means.
  ///
  /// The behaviour receives the press, its release, other keys pressed
  /// meanwhile and its own timers, and emits the actions it chooses through
  /// its context. A behaviour action works anywhere an action does — a key,
  /// an alternate, a toolbar item, a radial menu item and a sensor's press
  /// key — but not inside a macro, a hold-tap or the actions another
  /// behaviour emits, because those would nest timelines. `Keymap.validate`
  /// rejects those, and the context rejects a behaviour action emitted at
  /// runtime.
  const factory KeyboardAction.behavior(KeyBehavior behavior) =
      BehaviorAction._;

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

  /// A one-shot modifier (QMK `OSM`): held, it acts as the modifier;
  /// tapped, it arms the modifier for the next content key and then
  /// lets go. [timeout] disarms an unused arm; tapping
  /// [tapToggleCount] times in quick succession latches it until tapped
  /// again. One-handed chords and switch access want exactly this.
  const factory KeyboardAction.oneShotModifier(
    ModifierType type, {
    Duration? timeout,
    int? tapToggleCount,
  }) = OneShotModifierAction._;

  /// A user-defined custom action identified by [id].
  ///
  /// Builds a [NamedCustomAction]. The controller emits an event with this
  /// action intact; the consumer is responsible for handling it. Use [data]
  /// to attach an arbitrary payload. For an action of your own type, subclass
  /// [CustomAction] instead.
  const factory KeyboardAction.custom(String id, {Map<String, Object?>? data}) =
      NamedCustomAction._;

  /// Inserts a tab character.
  const factory KeyboardAction.tab() = TabAction._;

  /// Selects all text.
  const factory KeyboardAction.selectAll() = SelectAllAction._;

  /// Reverts the last text edit.
  ///
  /// The text pipeline applies this through an `UndoHistoryController`.
  const factory KeyboardAction.undo() = UndoAction._;

  /// Restores the last undone text edit.
  ///
  /// The text pipeline applies this through an `UndoHistoryController`.
  const factory KeyboardAction.redo() = RedoAction._;

  /// Cuts the selected text to the system clipboard, deleting it from the
  /// field. Does nothing without a selection or in an obscured field.
  const factory KeyboardAction.cut() = CutAction._;

  /// Copies the selected text to the system clipboard. Does nothing without
  /// a selection or in an obscured field.
  const factory KeyboardAction.copy() = CopyAction._;

  /// Pastes the system clipboard's text in place of the selection.
  const factory KeyboardAction.paste() = PasteAction._;

  /// Clears all text.
  const factory KeyboardAction.clear() = ClearAction._;

  /// Asks to close the keyboard. Your code decides how.
  const factory KeyboardAction.dismissKeyboard() = DismissKeyboardAction._;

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

  /// Waits [duration] between macro steps.
  ///
  /// On the text path a delay does nothing: text edits are one batch, and
  /// waiting would only add latency. On the emulated-device path it paces
  /// the steps, so a sequence can give the host a moment to settle between
  /// a chord and the key that follows it.
  const factory KeyboardAction.delay(Duration duration) = DelayAction._;

  /// Presses a physical key while the action is held.
  ///
  /// [key] is a HID usage, such as [PhysicalKeyboardKey.keyA] or one of the
  /// [ConsumerKeys] and [SystemKeys] aliases. The controller validates it
  /// like any key.
  @experimental
  const factory KeyboardAction.deviceKey(PhysicalKeyboardKey key) =
      DeviceKeyAction._;

  /// Presses [keys] together while the action is held.
  ///
  /// They go down in list order and up in reverse order, so `[Ctrl, C]` is
  /// held as Ctrl+C. A tap holds them for the controller's
  /// `minimumTapDuration`.
  @experimental
  const factory KeyboardAction.deviceKeyChord(List<PhysicalKeyboardKey> keys) =
      DeviceKeyChordAction._;

  /// Presses a mouse button while the action is held.
  ///
  /// Needs a mouse in the controller's [DeviceOutput].
  @experimental
  const factory KeyboardAction.mouseButton(MouseButton button) =
      MouseButtonAction._;

  /// Presses a gamepad button while the action is held.
  ///
  /// Needs a gamepad in the controller's [DeviceOutput].
  @experimental
  const factory KeyboardAction.gamepadButton(GamepadButton button) =
      GamepadButtonAction._;

  /// Presses a D-pad direction while the action is held, feeding the hat.
  ///
  /// Needs a gamepad in the controller's [DeviceOutput].
  @experimental
  const factory KeyboardAction.gamepadDPad(DPadDirection direction) =
      GamepadDPadAction._;

  /// Clicks the touchpad button while the action is held.
  ///
  /// With no touchpad but a mouse, it presses the left mouse button instead.
  @experimental
  const factory KeyboardAction.touchpadClick() = TouchpadClickAction._;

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
    CharacterAction(character: final value) => value,
    MultiTapAction(:final characters) =>
      characters.isEmpty ? '' : characters.last,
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
    OneShotModifierAction(:final type) => switch (type) {
      ModifierType.ctrl => 'Ctrl',
      ModifierType.alt => 'Alt',
      ModifierType.meta => 'Meta',
      ModifierType.shift => 'Shift',
    },
    DelayAction() => '',
    LayerToAction(:final layerName) => layerName,
    LayerMomentaryAction(:final layerName) => layerName,
    LayerToggleAction(:final layerName) => layerName,
    LayerStickyAction(:final layerName) => layerName,
    TransparentAction() => '',
    HoldTapAction(:final tap) => tap.defaultLabel,
    BehaviorAction() => '',
    ArrowLeftAction() => '←',
    ArrowRightAction() => '→',
    ArrowUpAction() => '↑',
    ArrowDownAction() => '↓',
    HomeAction() => 'Home',
    EndAction() => 'End',
    PageUpAction() => 'PgUp',
    PageDownAction() => 'PgDn',
    NoopAction() => '',
    CustomAction(:final label, :final semanticLabel) =>
      label ?? semanticLabel ?? '',
    TabAction() => '⇥',
    SelectAllAction() => 'Sel All',
    UndoAction() => '↶',
    RedoAction() => '↷',
    CutAction() => 'Cut',
    CopyAction() => 'Copy',
    PasteAction() => 'Paste',
    ClearAction() => 'Clear',
    DismissKeyboardAction() => 'Dismiss',
    OpenPanelAction(:final panelId) => panelId,
    ClosePanelAction() => 'Close',
    MacroAction(:final value) => value,
    MacroSequenceAction(:final actions) =>
      actions
          .map((a) => a is CharacterAction ? a.character : a.defaultLabel)
          .join(),
    DeviceKeyAction(:final key) => emulatedKeyLabel(key)?.label ?? 'Key',
    DeviceKeyChordAction(:final keys) =>
      keys.map((key) => emulatedKeyLabel(key)?.label ?? '?').join('+'),
    MouseButtonAction(:final button) => _mouseButtonLabel(button),
    GamepadButtonAction(:final button) => _gamepadButtonLabel(button),
    GamepadDPadAction(:final direction) => _dPadLabel(direction),
    TouchpadClickAction() => 'Click',
    UnlistedKeyboardAction() => throw StateError('Never made.'),
  };

  /// The English name screen readers say, such as `Backspace` where
  /// [defaultLabel] is `⌫`.
  String get defaultSemanticLabel => switch (this) {
    CharacterAction(character: final value) => value,
    MultiTapAction(:final characters) =>
      characters.isEmpty ? '' : characters.last,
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
    OneShotModifierAction(:final type) => switch (type) {
      ModifierType.ctrl => 'One-shot Control',
      ModifierType.alt => 'One-shot Alt',
      ModifierType.meta => 'One-shot Meta',
      ModifierType.shift => 'One-shot Shift',
    },
    DelayAction() => 'Wait',
    LayerToAction(:final layerName) => 'Switch to $layerName layer',
    LayerMomentaryAction(:final layerName) => 'Hold $layerName layer',
    LayerToggleAction(:final layerName) => 'Toggle $layerName layer',
    LayerStickyAction(:final layerName) => 'Sticky $layerName layer',
    TransparentAction() => '',
    HoldTapAction(:final tap) => tap.defaultSemanticLabel,
    BehaviorAction(:final behavior) => behavior.semanticLabel ?? '',
    ArrowLeftAction() => 'Left arrow',
    ArrowRightAction() => 'Right arrow',
    ArrowUpAction() => 'Up arrow',
    ArrowDownAction() => 'Down arrow',
    HomeAction() => 'Home',
    EndAction() => 'End',
    PageUpAction() => 'Page up',
    PageDownAction() => 'Page down',
    NoopAction() => 'No action',
    CustomAction(:final semanticLabel, :final label) =>
      semanticLabel ?? label ?? '',
    TabAction() => 'Tab',
    SelectAllAction() => 'Select all',
    UndoAction() => 'Undo',
    RedoAction() => 'Redo',
    CutAction() => 'Cut',
    CopyAction() => 'Copy',
    PasteAction() => 'Paste',
    ClearAction() => 'Clear',
    DismissKeyboardAction() => 'Dismiss keyboard',
    OpenPanelAction(:final panelId) => 'Open $panelId panel',
    ClosePanelAction() => 'Close panel',
    MacroAction(:final value) => value,
    MacroSequenceAction(:final actions) =>
      actions
          .map(
            (a) => a is CharacterAction ? a.character : a.defaultSemanticLabel,
          )
          .where((s) => s.isNotEmpty)
          .join(' '),
    DeviceKeyAction(:final key) => emulatedKeyLabel(key)?.spokenLabel ?? 'Key',
    DeviceKeyChordAction(:final keys) =>
      keys
          .map((key) => emulatedKeyLabel(key)?.spokenLabel ?? 'Key')
          .join(' plus '),
    MouseButtonAction(:final button) => switch (button) {
      MouseButton.left => 'Left click',
      MouseButton.right => 'Right click',
      MouseButton.middle => 'Middle click',
      MouseButton.back => 'Back button',
      MouseButton.forward => 'Forward button',
    },
    GamepadButtonAction(:final button) =>
      'Gamepad ${_gamepadButtonLabel(button)}',
    GamepadDPadAction(:final direction) => 'D-pad ${direction.name}',
    TouchpadClickAction() => 'Touchpad click',
    UnlistedKeyboardAction() => throw StateError('Never made.'),
  };
}

/// Stands for every [KeyboardAction] a later minor release may add.
///
/// It is never made and not exported, so a `switch` outside this package
/// can't name it and the compiler asks for a default case there. Inside the
/// package a `switch` names it, and the compiler goes on listing the places
/// that a new action has to be handled in.
@internal
abstract final class UnlistedKeyboardAction extends KeyboardAction {
  const UnlistedKeyboardAction._();
}

String _mouseButtonLabel(MouseButton button) => switch (button) {
  MouseButton.left => 'L Click',
  MouseButton.right => 'R Click',
  MouseButton.middle => 'M Click',
  MouseButton.back => 'Back',
  MouseButton.forward => 'Forward',
};

String _gamepadButtonLabel(GamepadButton button) => switch (button) {
  GamepadButton.south => 'South',
  GamepadButton.east => 'East',
  GamepadButton.west => 'West',
  GamepadButton.north => 'North',
  GamepadButton.leftShoulder => 'L1',
  GamepadButton.rightShoulder => 'R1',
  GamepadButton.leftStickPress => 'L3',
  GamepadButton.rightStickPress => 'R3',
  GamepadButton.select => 'Select',
  GamepadButton.start => 'Start',
  GamepadButton.home => 'Home',
  GamepadButton.misc1 => 'M1',
  GamepadButton.misc2 => 'M2',
  GamepadButton.misc3 => 'M3',
  GamepadButton.misc4 => 'M4',
};

String _dPadLabel(DPadDirection direction) => switch (direction) {
  DPadDirection.up => '↑',
  DPadDirection.down => '↓',
  DPadDirection.left => '←',
  DPadDirection.right => '→',
};

/// Inserts a character string.
@immutable
final class CharacterAction extends KeyboardAction {
  const CharacterAction._(this.character);

  /// The character to insert.
  final String character;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CharacterAction && other.character == character;

  @override
  int get hashCode => character.hashCode;
}

/// Types the next of [characters] on each repeated press of the same key.
@immutable
final class MultiTapAction extends KeyboardAction {
  const MultiTapAction._(this.characters);

  /// The characters to cycle through, in press order. Must not be empty.
  final List<String> characters;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MultiTapAction &&
          const ListEquality<String>().equals(other.characters, characters);

  @override
  int get hashCode => const ListEquality<String>().hash(characters);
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
    HoldTapFlavor? flavor,
    this.requirePriorIdle,
  }) : flavor = flavor ?? HoldTapFlavor.tapPreferred;

  /// Action dispatched when the key is released before [tappingTerm].
  final KeyboardAction tap;

  /// Action activated when the key is held past [tappingTerm].
  final KeyboardAction hold;

  /// Optional per-key override for the controller's tapping term.
  final Duration? tappingTerm;

  /// How an interruption by another key decides the press.
  final HoldTapFlavor flavor;

  /// When set, the key taps instead of holding if another key was pressed
  /// less than this long before it (no earlier press counts as idle): a
  /// guard against fast rolling typing.
  final Duration? requirePriorIdle;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is HoldTapAction &&
          other.tap == tap &&
          other.hold == hold &&
          other.tappingTerm == tappingTerm &&
          other.flavor == flavor &&
          other.requirePriorIdle == requirePriorIdle;

  @override
  int get hashCode =>
      Object.hash(tap, hold, tappingTerm, flavor, requirePriorIdle);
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
///
/// A minor release may add values: end a `switch` with a default case.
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

/// A one-shot modifier: see [KeyboardAction.oneShotModifier].
@immutable
final class OneShotModifierAction extends KeyboardAction {
  const OneShotModifierAction._(
    this.type, {
    Duration? timeout,
    int? tapToggleCount,
  }) : timeout = timeout ?? const Duration(seconds: 5),
       tapToggleCount = tapToggleCount ?? 5,
       assert((tapToggleCount ?? 5) > 0, 'tapToggleCount must be positive');

  /// The modifier type.
  final ModifierType type;

  /// How long an unused arm survives before it disarms itself.
  final Duration timeout;

  /// Rapid taps of this key that latch the modifier instead of arming it
  /// for one use. Tapping again while latched turns it off.
  final int tapToggleCount;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is OneShotModifierAction &&
          other.type == type &&
          other.timeout == timeout &&
          other.tapToggleCount == tapToggleCount;

  @override
  int get hashCode => Object.hash(type, timeout, tapToggleCount);
}

/// A wait between macro steps: see [KeyboardAction.delay].
@immutable
final class DelayAction extends KeyboardAction {
  const DelayAction._(this.duration);

  /// How long the wait is.
  final Duration duration;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DelayAction && other.duration == duration;

  @override
  int get hashCode => duration.hashCode;
}

/// Runs a [KeyBehavior] for a press: see [KeyboardAction.behavior].
@immutable
final class BehaviorAction extends KeyboardAction {
  const BehaviorAction._(this.behavior);

  /// The behaviour that decides what the press means.
  final KeyBehavior behavior;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is BehaviorAction && other.behavior == behavior;

  @override
  int get hashCode => behavior.hashCode;
}

/// A user-defined action of a host's own type.
///
/// Subclass it to give an action its own type, presentation and behavior:
///
/// ```dart
/// final class ToggleTorchAction extends CustomAction {
///   const ToggleTorchAction();
///   @override
///   String get semanticLabel => 'Torch';
/// }
/// ```
///
/// A subclass works everywhere an action does: in a `KeyBinding`, a
/// `KeyAlternate`, a [HoldTapAction], a macro, a toolbar item, a radial menu
/// item and every sensor binding. The controller reports it intact through
/// `LayeredKeyboardEvent` and the activation listeners. A subclass with
/// fields overrides `==` and `hashCode` for them, as the other actions do.
///
/// For a quick action named by a string, use `KeyboardAction.custom`, which
/// builds a [NamedCustomAction].
@immutable
abstract base class CustomAction extends KeyboardAction {
  /// Creates a custom action.
  const CustomAction();

  /// What screen readers say for a key with this action, or null to fall
  /// back to [label] and then to nothing.
  String? get semanticLabel => null;

  /// The text a key with this action shows when the binding has no label of
  /// its own, or null for none.
  String? get label => null;

  /// An icon a key with this action shows when the binding has no icon of
  /// its own, or null for none.
  IconData? get icon => null;

  /// Whether holding a key with this action repeats it, like Backspace and
  /// the arrow keys do.
  bool get isRepeatable => false;

  /// Whether this action also goes to the controller's device output: the
  /// output's `handleCustomAction` hears its press and its release, when
  /// the output includes devices.
  bool get isDeviceAction => false;
}

/// A [CustomAction] named by an [id], built by `KeyboardAction.custom`.
///
/// Match it to recognise an action by name:
///
/// ```dart
/// if (event.effectiveAction case NamedCustomAction(id: 'emoji')) {
///   // Open the emoji panel.
/// }
/// ```
@immutable
final class NamedCustomAction extends CustomAction {
  const NamedCustomAction._(this.id, {this.data});

  /// Says which action this is, such as `copy` or `paste`.
  final String id;

  /// Anything else the handler needs.
  final Map<String, Object?>? data;

  @override
  String get semanticLabel => id;

  @override
  String get label => id;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is NamedCustomAction &&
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

/// Cuts the selected text to the system clipboard.
final class CutAction extends KeyboardAction {
  const CutAction._();
}

/// Copies the selected text to the system clipboard.
final class CopyAction extends KeyboardAction {
  const CopyAction._();
}

/// Pastes the system clipboard's text.
final class PasteAction extends KeyboardAction {
  const PasteAction._();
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

/// Presses a physical key while held.
@experimental
@immutable
final class DeviceKeyAction extends KeyboardAction {
  const DeviceKeyAction._(this.key);

  /// The HID usage to press.
  final PhysicalKeyboardKey key;

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is DeviceKeyAction && other.key == key;

  @override
  int get hashCode => key.hashCode;
}

/// Presses several keys together while held.
@experimental
@immutable
final class DeviceKeyChordAction extends KeyboardAction {
  const DeviceKeyChordAction._(this.keys);

  /// The keys, pressed in order and released in reverse.
  final List<PhysicalKeyboardKey> keys;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DeviceKeyChordAction &&
          const ListEquality<PhysicalKeyboardKey>().equals(other.keys, keys);

  @override
  int get hashCode => const ListEquality<PhysicalKeyboardKey>().hash(keys);
}

/// Presses a mouse button while held.
@experimental
@immutable
final class MouseButtonAction extends KeyboardAction {
  const MouseButtonAction._(this.button);

  /// The button to press.
  final MouseButton button;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MouseButtonAction && other.button == button;

  @override
  int get hashCode => button.hashCode;
}

/// Presses a gamepad button while held.
@experimental
@immutable
final class GamepadButtonAction extends KeyboardAction {
  const GamepadButtonAction._(this.button);

  /// The button to press.
  final GamepadButton button;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is GamepadButtonAction && other.button == button;

  @override
  int get hashCode => button.hashCode;
}

/// Presses a D-pad direction while held.
@experimental
@immutable
final class GamepadDPadAction extends KeyboardAction {
  const GamepadDPadAction._(this.direction);

  /// The cardinal to press.
  final DPadDirection direction;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is GamepadDPadAction && other.direction == direction;

  @override
  int get hashCode => direction.hashCode;
}

/// Clicks the touchpad button while held, or the left mouse button.
@experimental
@immutable
final class TouchpadClickAction extends KeyboardAction {
  const TouchpadClickAction._();
}
