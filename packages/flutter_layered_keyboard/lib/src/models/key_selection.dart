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
final class KeySelection {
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
    this.groupId,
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

  /// The id of the key group this slot belongs to, or null for a slot in
  /// no group.
  final String? groupId;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is KeySelection &&
          other.slotId == slotId &&
          other.layerName == layerName &&
          other.binding == binding &&
          other.isSensor == isSensor &&
          other.sensorBinding == sensorBinding &&
          other.bounds == bounds &&
          other.groupId == groupId;

  @override
  int get hashCode => Object.hash(
    slotId,
    layerName,
    binding,
    isSensor,
    sensorBinding,
    bounds,
    groupId,
  );

  @override
  String toString() =>
      'KeySelection(slotId: $slotId, layerName: $layerName, '
      'isSensor: $isSensor, bounds: $bounds'
      '${groupId == null ? '' : ', groupId: $groupId'})';
}

/// One key group that was selected in `KeyboardInteraction.select` mode
/// by long pressing one of its members.
///
/// The host receives it from `LayeredKeyboard.onGroupSelected` (or the
/// same parameter on `LayeredKeyboardInput`, `LayeredKeyboardOverlay`
/// and `KeymapView`) and decides what being selected means.
@immutable
final class KeyGroupSelection {
  /// Creates a selection of the group [groupId] on [layerName].
  ///
  /// [memberIds] are the group's members in declaration order, and
  /// [bounds] is the plate's axis-aligned bounds in body coordinates.
  const KeyGroupSelection({
    required this.groupId,
    required this.layerName,
    required this.memberIds,
    required this.bounds,
  });

  /// The id of the selected key group.
  final String groupId;

  /// The layer the keyboard showed when the group was selected.
  final String layerName;

  /// The member key ids, in declaration order.
  final List<String> memberIds;

  /// The plate's axis-aligned bounds in body coordinates, or of the
  /// turned group frame when it has no plate.
  final Rect bounds;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is KeyGroupSelection &&
          other.groupId == groupId &&
          other.layerName == layerName &&
          listEquals(other.memberIds, memberIds) &&
          other.bounds == bounds;

  @override
  int get hashCode =>
      Object.hash(groupId, layerName, Object.hashAll(memberIds), bounds);

  @override
  String toString() =>
      'KeyGroupSelection(groupId: $groupId, layerName: $layerName, '
      'memberIds: $memberIds, bounds: $bounds)';
}
