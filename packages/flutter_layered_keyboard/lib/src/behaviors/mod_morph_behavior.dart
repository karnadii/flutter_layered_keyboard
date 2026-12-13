import 'package:flutter/foundation.dart' show immutable, setEquals;

import '../models/key_alternate.dart';
import '../models/keyboard_action.dart';
import 'key_behavior.dart';

/// A mod-morph behaviour (ZMK `&mm`): one action normally, another while
/// Shift or a chosen modifier is on.
///
/// The key emits [morphed] when Shift is on (with
/// [shouldMorphWhenShifted]) or any of [modifiers] is active, and [normal]
/// otherwise. With [shouldKeepModifiers] off —
/// the default, as in ZMK — the modifiers that triggered the morph are taken
/// off for the morphed action and put back when the key is released.
///
/// The key's label follows the morphed action while it applies.
///
/// Built only on the main library's public types, like a host's own
/// behaviour.
@immutable
final class ModMorphBehavior extends KeyBehavior {
  /// Creates a morph from [normal] to [morphed].
  const ModMorphBehavior({
    required this.normal,
    required this.morphed,
    this.modifiers = const {},
    this.shouldMorphWhenShifted = true,
    this.shouldKeepModifiers = false,
  });

  /// The action emitted when no morph condition holds.
  final KeyboardAction normal;

  /// The action emitted while Shift or a modifier morphs the key.
  final KeyboardAction morphed;

  /// The modifiers that morph the key besides Shift.
  final Set<ModifierType> modifiers;

  /// Whether Shift alone morphs the key.
  final bool shouldMorphWhenShifted;

  /// Whether the triggering modifiers stay on for the morphed action.
  ///
  /// Off, they are released for it and restored on release, as ZMK does.
  final bool shouldKeepModifiers;

  /// Whether the morph applies in the given Shift and modifier state.
  bool applies({
    required bool isShifted,
    required Set<ModifierType> activeModifiers,
  }) =>
      (shouldMorphWhenShifted && isShifted) ||
      modifiers.any(activeModifiers.contains);

  /// The action emitted in the given Shift and modifier state.
  KeyboardAction resolve({
    required bool isShifted,
    required Set<ModifierType> activeModifiers,
  }) => applies(isShifted: isShifted, activeModifiers: activeModifiers)
      ? morphed
      : normal;

  @override
  KeyBehaviorState createState() => _ModMorphState(this);

  @override
  Iterable<KeyboardAction> get emittedActions => [normal, morphed];

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ModMorphBehavior &&
          other.normal == normal &&
          other.morphed == morphed &&
          setEquals(other.modifiers, modifiers) &&
          other.shouldMorphWhenShifted == shouldMorphWhenShifted &&
          other.shouldKeepModifiers == shouldKeepModifiers;

  @override
  int get hashCode => Object.hash(
    normal,
    morphed,
    Object.hashAllUnordered(modifiers),
    shouldMorphWhenShifted,
    shouldKeepModifiers,
  );
}

final class _ModMorphState extends KeyBehaviorState {
  _ModMorphState(this._behavior);

  final ModMorphBehavior _behavior;
  KeyboardAction? _chosen;
  List<ModifierType> _stripped = [];

  Set<ModifierType> _triggering(KeyBehaviorContext context) => {
    if (_behavior.shouldMorphWhenShifted && context.isShifted)
      ModifierType.shift,
    for (final type in _behavior.modifiers)
      if (context.activeModifiers.contains(type)) type,
  };

  @override
  void onPress(KeyBehaviorContext context) {
    final morphed = _behavior.applies(
      isShifted: context.isShifted,
      activeModifiers: context.activeModifiers,
    );
    final chosen = morphed ? _behavior.morphed : _behavior.normal;
    _chosen = chosen;
    _stripped = morphed && !_behavior.shouldKeepModifiers
        ? _triggering(context).toList()
        : [];
    // A modifier tap toggles it: off for the morphed action, whatever key
    // latched or holds it, and back on in _end.
    for (final type in _stripped) {
      context.tap(KeyboardAction.modifier(type));
    }
    context.press(chosen);
    context.showAlternate(
      KeyAlternate(action: chosen, label: chosen.defaultLabel),
    );
  }

  @override
  void onRelease(KeyBehaviorContext context) => _end(context);

  @override
  void onCancel(KeyBehaviorContext context) => _end(context);

  void _end(KeyBehaviorContext context) {
    final chosen = _chosen;
    if (chosen != null) context.release(chosen);
    for (final type in _stripped.reversed) {
      context.tap(KeyboardAction.modifier(type));
    }
    _stripped = [];
    _chosen = null;
    context.showAlternate(null);
    context.finish();
  }
}
