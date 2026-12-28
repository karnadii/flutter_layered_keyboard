import 'package:collection/collection.dart';
import 'package:flutter/foundation.dart';

/// A rule that adds a layer while others are active, often called a
/// tri-layer.
///
/// While every layer of [ifLayerNames] is active, such as `lower` and `raise`,
/// [thenLayerName] is on top of the stack.
@immutable
final class ConditionalLayer {
  /// Creates a rule.
  const ConditionalLayer({
    required this.ifLayerNames,
    required this.thenLayerName,
  });

  /// The layers that must all be active.
  final Set<String> ifLayerNames;

  /// The layer then added on top.
  final String thenLayerName;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ConditionalLayer &&
          other.thenLayerName == thenLayerName &&
          const SetEquality<String>().equals(other.ifLayerNames, ifLayerNames);

  @override
  int get hashCode => Object.hash(
    thenLayerName,
    const SetEquality<String>().hash(ifLayerNames),
  );
}
