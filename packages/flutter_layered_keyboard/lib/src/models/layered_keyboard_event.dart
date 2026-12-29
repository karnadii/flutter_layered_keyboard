import 'package:collection/collection.dart';
import 'package:flutter/foundation.dart';

import 'key_alternate.dart';
import 'key_binding.dart';
import 'keyboard_action.dart';

/// What happened to a key.
///
/// A minor release may add values: end a `switch` with a default case.
enum LayeredKeyboardEventType {
  /// The key went down.
  keyDown,

  /// The key came up.
  keyUp,

  /// The key was tapped. This is the event that types.
  keyTap,

  /// A key without alternates was long-pressed.
  ///
  /// It comes when the key lifts, and [keyTap] follows it. A [CustomAction] key
  /// sends only this, which tells its long press apart from a tap. So does a
  /// one-shot modifier. Keys whose hold already means something, such as Space,
  /// Backspace, Shift and layer keys, don't send it. Lifting outside the
  /// alternates of a key that has them sends neither.
  keyLongPress,

  /// A held key repeated.
  ///
  /// Treat it as another instance of the key's action. Unlike [keyTap] it never
  /// changes Shift, Caps Lock or modifiers.
  keyRepeat,
}

/// One thing that happened to one key, with the keyboard state at that moment.
///
/// Receive events with `LayeredKeyboardController.addKeyEventListener` and act
/// on [effectiveAction].
@immutable
final class LayeredKeyboardEvent {
  /// Creates an event.
  const LayeredKeyboardEvent({
    required this.type,
    required this.binding,
    required this.layerName,
    this.character,
    this.isShifted = false,
    this.isCapsLocked = false,
    this.modifiers = const {},
    this.alternate,
    this.actionOverride,
    this.time,
  });

  /// What happened.
  final LayeredKeyboardEventType type;

  /// The key it happened to.
  final KeyBinding binding;

  /// The layer on top at that moment.
  final String layerName;

  /// The character the key types, if it types one.
  final String? character;

  /// Whether Shift was on.
  final bool isShifted;

  /// Whether Caps Lock was on.
  final bool isCapsLocked;

  /// The modifiers that were on.
  final Set<ModifierType> modifiers;

  /// The long-press choice that was made, or null.
  final KeyAlternate? alternate;

  /// The action to run when it is not the key's own, as for a hold-tap or a
  /// shifted symbol.
  final KeyboardAction? actionOverride;

  /// When it happened, or null for an event made by hand.
  ///
  /// For a touch it is the time of the touch, also when the app was too busy
  /// to handle it at once, so two events are as far apart as the fingers were.
  /// Only that difference means anything. Events compare equal whatever their
  /// time.
  final DateTime? time;

  /// The action to run for this event: [actionOverride], else the action of
  /// [alternate], else that of [binding].
  ///
  /// Prefer this to `binding.action`, which ignores alternates, Shift and
  /// hold-taps.
  KeyboardAction get effectiveAction =>
      actionOverride ?? alternate?.action ?? binding.action;

  /// Whether this event activates its key: a tap or a repeat.
  ///
  /// Only activations type, run actions and change text, so a listener that
  /// only cares about those can take activations alone. Key-down, key-up and
  /// long-press events are not activations.
  bool get isActivation =>
      type == LayeredKeyboardEventType.keyTap ||
      type == LayeredKeyboardEventType.keyRepeat;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is LayeredKeyboardEvent &&
          other.type == type &&
          other.binding == binding &&
          other.layerName == layerName &&
          other.character == character &&
          other.isShifted == isShifted &&
          other.isCapsLocked == isCapsLocked &&
          const SetEquality<ModifierType>().equals(
            other.modifiers,
            modifiers,
          ) &&
          other.alternate == alternate &&
          other.actionOverride == actionOverride;

  @override
  int get hashCode => Object.hash(
    type,
    binding,
    layerName,
    character,
    isShifted,
    isCapsLocked,
    const SetEquality<ModifierType>().hash(modifiers),
    alternate,
    actionOverride,
  );
}
