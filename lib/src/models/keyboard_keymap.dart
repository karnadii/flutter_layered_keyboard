import 'package:collection/collection.dart';
import 'package:flutter/foundation.dart';

import 'conditional_layer.dart';
import 'key_definition.dart';
import 'keyboard_layer.dart';

/// A keyboard layout: named layers and the rules that combine them.
///
/// Keys switch between layers (`&to`, `&mo`, `&tog`, `&sl`), and
/// [conditionalLayers] turn a layer on when others are active.
@immutable
class KeyboardKeymap {
  /// Creates a keymap. [layers] must contain [defaultLayerName].
  const KeyboardKeymap({
    required this.name,
    required this.layers,
    required this.defaultLayerName,
    this.conditionalLayers = const [],
  });

  /// The name of this keymap.
  final String name;

  /// The layers by name.
  final Map<String, KeyboardLayer> layers;

  /// The layer shown first.
  final String defaultLayerName;

  /// Rules such as: with `lower` and `raise` active, add `adjust`.
  final List<ConditionalLayer> conditionalLayers;

  /// The layer named [defaultLayerName], or the first layer if there is none.
  ///
  /// Throws a [StateError] if there are no layers.
  KeyboardLayer get defaultLayer {
    if (layers.isEmpty) {
      throw StateError('KeyboardKeymap "$name" has no layers');
    }
    return layers[defaultLayerName] ?? layers.values.first;
  }

  /// The layer named [layerName], or [defaultLayer] if there is none.
  KeyboardLayer layerFor(String layerName) {
    return layers[layerName] ?? defaultLayer;
  }

  /// A copy with the given fields replaced.
  KeyboardKeymap copyWith({
    String? name,
    Map<String, KeyboardLayer>? layers,
    String? defaultLayerName,
    List<ConditionalLayer>? conditionalLayers,
  }) {
    return KeyboardKeymap(
      name: name ?? this.name,
      layers: layers ?? this.layers,
      defaultLayerName: defaultLayerName ?? this.defaultLayerName,
      conditionalLayers: conditionalLayers ?? this.conditionalLayers,
    );
  }

  /// A copy with [layer] added, replacing one of the same name.
  KeyboardKeymap withLayer(KeyboardLayer layer) {
    return copyWith(layers: {...layers, layer.name: layer});
  }

  /// A copy without the layer named [layerName].
  KeyboardKeymap withoutLayer(String layerName) {
    final nextLayers = Map<String, KeyboardLayer>.of(layers)..remove(layerName);
    return copyWith(layers: nextLayers);
  }

  /// A copy with every key of every layer replaced by what `transform` returns.
  KeyboardKeymap mapKeys(
    KeyDefinition Function(
      String layerName,
      int row,
      int col,
      KeyDefinition key,
    )
    transform,
  ) {
    return copyWith(
      layers: layers.map(
        (layerName, layer) => MapEntry(
          layerName,
          layer.mapKeys((row, col, key) => transform(layerName, row, col, key)),
        ),
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is KeyboardKeymap &&
          other.name == name &&
          other.defaultLayerName == defaultLayerName &&
          const DeepCollectionEquality().equals(other.layers, layers) &&
          const ListEquality<ConditionalLayer>().equals(
            other.conditionalLayers,
            conditionalLayers,
          );

  @override
  int get hashCode => Object.hash(
    name,
    defaultLayerName,
    const DeepCollectionEquality().hash(layers),
    const ListEquality<ConditionalLayer>().hash(conditionalLayers),
  );
}
