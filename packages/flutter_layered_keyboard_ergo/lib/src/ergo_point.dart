import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show PhysicalKeyboardKey;
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

import 'ergo_deep_value.dart';
import 'ergo_exceptions.dart';
import 'ergo_key.dart';

/// What a resolved point came from: its zone, column and row, its
/// size, and the key data merged for it.
@immutable
class ErgoPointMeta {
  /// Creates metadata.
  const ErgoPointMeta({
    required this.name,
    required this.zone,
    required this.column,
    required this.row,
    required this.colrow,
    required this.width,
    required this.height,
    this.asym = ErgoAsymmetry.both,
    this.isMirrored = false,
    this.tags = const [],
    this.data = const {},
  });

  /// The point's name, such as `matrix_ring_home`.
  final String name;

  /// The zone the point belongs to.
  final String zone;

  /// The column the point belongs to, or empty for a path zone.
  final String column;

  /// The row the point belongs to, or empty for a path zone.
  final String row;

  /// The column-row name, such as `ring_home`.
  final String colrow;

  /// The keycap width in millimetres.
  final double width;

  /// The keycap height in millimetres.
  final double height;

  /// Which side this point is for: `both`, `source` or `clone`.
  final ErgoAsymmetry asym;

  /// Whether this point is a mirrored copy of another point.
  final bool isMirrored;

  /// The tags merged for this key.
  final List<String> tags;

  /// Arbitrary extra data merged for this key, such as nets.
  final Map<String, Object?> data;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ErgoPointMeta &&
          name == other.name &&
          zone == other.zone &&
          column == other.column &&
          row == other.row &&
          colrow == other.colrow &&
          width == other.width &&
          height == other.height &&
          asym == other.asym &&
          isMirrored == other.isMirrored &&
          listEquals(tags, other.tags) &&
          ergoDeepEquals(data, other.data);

  @override
  int get hashCode => Object.hash(
    name,
    zone,
    column,
    row,
    colrow,
    width,
    height,
    asym,
    isMirrored,
    Object.hashAll(tags),
    ergoDeepHash(data),
  );

  @override
  String toString() =>
      'ErgoPointMeta($name, zone: $zone, column: $column, row: $row'
      ', colrow: $colrow, ${width}x$height mm'
      '${asym == ErgoAsymmetry.both ? '' : ', asym: $asym'}'
      '${isMirrored ? ', mirrored' : ''})';
}

/// One resolved key position, in millimetres with y up.
///
/// [r] is the rotation in degrees, counter-clockwise from upright,
/// as Ergogen reports it.
@immutable
class ErgoPoint {
  /// Creates a point at ([x], [y]) turned by [r] degrees.
  const ErgoPoint({
    required this.x,
    required this.y,
    required this.r,
    required this.meta,
  });

  /// The centre's x in millimetres.
  final double x;

  /// The centre's y in millimetres, up.
  final double y;

  /// The rotation in degrees, counter-clockwise.
  final double r;

  /// Where the point came from.
  final ErgoPointMeta meta;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ErgoPoint &&
          x == other.x &&
          y == other.y &&
          r == other.r &&
          meta == other.meta;

  @override
  int get hashCode => Object.hash(x, y, r, meta);

  @override
  String toString() => 'ErgoPoint(${meta.name}, x: $x, y: $y, r: $r)';
}

/// The result of resolving an `ErgoConfig`.
@immutable
class ErgoResult {
  /// Creates a result.
  const ErgoResult({
    required this.points,
    this.warnings = const [],
    this.units = const {},
  });

  /// The resolved points by name, in placement order. Skipped
  /// points are not here.
  final Map<String, ErgoPoint> points;

  /// What was ignored or notable along the way, such as a section
  /// of a YAML config outside `points`.
  final List<String> warnings;

  /// The units the config resolved with, in evaluation order.
  final Map<String, double> units;

  /// The layout these points sit on, fitted to their bounds.
  ///
  /// Each point converts from millimetres (y up, counter-clockwise
  /// rotation) to canvas units: `x / u`, `-y / u`, rotation `-r`
  /// normalized to (-180, 180], and size `width / u` by
  /// `height / u`, where `u` is the resolved `u` unit. Each key is
  /// a `KeySlot` named after its point, centred on the converted
  /// point, on a `CanvasNode.fitted` canvas. Mirrored points keep
  /// their `mirror_` prefix.
  ///
  /// [physicalKeys] is the physical key at each slot, by point name. The
  /// host supplies it; nothing is inferred, since a point's name says
  /// where it is on the board, not which switch it is. A name that is not a
  /// resolved point throws an [ArgumentError].
  KeyboardLayout toLayout({
    String id = 'ergo',
    double padding = 0.25,
    Map<String, PhysicalKeyboardKey> physicalKeys = const {},
  }) {
    for (final name in physicalKeys.keys) {
      if (!points.containsKey(name)) {
        throw ArgumentError.value(
          name,
          'physicalKeys',
          'Unknown point name "$name": this result has no such point',
        );
      }
    }
    final unit = units['u'] ?? 19;
    ergoValidateUnit(unit);
    final children = <CanvasChild>[];
    for (final point in points.values) {
      final width = point.meta.width / unit;
      final height = point.meta.height / unit;
      final cx = point.x / unit;
      final cy = -point.y / unit;
      children.add(
        CanvasChild(
          KeySlot(point.meta.name),
          x: cx - width / 2,
          y: cy - height / 2,
          width: width,
          height: height,
          rotation: _normalizeClockwise(-point.r),
        ),
      );
    }
    return KeyboardLayout(
      id,
      CanvasNode.fitted(children, padding: padding),
      physicalKeys: physicalKeys,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ErgoResult &&
          ergoDeepEquals(points, other.points) &&
          listEquals(warnings, other.warnings) &&
          ergoDeepEquals(units, other.units);

  @override
  int get hashCode => Object.hash(
    ergoDeepHash(points),
    Object.hashAll(warnings),
    ergoDeepHash(units),
  );

  @override
  String toString() => 'ErgoResult(${points.length} points)';
}

double _normalizeClockwise(double degrees) {
  var result = degrees % 360;
  if (result <= -180) result += 360;
  if (result > 180) result -= 360;
  return result;
}

/// Validates the scale used to convert millimetres to layout units.
@internal
void ergoValidateUnit(double unit) {
  if (!unit.isFinite || unit <= 0) {
    throw const ErgoFormatException(
      'must be finite and positive',
      field: 'units.u',
    );
  }
}
