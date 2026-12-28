import 'package:flutter/foundation.dart';

import '../models/key_binding.dart';
import '../models/keyboard_action.dart';

/// A round sensor that floats between keys, which are cut to make room for it.
///
/// It suits a pointing stick in the middle of a letters layout: the keys keep
/// their cells, so nothing moves, and only the keycaps around the sensor lose
/// a bite. The sensor sits at the middle of the keys named in [between]: the
/// corner four keys share, or the edge two keys share. A corner suits it best,
/// as an edge puts the whole cut on two keys, close to their labels.
///
/// ```dart
/// KeyboardLayout(
///   'letters',
///   root,
///   floatingSensors: [
///     FloatingSensor(
///       'stick',
///       between: ['g', 'h', 'v', 'b'],
///     ),
///   ],
/// );
/// ```
///
/// Like a sensor slot, it shows the sensor that `Keymap.sensors` names
/// [id]. The keys are cut either way, so without a sensor there is a hole.
@immutable
final class FloatingSensor {
  /// Creates a sensor named [id] in the middle of the keys [between].
  const FloatingSensor(this.id, {required this.between, this.size = 0.55});

  /// The id of the sensor and its sensor.
  final String id;

  /// The keys the sensor sits between.
  ///
  /// It sits on the corner or edge they share, however wide or staggered they
  /// are, or in the middle of the space between keys that do not touch. A
  /// single key has it in its middle.
  ///
  /// The ids are slot ids of the layout. `KeyboardLayer.rows` and
  /// `Keymap.withFloatingSensor` know the keys too, so there a
  /// [String] can also be a key's own id or the character it types, such as
  /// `'g'`. The first match in that order counts.
  ///
  /// The keys must be in the same part of the layout, and not in a scroll
  /// strip.
  final List<String> between;

  /// The diameter, as a fraction of the shorter side of the smallest key cell
  /// in [between].
  final double size;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is FloatingSensor &&
          other.id == id &&
          listEquals(other.between, between) &&
          other.size == size;

  @override
  int get hashCode => Object.hash(id, Object.hashAll(between), size);

  @override
  String toString() => 'FloatingSensor($id, between: $between, size: $size)';
}

/// [sensor] with the keys it sits between named by their slots in [bindings].
///
/// Throws an [ArgumentError] for a name no key has.
@internal
FloatingSensor bindFloatingSensor(
  FloatingSensor sensor,
  Map<String, KeyBinding> bindings,
) {
  String slotOf(String name) {
    if (bindings.containsKey(name)) return name;
    for (final MapEntry(key: slot, value: key) in bindings.entries) {
      if (key.fallThroughId == name) return slot;
    }
    for (final MapEntry(key: slot, value: key) in bindings.entries) {
      if (key.action case CharacterAction(
        character: final value,
      ) when value == name) {
        return slot;
      }
    }
    throw ArgumentError.value(
      name,
      'between',
      'Floating sensor "${sensor.id}" names a key there is none of',
    );
  }

  return FloatingSensor(
    sensor.id,
    between: [for (final name in sensor.between) slotOf(name)],
    size: sensor.size,
  );
}
