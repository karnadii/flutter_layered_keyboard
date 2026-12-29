import 'package:flutter/foundation.dart';

import '../copy_with.dart';
import 'key_binding.dart';

/// A set of keys that act as one when pressed together, as ZMK combos do.
///
/// Pressing every key of [keyIds] within [timeout] fires [binding] once,
/// instead of the keys' own actions. The keys may be pressed in any order.
///
/// ```dart
/// const combo = KeyCombo(
///   // The keys that type f and j, wherever the layer has them.
///   keyIds: {'f', 'j'},
///   binding: KeyBinding(
///     action: KeyboardAction.dismissKeyboard(),
///     label: 'esc',
///   ),
/// );
/// ```
///
/// With [layerNames] the combo only works while one of those layers is
/// active. [requirePriorIdle] keeps it from firing in the middle of fast
/// typing, and [slowRelease] keeps its action held until every key of the
/// combo is released.
@immutable
final class KeyCombo {
  /// Creates a combo of [keyIds] that fires [binding].
  ///
  /// [keyIds] name at least two keys. [timeout] is the longest time between the
  /// first and the last key press of the combo, counted from the first one.
  const KeyCombo({
    required this.keyIds,
    required this.binding,
    this.timeout = const Duration(milliseconds: 50),
    this.layerNames,
    this.requirePriorIdle,
    this.slowRelease = false,
  });

  /// The keys that must be pressed together.
  ///
  /// Each is a slot id of the layout, else a key's own
  /// [KeyBinding.fallThroughId], else the character it types, such as `'f'`.
  /// The first match in that order counts, on the layer that is shown. A slot
  /// id stays at its place whatever key a layer puts there.
  ///
  /// At least two, as a combo of one key would be that key. A keymap with a
  /// combo that names a key no layer has is rejected.
  final Set<String> keyIds;

  /// What the combo does when it activates.
  ///
  /// Any key does: it may type, switch layers, hold a modifier, run a macro
  /// or a behaviour, drive a device, or be a hold-tap.
  final KeyBinding binding;

  /// The longest time between the first and the last key press of the combo.
  ///
  /// The window starts at the first key down and runs until [binding] fires;
  /// a key that arrives after it is typed normally.
  final Duration timeout;

  /// The layers where this combo is active, or null for every layer.
  ///
  /// It is active while any one of them is active.
  final Set<String>? layerNames;

  /// The idle time required before the combo's first key may start it.
  ///
  /// It is ZMK's `require-prior-idle-ms`: with a value, the combo is
  /// suppressed when another key was pressed less than that ago, so rolling
  /// over the keys while typing does not fire it by accident. Null needs no
  /// idle time.
  final Duration? requirePriorIdle;

  /// Whether the combo stays held until every one of its keys is released.
  ///
  /// False releases [binding] on the first key release, as a single key would.
  /// True keeps it held while any key of the combo is still down, so a held
  /// modifier or layer lasts until the last one lifts.
  final bool slowRelease;

  /// A copy with the given fields replaced.
  ///
  /// A field left out keeps its value, and null clears one that may be null.
  KeyCombo Function({
    Set<String> keyIds,
    KeyBinding binding,
    Duration timeout,
    Set<String>? layerNames,
    Duration? requirePriorIdle,
    bool slowRelease,
  })
  get copyWith => _copyWith;

  KeyCombo _copyWith({
    Object? keyIds = unset,
    Object? binding = unset,
    Object? timeout = unset,
    Object? layerNames = unset,
    Object? requirePriorIdle = unset,
    Object? slowRelease = unset,
  }) {
    return KeyCombo(
      keyIds: given(keyIds, this.keyIds),
      binding: given(binding, this.binding),
      timeout: given(timeout, this.timeout),
      layerNames: given(layerNames, this.layerNames),
      requirePriorIdle: given(requirePriorIdle, this.requirePriorIdle),
      slowRelease: given(slowRelease, this.slowRelease),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is KeyCombo &&
          other.binding == binding &&
          other.timeout == timeout &&
          setEquals(other.keyIds, keyIds) &&
          setEquals(other.layerNames, layerNames) &&
          other.requirePriorIdle == requirePriorIdle &&
          other.slowRelease == slowRelease;

  @override
  int get hashCode => Object.hash(
    binding,
    timeout,
    Object.hashAllUnordered(keyIds),
    layerNames == null ? null : Object.hashAllUnordered(layerNames!),
    requirePriorIdle,
    slowRelease,
  );

  @override
  String toString() {
    final extras = [
      'timeout: $timeout',
      if (layerNames != null) 'layerNames: $layerNames',
      if (requirePriorIdle != null) 'requirePriorIdle: $requirePriorIdle',
      if (slowRelease) 'slowRelease: true',
    ];
    return 'KeyCombo(${keyIds.join(' + ')} -> ${binding.action}, '
        '${extras.join(', ')})';
  }
}
