import 'package:collection/collection.dart';
import 'package:flutter/foundation.dart';

import '../copy_with.dart';
import '../layout/floating_sensor.dart';
import '../layout/key_shape.dart';
import '../layout/keyboard_layout.dart';
import '../layout/layout_node.dart';
import '../layout/rows_layout_builder.dart';
import 'key_binding.dart';
import 'sensor_binding.dart';

/// One layer of a keymap: bindings placed on a layout.
///
/// A layer refers to a [KeyboardLayout] of its keymap by [layoutId], and binds
/// each slot id of that layout to a [KeyBinding]. A slot without a binding is
/// left empty. What the keymap's sensors do on this layer is in
/// [sensorBindings].
///
/// ```dart
/// final letters = KeyboardLayer.rows('letters', [
///   [KeyBinding.character('q'), KeyBinding.character('w')],
///   [KeyBinding.shift(), KeyBinding.space()],
/// ]);
/// ```
@immutable
final class KeyboardLayer {
  /// Creates a layer that shows [bindings] on the layout [layoutId].
  ///
  /// Null [layoutId] shows the keymap's default layout. [sensorBindings] says
  /// what the keymap's sensors do, by sensor id.
  const KeyboardLayer({
    required this.name,
    this.layoutId,
    required this.bindings,
    this.sensorBindings = const {},
    this.showKeyHints = true,
    this.semanticLabel,
  }) : layout = null;

  /// Creates a layer from rows of keys, with a layout built from them.
  ///
  /// Each row becomes one row of the layout, and each entry becomes a slot.
  /// Slots are named by their position, `auto:<row>:<column>` with zero-based
  /// indexes that count gaps, so a transparent key without an id falls
  /// through to the same position of the layer below, as rows did before.
  /// A [KeyBinding] is one unit wide; [RowSpan] sets another width,
  /// [RowSplit] shares one cell between several keys, [RowSensor] puts a sensor
  /// in a key's place and [RowGap] leaves space with no key. The parts of a split are named
  /// `auto:<row>:<column>:<part>`, so the ids of the other keys do not move.
  ///
  /// The binding's own [KeyBinding.fallThroughId] is what a transparent key with an id
  /// matches, wherever the layers place it. Rows may repeat an id, such as a
  /// Shift on each side; the first real key in reading order wins.
  ///
  /// The layout is named after [name]. `Keymap` collects it.
  ///
  /// [pinnedRowCount] keeps that many rows at the bottom, outside the part
  /// that scrolls when the keyboard is too short for it. They share the
  /// layer's bindings, theme, popups and touch ownership with the rest. Zero
  /// pins nothing and builds the same layout as before.
  ///
  /// [floatingSensors] sit between the keys, which they name by character, key
  /// id or slot id. The keymap's sensors with their ids and those of every
  /// [RowSensor] are shown there, and [sensorBindings] says what they do.
  ///
  /// [pressBindings] binds the keys that have no place in the rows, by the id a
  /// sensor gives its `pressKeyId`.
  factory KeyboardLayer.rows(
    String name,
    List<List<RowItem>> rows, {
    int pinnedRowCount = 0,
    List<FloatingSensor> floatingSensors = const [],
    Map<String, SensorBinding> sensorBindings = const {},
    Map<String, KeyBinding> pressBindings = const {},
    bool showKeyHints = true,
    String? semanticLabel,
  }) {
    final built = buildRowsLayout(
      name,
      rows,
      pinnedRowCount: pinnedRowCount,
      floatingSensors: floatingSensors,
    );
    return KeyboardLayer._(
      name: name,
      layoutId: name,
      bindings: {...built.bindings, ...pressBindings},
      sensorBindings: sensorBindings,
      layout: built.layout,
      showKeyHints: showKeyHints,
      semanticLabel: semanticLabel,
    );
  }

  const KeyboardLayer._({
    required this.name,
    required this.layoutId,
    required this.bindings,
    this.sensorBindings = const {},
    required this.layout,
    this.showKeyHints = true,
    this.semanticLabel,
  });

  /// The name keys refer to the layer by.
  final String name;

  /// The id of the layout this layer shows, or null for the keymap's default
  /// layout.
  final String? layoutId;

  /// The key at each slot of the layout, by slot id.
  ///
  /// A slot id without a binding is empty space. It also holds the keys that
  /// sensors press, whose ids have no slot.
  final Map<String, KeyBinding> bindings;

  /// What the keymap's sensors do on this layer, by sensor id.
  ///
  /// A sensor that is missing here does what the next lower active layer says.
  /// [SensorBinding.none] makes it do nothing instead.
  final Map<String, SensorBinding> sensorBindings;

  /// Whether the keys show hints in their corners on this layer.
  ///
  /// Turn it off where alternates would only clutter the keys, as on a layer of
  /// symbols. A long press still offers them, but sliding down no longer types
  /// the first, since nothing on the key says what it would be.
  final bool showKeyHints;

  /// What screen readers call this layer, such as `symbols`, or null for
  /// [name].
  final String? semanticLabel;

  /// The layout a [KeyboardLayer.rows] layer built, or null.
  ///
  /// `Keymap` registers it under [layoutId]. A keymap that provides
  /// its layouts itself leaves this null.
  @internal
  final KeyboardLayout? layout;

  /// A copy with the given fields replaced.
  ///
  /// A field left out keeps its value, and null clears one that may be null.
  ///
  /// Pointing a [KeyboardLayer.rows] layer at another [layoutId] drops the
  /// layout its rows built.
  KeyboardLayer Function({
    String name,
    String? layoutId,
    Map<String, KeyBinding> bindings,
    Map<String, SensorBinding> sensorBindings,
    bool showKeyHints,
    String? semanticLabel,
  })
  get copyWith => _copyWith;

  KeyboardLayer _copyWith({
    Object? name = unset,
    Object? layoutId = unset,
    Object? bindings = unset,
    Object? sensorBindings = unset,
    Object? showKeyHints = unset,
    Object? semanticLabel = unset,
  }) {
    return KeyboardLayer._(
      name: given(name, this.name),
      layoutId: given(layoutId, this.layoutId),
      bindings: given(bindings, this.bindings),
      sensorBindings: given(sensorBindings, this.sensorBindings),
      showKeyHints: given(showKeyHints, this.showKeyHints),
      semanticLabel: given(semanticLabel, this.semanticLabel),
      // The rows layout belongs to the id it was built for.
      layout: given(layoutId, this.layoutId) == this.layoutId ? layout : null,
    );
  }

  /// A copy that shows [layout], which must keep the id and slots it had.
  @internal
  KeyboardLayer withRowsLayout(KeyboardLayout layout) => KeyboardLayer._(
    name: name,
    layoutId: layoutId,
    bindings: bindings,
    sensorBindings: sensorBindings,
    showKeyHints: showKeyHints,
    semanticLabel: semanticLabel,
    layout: layout,
  );

  /// A copy with every key slot of its layout reshaped to [shape].
  ///
  /// The layout keeps its id and slots, so bindings and fall-through by
  /// position are unchanged, and a touch outside a shape goes to the
  /// nearest key as shapes do. A layer without a layout of its own is
  /// returned as it is: reshaping a shared layout would change every
  /// layer showing it.
  @internal
  KeyboardLayer withSlotShape(KeyShape shape) {
    final built = layout;
    if (built == null) return this;
    return withRowsLayout(
      KeyboardLayout.validated(
        built.id,
        _reshapedNode(built.root, shape),
        pinnedRoot: built.pinnedRoot == null
            ? null
            : _reshapedNode(built.pinnedRoot!, shape),
        floatingSensors: built.floatingSensors,
        physicalKeys: built.physicalKeys,
      ),
    );
  }

  static LayoutNode _reshapedNode(LayoutNode node, KeyShape shape) =>
      switch (node) {
        KeySlot(:final id) => KeySlot(id, shape: shape),
        ColumnNode(:final children) => ColumnNode([
          for (final child in children) _reshapedChild(child, shape),
        ]),
        RowNode(:final children) => RowNode([
          for (final child in children) _reshapedChild(child, shape),
        ]),
        _ => node,
      };

  static LayoutChild _reshapedChild(LayoutChild child, KeyShape shape) {
    final node = _reshapedNode(child.node, shape);
    return child.flex != null
        ? LayoutChild.flex(node, child.flex!)
        : LayoutChild.fixed(node, child.units!);
  }

  /// A copy with [binding] at [slotId], or with no binding there when
  /// [binding] is null.
  ///
  /// This is the edit a keymap editor makes on one key. It does not
  /// check [slotId] against the layout: put the layer back with
  /// `Keymap.replaceLayer`, which validates the keymap, so a slot
  /// the layout does not have is rejected there.
  KeyboardLayer withBinding(String slotId, KeyBinding? binding) {
    final next = {...bindings};
    if (binding == null) {
      next.remove(slotId);
    } else {
      next[slotId] = binding;
    }
    return copyWith(bindings: next);
  }

  /// A copy with [binding] for the sensor [sensorId], or with none
  /// when [binding] is null.
  ///
  /// Like [withBinding], validation is the keymap's:
  /// `Keymap.replaceLayer` rejects a sensor the keymap does not have
  /// or that does not support the binding.
  KeyboardLayer withSensorBinding(String sensorId, SensorBinding? binding) {
    final next = {...sensorBindings};
    if (binding == null) {
      next.remove(sensorId);
    } else {
      next[sensorId] = binding;
    }
    return copyWith(sensorBindings: next);
  }

  /// A copy with every binding replaced by what [transform] returns.
  KeyboardLayer mapBindings(
    KeyBinding Function(String id, KeyBinding binding) transform,
  ) {
    return copyWith(
      bindings: {
        for (final entry in bindings.entries)
          entry.key: transform(entry.key, entry.value),
      },
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is KeyboardLayer &&
          other.name == name &&
          other.layoutId == layoutId &&
          other.layout == layout &&
          other.showKeyHints == showKeyHints &&
          other.semanticLabel == semanticLabel &&
          const DeepCollectionEquality().equals(other.bindings, bindings) &&
          const DeepCollectionEquality().equals(
            other.sensorBindings,
            sensorBindings,
          );

  @override
  int get hashCode => Object.hash(
    name,
    layoutId,
    layout,
    showKeyHints,
    semanticLabel,
    const DeepCollectionEquality().hash(bindings),
    const DeepCollectionEquality().hash(sensorBindings),
  );
}
