import 'package:flutter/foundation.dart';

import 'ergo_deep_value.dart';

/// How several anchor parts combine into one starting point.
@immutable
class ErgoAggregate {
  /// Creates an aggregate of [parts].
  ///
  /// [method] is `average` (the default when null) or `intersect`.
  const ErgoAggregate({this.parts = const [], this.method})
    : assert(
        method == null || method == 'average' || method == 'intersect',
        'an aggregate method is average or intersect',
      );

  /// The parts to combine. Each part is a point name, an
  /// [ErgoAnchor], or a list of anchors forming a chain.
  final List<Object> parts;

  /// `average` or `intersect`, or null for `average`.
  final String? method;

  /// The method actually used: [method], or `average` when null.
  String get effectiveMethod => method ?? 'average';

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ErgoAggregate &&
          ergoDeepEquals(parts, other.parts) &&
          method == other.method;

  @override
  int get hashCode => Object.hash(ergoDeepHash(parts), method);

  @override
  String toString() => 'ErgoAggregate(parts: $parts, method: $effectiveMethod)';
}

/// A step that turns one point into another: take a starting point,
/// then orient, shift and rotate it, in that order.
///
/// An anchor starts from [ref] (a point resolved earlier), from an
/// [aggregate] of points, from [refAnchor] (a nested anchor), or
/// from its starting point when none of those is set. [orient] and
/// [rotate] are numbers (degrees added to the rotation) or anchors
/// to aim the local +y axis at. [shift] is `[x, y]` in millimetres,
/// or a single value used for both axes, applied in the point's
/// local frame after [orient]. [affect] keeps only the named fields
/// (`x`, `y`, `r`) of the result, taking the rest from the starting
/// point. [resist] stops a mirrored starting point from negating
/// the shift and rotation. A chain from [ErgoAnchor.chain] applies
/// its steps in turn, each step's result starting the next.
@immutable
class ErgoAnchor {
  /// Creates an anchor.
  const ErgoAnchor({
    this.ref,
    this.aggregate,
    this.orient,
    this.shift,
    this.rotate,
    this.affect,
    this.resist = false,
    this.refAnchor,
    this.chainParts = const [],
    this.isUnset = false,
  }) : assert(
         ref == null || aggregate == null,
         'an anchor cannot have both ref and aggregate',
       ),
       assert(
         ref == null || refAnchor == null,
         'an anchor cannot have both ref and refAnchor',
       );

  /// Creates the `$unset` anchor.
  const ErgoAnchor._unset()
    : ref = null,
      aggregate = null,
      orient = null,
      shift = null,
      rotate = null,
      affect = null,
      resist = false,
      refAnchor = null,
      chainParts = const [],
      isUnset = true;

  /// An anchor that applies [parts] in turn, each part's result
  /// becoming the next part's starting point.
  const ErgoAnchor.chain(List<ErgoAnchor> parts)
    : ref = null,
      aggregate = null,
      orient = null,
      shift = null,
      rotate = null,
      affect = null,
      resist = false,
      refAnchor = null,
      chainParts = parts,
      isUnset = false;

  /// The `$unset` anchor.
  static const ErgoAnchor unset = ErgoAnchor._unset();

  /// The name of the earlier point this anchor starts from, or null
  /// to start from the anchor's starting point.
  final String? ref;

  /// Several points combined into the starting point, or null.
  final ErgoAggregate? aggregate;

  /// A pre-rotation: a number in degrees added to the rotation, or
  /// an anchor whose position the local +y axis aims at.
  final Object? orient;

  /// A shift applied in the local frame after [orient]: `[x, y]`,
  /// or a single value used for both axes.
  final Object? shift;

  /// A post-rotation, like [orient], applied after [shift].
  final Object? rotate;

  /// Which fields of the result to keep, as a string of `x`, `y`
  /// and `r` characters such as `'r'` or `'xy'`. The rest come from
  /// the starting point. Null keeps everything.
  final String? affect;

  /// Whether a mirrored starting point keeps its shift and rotation
  /// instead of having them negated.
  final bool resist;

  /// A nested anchor this anchor starts from, instead of [ref].
  final ErgoAnchor? refAnchor;

  /// The steps of a chain anchor, empty for a plain anchor.
  final List<ErgoAnchor> chainParts;

  /// Whether this is the [ErgoAnchor.unset] marker.
  final bool isUnset;

  /// Whether this anchor applies [chainParts] in turn.
  bool get isChain => chainParts.isNotEmpty;

  /// Merges [other] over this anchor, field by field. Scalars are
  /// replaced; [resist] is kept when either side sets it.
  ErgoAnchor extend(ErgoAnchor other) {
    if (other.isUnset) return unset;
    if (isUnset) return other;
    ErgoAggregate? mergedAggregate;
    if (aggregate != null && other.aggregate != null) {
      final mine = aggregate!;
      final theirs = other.aggregate!;
      final parts = <Object>[...mine.parts];
      for (var i = 0; i < theirs.parts.length; i++) {
        final part = theirs.parts[i];
        if (i < parts.length && parts[i] is ErgoAnchor && part is ErgoAnchor) {
          parts[i] = (parts[i] as ErgoAnchor).extend(part);
        } else if (i < parts.length) {
          parts[i] = ergoDeepCopy(part) as Object;
        } else {
          parts.add(ergoDeepCopy(part) as Object);
        }
      }
      mergedAggregate = ErgoAggregate(
        parts: parts,
        method: theirs.method ?? mine.method,
      );
    } else {
      mergedAggregate = other.aggregate ?? aggregate;
    }
    return ErgoAnchor(
      ref: other.ref ?? ref,
      aggregate: mergedAggregate,
      orient: _mergeField(orient, other.orient),
      shift: _mergeField(shift, other.shift),
      rotate: _mergeField(rotate, other.rotate),
      affect: other.affect ?? affect,
      resist: resist || other.resist,
      refAnchor: refAnchor == null || other.refAnchor == null
          ? (other.refAnchor ?? refAnchor)
          : refAnchor!.extend(other.refAnchor!),
      chainParts: other.chainParts.isNotEmpty ? other.chainParts : chainParts,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ErgoAnchor &&
          ref == other.ref &&
          aggregate == other.aggregate &&
          ergoDeepEquals(orient, other.orient) &&
          ergoDeepEquals(shift, other.shift) &&
          ergoDeepEquals(rotate, other.rotate) &&
          affect == other.affect &&
          resist == other.resist &&
          refAnchor == other.refAnchor &&
          listEquals(chainParts, other.chainParts) &&
          isUnset == other.isUnset;

  @override
  int get hashCode => Object.hash(
    ref,
    aggregate,
    ergoDeepHash(orient),
    ergoDeepHash(shift),
    ergoDeepHash(rotate),
    affect,
    resist,
    refAnchor,
    Object.hashAll(chainParts),
    isUnset,
  );

  @override
  String toString() {
    if (isUnset) return 'ErgoAnchor.unset';
    if (isChain) return 'ErgoAnchor.chain($chainParts)';
    final parts = <String>[
      if (ref != null) 'ref: $ref',
      if (refAnchor != null) 'refAnchor: $refAnchor',
      if (aggregate != null) 'aggregate: $aggregate',
      if (orient != null) 'orient: $orient',
      if (shift != null) 'shift: $shift',
      if (rotate != null) 'rotate: $rotate',
      if (affect != null) 'affect: $affect',
      if (resist) 'resist: true',
    ];
    return 'ErgoAnchor(${parts.join(', ')})';
  }
}

Object? _mergeField(Object? mine, Object? over) {
  if (over == null || ergoIsUnset(over)) return over == null ? mine : null;
  if (mine == null || ergoIsUnset(mine)) return ergoDeepCopy(over);
  if (mine is List && over is List) {
    final result = [for (final e in mine) ergoDeepCopy(e)];
    for (var i = 0; i < over.length; i++) {
      if (i < result.length) {
        result[i] = _mergeField(result[i], over[i]);
      } else {
        result.add(ergoDeepCopy(over[i]));
      }
    }
    return result;
  }
  if (mine is ErgoAnchor && over is ErgoAnchor) return mine.extend(over);
  return ergoDeepCopy(over);
}

/// Where a mirror axis sits: a vertical line a constellation is
/// reflected across.
@immutable
class ErgoMirror {
  /// Creates a mirror. With [x] the axis is at that x. Otherwise
  /// the axis passes [distance] millimetres from the [ref] anchor's
  /// point, on the far side from the source points.
  const ErgoMirror({this.ref, this.x, this.distance = 0});

  /// The anchor naming a point near the axis, or null.
  final ErgoAnchor? ref;

  /// The axis's x coordinate in millimetres, or null to derive it
  /// from [ref] and [distance].
  final double? x;

  /// How far the mirrored copy sits from its source, in
  /// millimetres, when the axis comes from [ref].
  final double distance;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ErgoMirror &&
          ref == other.ref &&
          x == other.x &&
          distance == other.distance;

  @override
  int get hashCode => Object.hash(ref, x, distance);

  @override
  String toString() {
    if (x != null) return 'ErgoMirror(x: $x)';
    return 'ErgoMirror(ref: $ref, distance: $distance)';
  }
}
