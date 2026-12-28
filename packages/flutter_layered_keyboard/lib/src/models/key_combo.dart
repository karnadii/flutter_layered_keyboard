import 'package:flutter/foundation.dart';

import 'key_binding.dart';

/// A set of keys that act as one when pressed together, as ZMK combos do.
///
/// Pressing every key of [keyIds] within [timeout] fires [binding] once,
/// instead of the keys' own actions. The keys may be pressed in any order.
///
/// ```dart
/// const combo = KeyCombo(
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
  /// [keyIds] are slot ids, and must hold at least two keys. [timeout] is the
  /// longest time between the first and the last key press of the combo,
  /// counted from the first one.
  const KeyCombo({
    required this.keyIds,
    required this.binding,
    this.timeout = const Duration(milliseconds: 50),
    this.layerNames,
    this.requirePriorIdle,
    this.slowRelease = false,
  });

  /// The slot ids of the keys that must be pressed together.
  ///
  /// At least two, as a combo of one key would be that key.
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

  /// The value [copyWith] reads as "keep the current one" for nullable
  /// fields, so passing null can clear them.
  static const Object _unset = Object();

  /// A copy with the given fields replaced.
  ///
  /// Null arguments keep the current value, except [layerNames] and
  /// [requirePriorIdle]: they can be cleared by passing null, since their
  /// current value might be null too.
  KeyCombo copyWith({
    Set<String>? keyIds,
    KeyBinding? binding,
    Duration? timeout,
    Object? layerNames = _unset,
    Object? requirePriorIdle = _unset,
    bool? slowRelease,
  }) {
    return KeyCombo(
      keyIds: keyIds ?? this.keyIds,
      binding: binding ?? this.binding,
      timeout: timeout ?? this.timeout,
      layerNames: identical(layerNames, _unset)
          ? this.layerNames
          : layerNames as Set<String>?,
      requirePriorIdle: identical(requirePriorIdle, _unset)
          ? this.requirePriorIdle
          : requirePriorIdle as Duration?,
      slowRelease: slowRelease ?? this.slowRelease,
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
