import 'package:flutter/foundation.dart';

import 'ergo_anchor.dart';
import 'ergo_deep_value.dart';

/// Which side of a mirrored key is emitted.
enum ErgoAsymmetry {
  /// Emit both sides.
  both,

  /// Emit only the source.
  source,

  /// Emit only the clone.
  clone,
}

/// A field of an [ErgoKey], named so [ErgoKey.reset] can clear it.
///
/// Inheritance has three states per field: inherit (the field is
/// unset), supply (the field has a value) and clear (the field is in
/// [ErgoKey.reset], removing what an earlier level set).
enum ErgoKeyField {
  /// [ErgoKey.stagger].
  stagger,

  /// [ErgoKey.spread].
  spread,

  /// [ErgoKey.splay].
  splay,

  /// [ErgoKey.origin].
  origin,

  /// [ErgoKey.orient].
  orient,

  /// [ErgoKey.shift].
  shift,

  /// [ErgoKey.rotate].
  rotate,

  /// [ErgoKey.adjust].
  adjust,

  /// [ErgoKey.padding].
  padding,

  /// [ErgoKey.width].
  width,

  /// [ErgoKey.height].
  height,

  /// [ErgoKey.skip].
  skip,

  /// [ErgoKey.asym].
  asym,

  /// [ErgoKey.mirror].
  mirror,

  /// [ErgoKey.name].
  name,

  /// [ErgoKey.colrow].
  colrow,

  /// [ErgoKey.tags].
  tags,

  /// [ErgoKey.data].
  data,
}

/// One key's settings in an Ergogen-style config, at one level of
/// inheritance.
///
/// Every field is optional and unset by default. Levels merge with
/// [extend], in Ergogen's order (defaults, then points, zone,
/// column, zone row, column row): objects merge key by key, tags
/// merge element by element, scalars are replaced, and a field in
/// [reset] removes what an earlier level set. Clearing every field
/// is `ErgoKey(reset: ErgoKeyField.values.toSet())`; removing a
/// whole row for one column is `ErgoRow.removed` (see `ErgoConfig`).
///
/// Numeric fields are plain `double`s (`origin` and `shift` are
/// `(double, double)` records, so integer literals work:
/// `origin: (-12, -19)`). [orient] and [rotate] are [ErgoAngle]s.
/// In YAML, expressions are evaluated by `ErgoConfig.parseYaml` at
/// parse time; there are no expression strings in this model.
@immutable
class ErgoKey {
  /// Creates a key config with every field unset, except those in
  /// [reset], which are cleared.
  const ErgoKey({
    this.stagger,
    this.spread,
    this.splay,
    this.origin,
    this.orient,
    this.shift,
    this.rotate,
    this.adjust,
    this.padding,
    this.width,
    this.height,
    this.skip,
    this.asym,
    this.mirror,
    this.name,
    this.colrow,
    this.tags,
    this.data,
    this.reset = const {},
  });

  /// The vertical offset of a column, in millimetres: how far the
  /// column's first key moves along the zone's local +y.
  final double? stagger;

  /// The horizontal distance to the next column, in millimetres.
  /// Not applied after the first column.
  final double? spread;

  /// The angle, in degrees, a column turns about its [origin]
  /// relative to the previous columns.
  final double? splay;

  /// The splay pivot, as `(x, y)` in millimetres relative to the
  /// column's starting point.
  final (double, double)? origin;

  /// A pre-rotation applied to each key in a column, before its
  /// [shift]. Accumulates down the column.
  final ErgoAngle? orient;

  /// A shift in each key's local frame: `(x, y)` in millimetres.
  /// Accumulates down the column.
  final (double, double)? shift;

  /// A rotation applied to each key after its [shift].
  /// Accumulates down the column.
  final ErgoAngle? rotate;

  /// An independent adjustment applied to a copy of each key, so it
  /// does not accumulate down the column.
  final ErgoAnchor? adjust;

  /// The distance to the next row in a column, in millimetres.
  final double? padding;

  /// The keycap width in millimetres, used by `toLayout`.
  final double? width;

  /// The keycap height in millimetres, used by `toLayout`.
  final double? height;

  /// Whether this key is left out of the resolved points. It can
  /// still be referenced by later anchors.
  final bool? skip;

  /// Which side a mirrored copy appears on: `both` (the default),
  /// `source` (only the original) or `clone` (only the mirror).
  final ErgoAsymmetry? asym;

  /// Overrides applied to this key's mirrored copy only.
  final ErgoKey? mirror;

  /// The point's name, possibly with `{{zone.name}}`, `{{col.name}}`,
  /// `{{row}}` and `{{colrow}}` templates.
  final String? name;

  /// The column-row name, possibly templated.
  final String? colrow;

  /// Tags carried into the point's metadata.
  final List<String>? tags;

  /// Arbitrary extra data (column nets and the like), carried into
  /// the point's metadata and merged key by key. A value of
  /// `'$unset'` removes the key an earlier level set.
  final Map<String, Object?>? data;

  /// Fields this key explicitly clears, so extending with it removes
  /// a value inherited from an earlier level.
  final Set<ErgoKeyField> reset;

  /// Merges [other] over this key, field by field, returning a new
  /// key. See the class doc for the merge rules.
  ErgoKey extend(ErgoKey other) {
    final cleared = <ErgoKeyField>{...reset, ...other.reset};

    T? take<T>(T? mine, T? over, ErgoKeyField field) {
      if (other.reset.contains(field)) return null;
      if (over == null) return mine;
      cleared.remove(field);
      return over;
    }

    ErgoAnchor? takeAnchor(ErgoKeyField field) {
      if (other.reset.contains(field)) return null;
      final over = other.adjust;
      if (over == null) return adjust;
      cleared.remove(field);
      return adjust == null ? over : adjust!.extend(over);
    }

    ErgoKey? takeMirror() {
      const field = ErgoKeyField.mirror;
      if (other.reset.contains(field)) return null;
      final over = other.mirror;
      if (over == null) return mirror;
      cleared.remove(field);
      return mirror == null ? over : mirror!.extend(over);
    }

    List<String>? takeTags() {
      const field = ErgoKeyField.tags;
      if (other.reset.contains(field)) return null;
      final over = other.tags;
      if (over == null) return tags;
      cleared.remove(field);
      if (tags == null) return List<String>.of(over);
      final result = List<String>.of(tags!);
      for (var i = 0; i < over.length; i++) {
        if (i < result.length) {
          result[i] = over[i];
        } else {
          result.add(over[i]);
        }
      }
      return result;
    }

    Map<String, Object?>? takeData() {
      const field = ErgoKeyField.data;
      if (other.reset.contains(field)) return null;
      final over = other.data;
      if (over == null) return data;
      cleared.remove(field);
      return _mergeData(data ?? const {}, over);
    }

    return ErgoKey(
      stagger: take(stagger, other.stagger, ErgoKeyField.stagger),
      spread: take(spread, other.spread, ErgoKeyField.spread),
      splay: take(splay, other.splay, ErgoKeyField.splay),
      origin: take(origin, other.origin, ErgoKeyField.origin),
      orient: take(orient, other.orient, ErgoKeyField.orient),
      shift: take(shift, other.shift, ErgoKeyField.shift),
      rotate: take(rotate, other.rotate, ErgoKeyField.rotate),
      adjust: takeAnchor(ErgoKeyField.adjust),
      padding: take(padding, other.padding, ErgoKeyField.padding),
      width: take(width, other.width, ErgoKeyField.width),
      height: take(height, other.height, ErgoKeyField.height),
      skip: take(skip, other.skip, ErgoKeyField.skip),
      asym: take(asym, other.asym, ErgoKeyField.asym),
      mirror: takeMirror(),
      name: take(name, other.name, ErgoKeyField.name),
      colrow: take(colrow, other.colrow, ErgoKeyField.colrow),
      tags: takeTags(),
      data: takeData(),
      reset: Set<ErgoKeyField>.unmodifiable(cleared),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ErgoKey &&
          stagger == other.stagger &&
          spread == other.spread &&
          splay == other.splay &&
          origin == other.origin &&
          orient == other.orient &&
          shift == other.shift &&
          rotate == other.rotate &&
          adjust == other.adjust &&
          padding == other.padding &&
          width == other.width &&
          height == other.height &&
          skip == other.skip &&
          asym == other.asym &&
          mirror == other.mirror &&
          name == other.name &&
          colrow == other.colrow &&
          listEquals(tags, other.tags) &&
          ergoDeepEquals(data, other.data) &&
          reset.length == other.reset.length &&
          reset.containsAll(other.reset);

  @override
  int get hashCode => Object.hash(
    stagger,
    spread,
    splay,
    origin,
    orient,
    shift,
    rotate,
    adjust,
    padding,
    width,
    height,
    skip,
    asym,
    mirror,
    name,
    colrow,
    Object.hashAll(tags ?? const <String>[]),
    ergoDeepHash(data),
    Object.hashAllUnordered(reset),
  );

  @override
  String toString() {
    final parts = <String>[
      if (stagger != null) 'stagger: $stagger',
      if (spread != null) 'spread: $spread',
      if (splay != null) 'splay: $splay',
      if (origin != null) 'origin: $origin',
      if (orient != null) 'orient: $orient',
      if (shift != null) 'shift: $shift',
      if (rotate != null) 'rotate: $rotate',
      if (adjust != null) 'adjust: $adjust',
      if (padding != null) 'padding: $padding',
      if (width != null) 'width: $width',
      if (height != null) 'height: $height',
      if (skip != null) 'skip: $skip',
      if (asym != null) 'asym: $asym',
      if (mirror != null) 'mirror: $mirror',
      if (name != null) 'name: $name',
      if (colrow != null) 'colrow: $colrow',
      if (tags != null) 'tags: $tags',
      if (data != null) 'data: $data',
      if (reset.isNotEmpty) 'reset: $reset',
    ];
    return 'ErgoKey(${parts.join(', ')})';
  }
}

Object? _mergeValues(Object? mine, Object? over) {
  if (ergoIsUnset(over)) return over;
  if (mine == null || ergoIsUnset(mine)) return ergoDeepCopy(over);
  if (mine is List && over is List) {
    final result = [for (final e in mine) ergoDeepCopy(e)];
    for (var i = 0; i < over.length; i++) {
      final theirs = over[i];
      if (ergoIsUnset(theirs)) {
        if (i < result.length) result[i] = null;
      } else if (i < result.length) {
        result[i] = _mergeValues(result[i], theirs);
      } else {
        result.add(ergoDeepCopy(theirs));
      }
    }
    return result;
  }
  if (mine is Map && over is Map) {
    return _mergeData(
      {for (final e in mine.entries) e.key.toString(): e.value},
      {for (final e in over.entries) e.key.toString(): e.value},
    );
  }
  return ergoDeepCopy(over);
}

Map<String, Object?> _mergeData(
  Map<String, Object?> mine,
  Map<String, Object?> over,
) {
  final result = <String, Object?>{
    for (final e in mine.entries) e.key: ergoDeepCopy(e.value),
  };
  for (final entry in over.entries) {
    final value = entry.value;
    if (ergoIsUnset(value)) {
      result.remove(entry.key);
    } else if (value is Map<String, Object?> && result[entry.key] is Map) {
      result[entry.key] = _mergeData({
        for (final e in (result[entry.key]! as Map).entries)
          e.key.toString(): e.value as Object?,
      }, value);
    } else if (result.containsKey(entry.key)) {
      result[entry.key] = _mergeValues(result[entry.key], value);
    } else {
      result[entry.key] = ergoDeepCopy(value);
    }
  }
  return result;
}
