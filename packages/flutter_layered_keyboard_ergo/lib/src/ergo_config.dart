import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show Path;

import 'ergo_anchor.dart';
import 'ergo_deep_value.dart';
import 'ergo_engine.dart';
import 'ergo_key.dart';
import 'ergo_point.dart';
import 'ergo_yaml.dart';

/// One column of a zone: its rows and its key defaults.
@immutable
class ErgoColumn {
  /// Creates a column named [name].
  const ErgoColumn(
    this.name, {
    this.key = const ErgoKey(),
    this.rows = const {},
  });

  /// The column's name.
  final String name;

  /// Key settings for every key in the column.
  final ErgoKey key;

  /// Key settings per row, by row name.
  final Map<String, ErgoKey> rows;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ErgoColumn &&
          name == other.name &&
          key == other.key &&
          ergoOrderedEquals(rows, other.rows);

  @override
  int get hashCode => Object.hash(name, key, ergoOrderedHash(rows));

  @override
  String toString() => 'ErgoColumn($name, rows: ${rows.keys.toList()})';
}

/// A group of columns and rows placed from an anchor.
///
/// Columns lay out left to right, rows bottom to top in Ergogen's
/// millimetre space (y up). See `ErgoConfig.resolve` for the exact
/// placement rules.
@immutable
class ErgoZone {
  /// Creates a zone named [name].
  const ErgoZone(
    this.name, {
    this.anchor,
    this.columns = const [],
    this.rows = const {},
    this.key = const ErgoKey(),
    this.rotate = 0,
    this.mirror,
  });

  /// The zone's name.
  final String name;

  /// Where the zone's first column starts, or null for the origin.
  final ErgoAnchor? anchor;

  /// The zone's columns, in placement order.
  final List<ErgoColumn> columns;

  /// Key settings per row, by row name, for every column.
  final Map<String, ErgoKey> rows;

  /// Key settings for every key in the zone.
  final ErgoKey key;

  /// How far the zone's points turn about (0, 0) after placement,
  /// in degrees counter-clockwise.
  final double rotate;

  /// A mirror producing a mirrored copy of every point in the zone,
  /// or null for none.
  final ErgoMirror? mirror;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ErgoZone &&
          other.runtimeType == runtimeType &&
          name == other.name &&
          anchor == other.anchor &&
          listEquals(columns, other.columns) &&
          ergoOrderedEquals(rows, other.rows) &&
          key == other.key &&
          rotate == other.rotate &&
          mirror == other.mirror;

  @override
  int get hashCode => Object.hash(
    runtimeType,
    name,
    anchor,
    Object.hashAll(columns),
    ergoOrderedHash(rows),
    key,
    rotate,
    mirror,
  );

  @override
  String toString() => 'ErgoZone($name, columns: ${columns.length})';
}

/// A zone that places keys along a [Path] instead of a column grid.
///
/// The path is given in millimetres, y up, as Ergogen points are.
/// Keys from [keys] sit `spacing` millimetres apart along it
/// (default: the `u` unit), starting [startOffset] millimetres
/// along it, each turned to the path's tangent unless
/// [alignToTangent] is false. This covers arcs, splines and curved
/// rows. The zone's [ErgoZone.rotate] and [ErgoZone.mirror] then
/// apply as they do for a grid zone, and later anchors may
/// reference its points by the names in [keys].
@immutable
class ErgoPathZone extends ErgoZone {
  /// Creates a path zone named [name].
  const ErgoPathZone(
    super.name, {
    required this.path,
    required this.keys,
    this.spacing,
    this.alignToTangent = true,
    this.startOffset = 0,
    super.key,
    super.rotate,
    super.mirror,
  });

  /// The path to place keys along, in millimetres, y up.
  final Path path;

  /// The point names to place, in order along the path.
  final List<String> keys;

  /// The distance between consecutive keys in millimetres, or null
  /// for the `u` unit.
  final double? spacing;

  /// Whether each key turns to the path's tangent at its centre.
  final bool alignToTangent;

  /// How far along the path, in millimetres, the first key sits.
  final double startOffset;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ErgoPathZone &&
          identical(path, other.path) &&
          listEquals(keys, other.keys) &&
          spacing == other.spacing &&
          alignToTangent == other.alignToTangent &&
          startOffset == other.startOffset &&
          name == other.name &&
          key == other.key &&
          rotate == other.rotate &&
          mirror == other.mirror;

  @override
  int get hashCode => Object.hash(
    name,
    path,
    Object.hashAll(keys),
    spacing,
    alignToTangent,
    startOffset,
    key,
    rotate,
    mirror,
  );

  @override
  String toString() => 'ErgoPathZone($name, ${keys.length} keys on a path)';
}

/// An Ergogen-style placement config: units, a global key, zones,
/// and whole-board adjustments.
///
/// Build one in Dart, or parse the `points` section of an Ergogen
/// YAML config with [ErgoConfig.parseYaml], then [resolve] it into
/// millimetre points and turn those into a layout with
/// `ErgoResult.toLayout`.
@immutable
class ErgoConfig {
  /// Creates a config.
  const ErgoConfig({
    this.units = const {},
    this.zones = const [],
    this.key = const ErgoKey(),
    this.rotate = 0,
    this.mirror,
    this.warnings = const [],
  });

  /// Parses the `points` section of an Ergogen YAML [source].
  ///
  /// Supports dotted keys (unnesting), deep extension with
  /// `$unset`, `$extends`, `$skip`, and the `units` and `variables`
  /// sections (variables win). `$params` and `$concat` throw an
  /// `ErgoUnsupportedException`. Everything outside `points` other
  /// than `meta`, `units` and `variables` — outlines, cases, PCBs —
  /// is ignored with a warning that [resolve] carries into the
  /// result.
  factory ErgoConfig.parseYaml(String source) => ergoParseYaml(source);

  /// Extra units and variables, in evaluation order. A unit may
  /// refer only to units before it. Values are numbers or
  /// expression strings.
  ///
  /// The built-in units (`U`, `u`, `cx`, `cy` and the `$default_…`
  /// key defaults) are always present; entries here override them.
  final Map<String, Object> units;

  /// The zones to place, in order.
  final List<ErgoZone> zones;

  /// Key settings for every key in every zone.
  final ErgoKey key;

  /// How far every point turns about (0, 0) after its zone, in
  /// degrees counter-clockwise.
  final double rotate;

  /// A whole-board mirror for points no zone mirrored, or null.
  final ErgoMirror? mirror;

  /// Warnings carried from parsing, such as ignored sections.
  final List<String> warnings;

  /// Resolves the config into millimetre points.
  ///
  /// Merge order for each key: built-in defaults, then [key], the
  /// zone's key, the column's key, the zone's row and the column's
  /// row. Placement follows Ergogen exactly: a column's first row
  /// supplies its spread, stagger, splay and origin; orient, shift
  /// and rotate accumulate down a column; `adjust` applies to a
  /// copy. Zone rotation and mirroring, then the global rotation
  /// and mirror, finish the placement.
  ErgoResult resolve() => ergoResolve(this);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ErgoConfig &&
          ergoOrderedEquals(units, other.units) &&
          listEquals(zones, other.zones) &&
          key == other.key &&
          rotate == other.rotate &&
          mirror == other.mirror &&
          listEquals(warnings, other.warnings);

  @override
  int get hashCode => Object.hash(
    ergoOrderedHash(units),
    Object.hashAll(zones),
    key,
    rotate,
    mirror,
    Object.hashAll(warnings),
  );

  @override
  String toString() => 'ErgoConfig(${zones.length} zones)';
}
