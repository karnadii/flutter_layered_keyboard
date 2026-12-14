import 'package:flutter/foundation.dart';

import 'ergo_deep_value.dart';

/// An angle in an Ergogen-style config: either a rotation in degrees,
/// or an aim at another point.
///
/// A point reference stays a name and resolves late, when the target
/// point exists: `orient: east_c_r` in YAML aims local +y at the
/// point named `east_c_r`, so it parses to
/// `ErgoAngle.toward('east_c_r')`, never to a number.
sealed class ErgoAngle {
  const ErgoAngle._();

  /// An angle of [degrees], added to the rotation so far.
  const factory ErgoAngle.degrees(double degrees) = _DegreesErgoAngle;

  /// An angle aiming local +y at the earlier point named [ref].
  const factory ErgoAngle.toward(String ref) = _TowardErgoAngle;

  /// An angle aiming local +y at the point that [anchor] resolves to.
  const factory ErgoAngle.towardAnchor(ErgoAnchor anchor) =
      _TowardAnchorErgoAngle;

  /// The angle in degrees, or null when this angle aims at a point.
  double? get degrees;

  /// The aimed-at point's name, or null.
  String? get ref;

  /// The aimed-at anchor, or null. For [ErgoAngle.toward] this is a
  /// plain `ref` anchor built from [ref].
  ErgoAnchor? get anchor;

  /// Whether this angle aims at a point rather than adding [degrees].
  bool get isToward => degrees == null;
}

final class _DegreesErgoAngle extends ErgoAngle {
  const _DegreesErgoAngle(this.degrees) : super._();

  @override
  final double degrees;

  @override
  String? get ref => null;

  @override
  ErgoAnchor? get anchor => null;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is _DegreesErgoAngle && degrees == other.degrees;

  @override
  int get hashCode => degrees.hashCode;

  @override
  String toString() => 'ErgoAngle.degrees($degrees)';
}

final class _TowardErgoAngle extends ErgoAngle {
  const _TowardErgoAngle(this.ref) : super._();

  @override
  final String ref;

  @override
  double? get degrees => null;

  @override
  ErgoAnchor? get anchor => ErgoAnchor(ref: ref);

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is _TowardErgoAngle && ref == other.ref;

  @override
  int get hashCode => ref.hashCode;

  @override
  String toString() => 'ErgoAngle.toward($ref)';
}

final class _TowardAnchorErgoAngle extends ErgoAngle {
  const _TowardAnchorErgoAngle(this.anchor) : super._();

  @override
  final ErgoAnchor anchor;

  @override
  double? get degrees => null;

  @override
  String? get ref => null;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is _TowardAnchorErgoAngle && anchor == other.anchor;

  @override
  int get hashCode => anchor.hashCode;

  @override
  String toString() => 'ErgoAngle.towardAnchor($anchor)';
}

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
/// [rotate] are [ErgoAngle]s: degrees added to the rotation, or an
/// aim at another point. [shift] is `[x, y]` in millimetres, applied
/// in the point's local frame after [orient]. [affect] keeps only
/// the named fields (`x`, `y`, `r`) of the result, taking the rest
/// from the starting point. [resist] stops a mirrored starting point
/// from negating the shift and rotation. A chain from
/// [ErgoAnchor.chain] applies its steps in turn, each step's result
/// starting the next.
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
  }) : assert(
         ref == null || aggregate == null,
         'an anchor cannot have both ref and aggregate',
       ),
       assert(
         ref == null || refAnchor == null,
         'an anchor cannot have both ref and refAnchor',
       );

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
      chainParts = parts;

  /// The name of the earlier point this anchor starts from, or null
  /// to start from the anchor's starting point.
  final String? ref;

  /// Several points combined into the starting point, or null.
  final ErgoAggregate? aggregate;

  /// A pre-rotation applied before [shift].
  final ErgoAngle? orient;

  /// A shift applied in the local frame after [orient]: `[x, y]` in
  /// millimetres.
  final (double, double)? shift;

  /// A post-rotation, like [orient], applied after [shift].
  final ErgoAngle? rotate;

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

  /// Whether this anchor applies [chainParts] in turn.
  bool get isChain => chainParts.isNotEmpty;

  /// Merges [other] over this anchor, field by field. Scalars are
  /// replaced; aiming angles merge their target anchors; [resist]
  /// is kept when either side sets it.
  ErgoAnchor extend(ErgoAnchor other) {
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
      orient: _mergeAngle(orient, other.orient),
      shift: other.shift ?? shift,
      rotate: _mergeAngle(rotate, other.rotate),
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
          orient == other.orient &&
          shift == other.shift &&
          rotate == other.rotate &&
          affect == other.affect &&
          resist == other.resist &&
          refAnchor == other.refAnchor &&
          listEquals(chainParts, other.chainParts);

  @override
  int get hashCode => Object.hash(
    ref,
    aggregate,
    orient,
    shift,
    rotate,
    affect,
    resist,
    refAnchor,
    Object.hashAll(chainParts),
  );

  @override
  String toString() {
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

ErgoAngle? _mergeAngle(ErgoAngle? mine, ErgoAngle? over) {
  if (over == null) return mine;
  if (mine == null) return over;
  if (!over.isToward) return over;
  if (!mine.isToward) return over;
  // Both aim at a point: merge the target anchors, as Ergogen merges
  // the anchor objects written under orient/rotate.
  return ErgoAngle.towardAnchor(mine.anchor!.extend(over.anchor!));
}

/// Where a mirror axis sits: a vertical line a constellation is
/// reflected across.
@immutable
class ErgoMirror {
  /// Creates a mirror. With [x] the axis is at that x. Otherwise
  /// the axis passes [distance] millimetres from the point [ref]
  /// names (or that [anchor] resolves to), on the far side from the
  /// source points.
  const ErgoMirror({this.ref, this.anchor, this.x, this.distance = 0});

  /// The name of the earlier point near the axis, or null.
  final String? ref;

  /// A full anchor naming a point near the axis, for the cases a
  /// plain [ref] name cannot express, or null.
  final ErgoAnchor? anchor;

  /// The axis's x coordinate in millimetres, or null to derive it
  /// from [ref]/[anchor] and [distance].
  final double? x;

  /// How far the mirrored copy sits from its source, in
  /// millimetres, when the axis comes from [ref] or [anchor].
  final double distance;

  /// The anchor this mirror starts from, if any.
  ErgoAnchor? get refAnchor =>
      anchor ?? (ref == null ? null : ErgoAnchor(ref: ref));

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ErgoMirror &&
          ref == other.ref &&
          anchor == other.anchor &&
          x == other.x &&
          distance == other.distance;

  @override
  int get hashCode => Object.hash(ref, anchor, x, distance);

  @override
  String toString() {
    if (x != null) return 'ErgoMirror(x: $x)';
    return 'ErgoMirror(ref: $ref, anchor: $anchor, distance: $distance)';
  }
}
