import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import 'key_binding.dart';
import 'sensor_binding.dart';

/// One slot of a keyboard that was selected in
/// `KeyboardInteraction.select` mode.
///
/// The host receives it from `LayeredKeyboard.onKeySelected` (or the
/// same parameter on `LayeredKeyboardInput` and
/// `LayeredKeyboardOverlay`) and decides what being selected means:
/// assigning a new binding to the slot is the editor's own work.
@immutable
class KeySelection {
  /// Creates a selection of the slot [slotId] on [layerName].
  ///
  /// [bounds] is the slot's bounds in the keyboard's coordinates, so
  /// a popover can be placed next to it. For a standalone key with no
  /// layout geometry it is the key's own rect from its top-left.
  const KeySelection({
    required this.slotId,
    required this.layerName,
    required this.bounds,
    this.binding,
    this.isSensor = false,
    this.sensorBinding,
  });

  /// The id of the slot that was selected: a key slot id, or a sensor
  /// id when [isSensor] is true.
  final String slotId;

  /// The layer the keyboard showed when the slot was selected.
  final String layerName;

  /// The key in the slot, resolved on [layerName].
  ///
  /// Null for an empty slot and for a sensor: an editor can assign a
  /// binding to an empty slot just the same.
  final KeyBinding? binding;

  /// Whether the slot is a sensor slot.
  final bool isSensor;

  /// What the sensor does on [layerName], when [isSensor] is true.
  final SensorBinding? sensorBinding;

  /// The slot's bounds in the keyboard's coordinates.
  final Rect bounds;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is KeySelection &&
          other.slotId == slotId &&
          other.layerName == layerName &&
          other.binding == binding &&
          other.isSensor == isSensor &&
          other.sensorBinding == sensorBinding &&
          other.bounds == bounds;

  @override
  int get hashCode =>
      Object.hash(slotId, layerName, binding, isSensor, sensorBinding, bounds);

  @override
  String toString() =>
      'KeySelection(slotId: $slotId, layerName: $layerName, '
      'isSensor: $isSensor, bounds: $bounds)';
}
