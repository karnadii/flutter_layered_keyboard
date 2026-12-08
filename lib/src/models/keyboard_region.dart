import 'package:flutter/foundation.dart';

/// Behaviour bound to a region slot of a layer.
///
/// A layer maps region ids to regions with `KeyboardLayer.regions`. A region
/// slot without a binding is inert: it draws nothing and takes no touches.
///
/// The hierarchy is sealed, so a host switch over a region's kind can cover
/// every kind there is, and new kinds such as a joystick are added as new
/// subtypes.
@immutable
sealed class KeyboardRegion {
  /// Creates a region with an optional spoken [semanticLabel].
  const KeyboardRegion({this.semanticLabel});

  /// The spoken label of the region, or null to use the kind's default.
  final String? semanticLabel;

  /// The spoken label used when [semanticLabel] is null.
  String get defaultSemanticLabel;
}

/// A region that reports pointer movement, taps and two-finger scrolling.
///
/// Its events are trackpad region events, so a host can map it to a mouse, a
/// remote control or a cursor.
final class TrackpadRegion extends KeyboardRegion {
  /// Creates a trackpad region.
  ///
  /// [semanticLabel] overrides the default spoken label, "Trackpad".
  const TrackpadRegion({super.semanticLabel});

  @override
  String get defaultSemanticLabel => 'Trackpad';

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TrackpadRegion && other.semanticLabel == semanticLabel;

  @override
  int get hashCode => Object.hash(TrackpadRegion, semanticLabel);

  @override
  String toString() => semanticLabel == null
      ? 'TrackpadRegion()'
      : 'TrackpadRegion(semanticLabel: $semanticLabel)';
}
