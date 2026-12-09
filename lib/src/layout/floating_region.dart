import 'package:flutter/foundation.dart';

import '../models/key_id.dart';

/// A round region that floats between keys, which are cut to make room for it.
///
/// It suits a pointing stick in the middle of a letters layout: the keys keep
/// their cells, so nothing moves, and only the keycaps around the region lose
/// a bite. The region sits at the middle of the keys named in [between]: the
/// corner four keys share, or the edge two keys share. A corner suits it best,
/// as an edge puts the whole cut on two keys, close to their labels.
///
/// ```dart
/// KeyboardLayout(
///   'letters',
///   root,
///   floatingRegions: [
///     FloatingRegion(
///       'stick',
///       between: [KeyId('g'), KeyId('h'), KeyId('v'), KeyId('b')],
///     ),
///   ],
/// );
/// ```
///
/// Like a region slot, it does nothing until a layer binds its [id] in
/// `KeyboardLayer.regions`. The keys are cut either way, so a layer that leaves
/// it unbound shows a hole.
@immutable
class FloatingRegion {
  /// Creates a region named [id] in the middle of the keys [between].
  const FloatingRegion(this.id, {required this.between, this.size = 0.7});

  /// The region id a layer binds.
  final String id;

  /// The keys whose common middle the region sits on.
  ///
  /// They must be in the same part of the layout, and not in a scroll strip.
  final List<KeyId> between;

  /// The diameter, as a fraction of the shorter side of the smallest key cell
  /// in [between].
  final double size;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is FloatingRegion &&
          other.id == id &&
          listEquals(other.between, between) &&
          other.size == size;

  @override
  int get hashCode => Object.hash(id, Object.hashAll(between), size);

  @override
  String toString() => 'FloatingRegion($id, between: $between, size: $size)';
}
