import 'package:flutter/foundation.dart';

import 'key_binding.dart';
import 'keyboard_action.dart';

/// The slot of the key that [name] names in [bindings], or null when no key
/// there has that name.
///
/// A name is a slot id, else a key's own [KeyBinding.fallThroughId], else the
/// character a key types. The first match in that order counts.
///
/// Internal: not exported from the main library.
@internal
String? slotOfKeyNamed(String name, Map<String, KeyBinding> bindings) {
  if (bindings.containsKey(name)) return name;
  for (final MapEntry(key: slot, value: key) in bindings.entries) {
    if (key.fallThroughId == name) return slot;
  }
  for (final MapEntry(key: slot, value: key) in bindings.entries) {
    if (key.action case CharacterAction(
      :final character,
    ) when character == name) {
      return slot;
    }
  }
  return null;
}
