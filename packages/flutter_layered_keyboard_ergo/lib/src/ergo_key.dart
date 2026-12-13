import 'package:flutter/foundation.dart';

import 'ergo_anchor.dart';
import 'ergo_deep_value.dart';

/// One key's settings in an Ergogen-style config, at one level of
/// inheritance.
///
/// Every field is optional and unset by default. Levels merge with
/// [extend], in Ergogen's order (defaults, then points, zone,
/// column, zone row, column row): objects merge key by key, arrays
/// merge element by element, scalars are replaced, and a `$unset`
/// value removes what an earlier level set.
/// In Dart the `$unset` marker for a whole key is [ErgoKey.unset];
/// for a single field it is the string `'$unset'` in one of the
/// `Object` fields, or the field's name in [unsetFields].
///
/// Numeric fields accept a number (millimetres, or degrees for
/// angles) or an expression string evaluated against the config's
/// units at resolve time.
@immutable
class ErgoKey {
  /// Creates a key config with every field unset.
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
    this.unsetFields = const {},
    this.isUnset = false,
  });

  /// Creates the `$unset` key: extending with it discards everything
  /// inherited so far, and later levels start again from it.
  const ErgoKey._unset()
    : stagger = null,
      spread = null,
      splay = null,
      origin = null,
      orient = null,
      shift = null,
      rotate = null,
      adjust = null,
      padding = null,
      width = null,
      height = null,
      skip = null,
      asym = null,
      mirror = null,
      name = null,
      colrow = null,
      tags = null,
      data = null,
      unsetFields = const {},
      isUnset = true;

  /// The `$unset` key config.
  static const ErgoKey unset = ErgoKey._unset();

  /// The vertical offset of a column, in millimetres: how far the
  /// column's first key moves along the zone's local +y.
  final Object? stagger;

  /// The horizontal distance to the next column, in millimetres.
  /// Not applied after the first column.
  final Object? spread;

  /// The angle, in degrees, a column turns about its [origin]
  /// relative to the previous columns.
  final Object? splay;

  /// The splay pivot, as `[x, y]` in millimetres relative to the
  /// column's starting point.
  final List<Object>? origin;

  /// A pre-rotation applied to each key in a column, in degrees,
  /// before its [shift]. Accumulates down the column.
  final Object? orient;

  /// A shift in each key's local frame: `[x, y]` in millimetres, or
  /// a single value used for both. Accumulates down the column.
  final Object? shift;

  /// A rotation applied to each key after its [shift], in degrees.
  /// Accumulates down the column.
  final Object? rotate;

  /// An independent adjustment applied to a copy of each key, so it
  /// does not accumulate down the column.
  final ErgoAnchor? adjust;

  /// The distance to the next row in a column, in millimetres.
  final Object? padding;

  /// The keycap width in millimetres, used by `toLayout`.
  final Object? width;

  /// The keycap height in millimetres, used by `toLayout`.
  final Object? height;

  /// Whether this key is left out of the resolved points. It can
  /// still be referenced by later anchors.
  final bool? skip;

  /// Which side a mirrored copy appears on: `both` (the default),
  /// `source` (only the original) or `clone` (only the mirror).
  final String? asym;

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
  /// the point's metadata and merged key by key.
  final Map<String, Object?>? data;

  /// Fields this key explicitly unsets, so extending with it removes
  /// a value inherited from an earlier level. The YAML parser fills
  /// this in for a `$unset` in a typed field such as `skip`.
  final Set<String> unsetFields;

  /// Whether this is the [ErgoKey.unset] marker.
  final bool isUnset;

  /// Merges [other] over this key, field by field, returning a new
  /// key. See the class doc for the merge rules.
  ErgoKey extend(ErgoKey other) {
    if (other.isUnset) return const ErgoKey();
    final unset = <String>{...unsetFields, ...other.unsetFields};

    Object? take(Object? mine, Object? over, String field) {
      if (other.unsetFields.contains(field) || ergoIsUnset(over)) {
        unset.add(field);
        return null;
      }
      if (over == null) return mine;
      unset.remove(field);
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
      return ergoDeepCopy(over);
    }

    ErgoAnchor? takeAnchor(ErgoAnchor? mine, ErgoAnchor? over, String field) {
      if (other.unsetFields.contains(field) || (over != null && over.isUnset)) {
        unset.add(field);
        return null;
      }
      if (over == null) return mine;
      unset.remove(field);
      if (mine == null || mine.isUnset) return over;
      return mine.extend(over);
    }

    ErgoKey? takeKey(ErgoKey? mine, ErgoKey? over, String field) {
      if (other.unsetFields.contains(field) || (over != null && over.isUnset)) {
        unset.add(field);
        return null;
      }
      if (over == null) return mine;
      unset.remove(field);
      if (mine == null || mine.isUnset) return over;
      return mine.extend(over);
    }

    List<String>? takeStrings(
      List<String>? mine,
      List<String>? over,
      String field,
    ) {
      if (other.unsetFields.contains(field) || ergoIsUnset(over)) {
        unset.add(field);
        return null;
      }
      if (over == null) return mine;
      unset.remove(field);
      if (mine == null) return List<String>.of(over);
      final result = List<String>.of(mine);
      for (var i = 0; i < over.length; i++) {
        if (i < result.length) {
          result[i] = over[i];
        } else {
          result.add(over[i]);
        }
      }
      return result;
    }

    Map<String, Object?>? takeData(
      Map<String, Object?>? mine,
      Map<String, Object?>? over,
      String field,
    ) {
      if (other.unsetFields.contains(field)) {
        unset.add(field);
        return null;
      }
      if (over == null) return mine;
      unset.remove(field);
      if (mine == null) return _mergeData(const {}, over);
      return _mergeData(mine, over);
    }

    return ErgoKey(
      stagger: take(stagger, other.stagger, 'stagger'),
      spread: take(spread, other.spread, 'spread'),
      splay: take(splay, other.splay, 'splay'),
      origin: _asObjectList(take(origin, other.origin, 'origin')),
      orient: take(orient, other.orient, 'orient'),
      shift: take(shift, other.shift, 'shift'),
      rotate: take(rotate, other.rotate, 'rotate'),
      adjust: takeAnchor(adjust, other.adjust, 'adjust'),
      padding: take(padding, other.padding, 'padding'),
      width: take(width, other.width, 'width'),
      height: take(height, other.height, 'height'),
      skip: _takeBool(skip, other.skip, other, unset, 'skip'),
      asym: _takeString(asym, other.asym, other, unset, 'asym'),
      mirror: takeKey(mirror, other.mirror, 'mirror'),
      name: _takeString(name, other.name, other, unset, 'name'),
      colrow: _takeString(colrow, other.colrow, other, unset, 'colrow'),
      tags: takeStrings(tags, other.tags, 'tags'),
      data: takeData(data, other.data, 'data'),
      unsetFields: Set<String>.unmodifiable(unset),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ErgoKey &&
          ergoDeepEquals(stagger, other.stagger) &&
          ergoDeepEquals(spread, other.spread) &&
          ergoDeepEquals(splay, other.splay) &&
          ergoDeepEquals(origin, other.origin) &&
          ergoDeepEquals(orient, other.orient) &&
          ergoDeepEquals(shift, other.shift) &&
          ergoDeepEquals(rotate, other.rotate) &&
          adjust == other.adjust &&
          ergoDeepEquals(padding, other.padding) &&
          ergoDeepEquals(width, other.width) &&
          ergoDeepEquals(height, other.height) &&
          skip == other.skip &&
          asym == other.asym &&
          mirror == other.mirror &&
          name == other.name &&
          colrow == other.colrow &&
          listEquals(tags, other.tags) &&
          ergoDeepEquals(data, other.data) &&
          unsetFields.length == other.unsetFields.length &&
          unsetFields.containsAll(other.unsetFields) &&
          isUnset == other.isUnset;

  @override
  int get hashCode => Object.hash(
    ergoDeepHash(stagger),
    ergoDeepHash(spread),
    ergoDeepHash(splay),
    ergoDeepHash(origin),
    ergoDeepHash(orient),
    ergoDeepHash(shift),
    ergoDeepHash(rotate),
    adjust,
    ergoDeepHash(padding),
    ergoDeepHash(width),
    ergoDeepHash(height),
    skip,
    asym,
    mirror,
    name,
    colrow,
    Object.hashAll(tags ?? const <String>[]),
    ergoDeepHash(data),
    Object.hashAllUnordered(unsetFields),
    isUnset,
  );

  @override
  String toString() {
    if (isUnset) return 'ErgoKey.unset';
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
    ];
    return 'ErgoKey(${parts.join(', ')})';
  }
}

List<Object>? _asObjectList(Object? value) {
  if (value == null) return null;
  if (value is List<Object>) return value;
  if (value is List) return [for (final e in value) e ?? 0];
  return null;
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

bool? _takeBool(
  bool? mine,
  bool? over,
  ErgoKey other,
  Set<String> unset,
  String field,
) {
  if (other.unsetFields.contains(field)) {
    unset.add(field);
    return null;
  }
  if (over == null) return mine;
  unset.remove(field);
  return over;
}

String? _takeString(
  String? mine,
  String? over,
  ErgoKey other,
  Set<String> unset,
  String field,
) {
  if (other.unsetFields.contains(field) || over == r'$unset') {
    unset.add(field);
    return null;
  }
  if (over == null) return mine;
  unset.remove(field);
  return over;
}
