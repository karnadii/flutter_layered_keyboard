import 'package:collection/collection.dart';
import 'package:flutter/foundation.dart';

import '../layout/keyboard_layout.dart';
import '../layout/rows_layout_builder.dart';
import 'key_binding.dart';
import 'key_id.dart';

/// One layer of a keymap: bindings placed on a layout.
///
/// A layer refers to a [KeyboardLayout] of its keymap by [layoutId], and binds
/// each slot id of that layout to a [KeyBinding]. A slot without a binding is
/// left empty.
///
/// ```dart
/// final letters = KeyboardLayer.rows('letters', [
///   [KeyBinding.char('q'), KeyBinding.char('w')],
///   [KeyBinding.shift(), KeyBinding.space()],
/// ]);
/// ```
@immutable
class KeyboardLayer {
  /// Creates a layer that shows [bindings] on the layout [layoutId].
  ///
  /// Null [layoutId] shows the keymap's default layout.
  const KeyboardLayer({
    required this.name,
    this.layoutId,
    required this.bindings,
    @internal this.layout,
  });

  /// Creates a layer from rows of keys, with a layout built from them.
  ///
  /// Each row becomes one row of the layout, and each entry becomes a slot.
  /// Slots are named by their position, `auto:<row>:<column>` with zero-based
  /// indexes that count gaps, so a transparent key without an id falls
  /// through to the same position of the layer below, as rows did before.
  /// A [KeyBinding] is one unit wide; [RowSpan] sets another width and
  /// [RowGap] leaves space with no key.
  ///
  /// The binding's own [KeyBinding.id] is what a transparent key with an id
  /// matches, wherever the layers place it. Rows may repeat an id, such as a
  /// Shift on each side; the first real key in reading order wins.
  ///
  /// The layout is named after [name]. `KeyboardKeymap` collects it.
  ///
  /// [pinnedRowCount] keeps that many rows at the bottom, outside the part
  /// that scrolls when the keyboard is too short for it. They share the
  /// layer's bindings, theme, popups and touch ownership with the rest. Zero
  /// pins nothing and builds the same layout as before.
  factory KeyboardLayer.rows(
    String name,
    List<List<RowItem>> rows, {
    int pinnedRowCount = 0,
  }) {
    final built = buildRowsLayout(name, rows, pinnedRowCount: pinnedRowCount);
    return KeyboardLayer._(
      name: name,
      layoutId: name,
      bindings: built.bindings,
      layout: built.layout,
    );
  }

  const KeyboardLayer._({
    required this.name,
    required this.layoutId,
    required this.bindings,
    required this.layout,
  });

  /// The name keys refer to the layer by.
  final String name;

  /// The id of the layout this layer shows, or null for the keymap's default
  /// layout.
  final String? layoutId;

  /// The key at each slot of the layout, by slot id.
  ///
  /// A slot id without a binding is empty space.
  final Map<KeyId, KeyBinding> bindings;

  /// The layout a [KeyboardLayer.rows] layer built, or null.
  ///
  /// `KeyboardKeymap` registers it under [layoutId]. A keymap that provides
  /// its layouts itself leaves this null.
  @internal
  final KeyboardLayout? layout;

  /// The first binding with [id], in slot order.
  ///
  /// It looks at [KeyBinding.id], not the slot ids of [bindings], so it finds
  /// shared keys such as `space` in rows-built layers too.
  KeyBinding? bindingForId(KeyId id) {
    for (final binding in bindings.values) {
      if (binding.id == id) return binding;
    }
    return null;
  }

  /// A copy with the given fields replaced.
  ///
  /// Pointing a [KeyboardLayer.rows] layer at another [layoutId] drops the
  /// layout its rows built.
  KeyboardLayer copyWith({
    String? name,
    String? layoutId,
    Map<KeyId, KeyBinding>? bindings,
  }) {
    return KeyboardLayer(
      name: name ?? this.name,
      layoutId: layoutId ?? this.layoutId,
      bindings: bindings ?? this.bindings,
      // The rows layout belongs to the id it was built for.
      layout: layoutId == null || layoutId == this.layoutId ? layout : null,
    );
  }

  /// A copy with every binding replaced by what [transform] returns.
  KeyboardLayer mapBindings(
    KeyBinding Function(KeyId id, KeyBinding binding) transform,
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
          const DeepCollectionEquality().equals(other.bindings, bindings);

  @override
  int get hashCode => Object.hash(
    name,
    layoutId,
    layout,
    const DeepCollectionEquality().hash(bindings),
  );
}
