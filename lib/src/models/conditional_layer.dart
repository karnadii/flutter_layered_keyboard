import 'package:collection/collection.dart';
import 'package:flutter/foundation.dart';

/// A rule that adds a layer while others are active, often called a
/// tri-layer.
///
/// While every layer of [ifLayers] is active, such as `lower` and `raise`,
/// [thenLayer] is on top of the stack.
@immutable
class ConditionalLayer {
  /// Creates a rule.
  const ConditionalLayer({required this.ifLayers, required this.thenLayer});

  /// The layers that must all be active.
  final Set<String> ifLayers;

  /// The layer then added on top.
  final String thenLayer;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ConditionalLayer &&
          other.thenLayer == thenLayer &&
          const SetEquality<String>().equals(other.ifLayers, ifLayers);

  @override
  int get hashCode =>
      Object.hash(thenLayer, const SetEquality<String>().hash(ifLayers));
}
