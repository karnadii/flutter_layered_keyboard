import 'dart:math' as math;

import 'dart:ui' show Tangent;

import 'ergo_anchor.dart';
import 'ergo_config.dart';
import 'ergo_deep_value.dart';
import 'ergo_exceptions.dart';
import 'ergo_expression.dart';
import 'ergo_key.dart';
import 'ergo_point.dart';

/// Ergogen's built-in units, in evaluation order.
const _defaultUnits = <String, Object>{
  'U': 19.05,
  'u': 19,
  'cx': 18,
  'cy': 17,
  r'$default_stagger': 0,
  r'$default_spread': 'u',
  r'$default_splay': 0,
  r'$default_height': 'u-1',
  r'$default_width': 'u-1',
  r'$default_padding': 'u',
  r'$default_autobind': 10,
};

/// Evaluates [userUnits] over the built-in defaults, in order.
///
/// A unit may refer only to units before it; a forward reference
/// throws an [ErgoFormatException].
Map<String, double> ergoEvaluateUnits(Map<String, Object> userUnits) {
  final raw = <String, Object>{..._defaultUnits};
  for (final entry in userUnits.entries) {
    raw[entry.key] = entry.value;
  }
  final units = <String, double>{};
  for (final entry in raw.entries) {
    final value = entry.value;
    if (value is num) {
      final evaluated = value.toDouble();
      if (!evaluated.isFinite) {
        throw ErgoFormatException(
          'unit "${entry.key}" must be finite',
          field: 'units.${entry.key}',
        );
      }
      units[entry.key] = evaluated;
    } else if (value is String) {
      try {
        units[entry.key] = ergoEvalExpression(
          value,
          units,
          field: 'units.${entry.key}',
        );
      } on ErgoFormatException catch (error) {
        throw ErgoFormatException(
          'unit "${entry.key}": ${error.reason}',
          field: 'units.${entry.key}',
        );
      }
    } else {
      throw ErgoFormatException(
        'unit "${entry.key}" must be a number or an expression',
        field: 'units.${entry.key}',
      );
    }
  }
  return Map<String, double>.unmodifiable(units);
}

/// Inserts [point] under [name] in [points], throwing an
/// [ErgoFormatException] naming the point and its [zone] when [name]
/// is already taken, as Ergogen rejects duplicate point names.
void _insertPoint(
  Map<String, _Work> points,
  String name,
  _Work point, {
  required String zone,
}) {
  if (points.containsKey(name)) {
    throw ErgoFormatException(
      'key "$name" in zone "$zone" defined more than once',
      field: 'points.zones.$zone',
    );
  }
  points[name] = point;
}

/// Resolves [config] into points. See `ErgoConfig.resolve`.
ErgoResult ergoResolve(ErgoConfig config) {
  final units = ergoEvaluateUnits(config.units);
  final points = <String, _Work>{};

  for (final zone in config.zones) {
    final List<_Work> fresh;
    if (zone is ErgoPathZone) {
      fresh = _renderPathZone(zone, units);
    } else {
      final anchor = _resolveAnchor(
        zone.anchor ?? const ErgoAnchor(),
        start: _Work.empty(),
        points: points,
        units: units,
        name: 'points.zones.${zone.name}.anchor',
      );
      fresh = _simplifyNames(_renderZone(config, zone, anchor, points, units));
    }
    _finishZone(zone, fresh, points, units);
  }

  if (config.rotate != 0) {
    for (final point in points.values.toList()) {
      point.rotateBy(config.rotate, originX: 0, originY: 0);
    }
  }

  final mirror = config.mirror;
  if (mirror != null) {
    final axis = _parseAxis(mirror, points, units, 'points.mirror');
    final snapshot = points.values.toList();
    for (final point in snapshot) {
      if (point.meta.mirrored == null) {
        final mirrored = _performMirror(point, axis, units);
        if (mirrored != null) {
          _insertPoint(
            points,
            mirrored.$1,
            mirrored.$2,
            zone: mirrored.$2.meta.zone,
          );
        }
      }
    }
  }

  final filtered = <String, ErgoPoint>{};
  for (final entry in points.entries) {
    if (entry.value.meta.skip) continue;
    filtered[entry.key] = ErgoPoint(
      x: entry.value.x,
      y: entry.value.y,
      r: entry.value.r,
      meta: _publicMeta(entry.value.meta),
    );
  }

  return ErgoResult(
    points: Map<String, ErgoPoint>.unmodifiable(filtered),
    warnings: List<String>.unmodifiable(config.warnings),
    units: units,
  );
}

// ---------------------------------------------------------------------
// Working points: Ergogen [x, y, r] with mutable metadata.

class _Meta {
  _Meta({
    required this.name,
    required this.zone,
    required this.column,
    required this.row,
    required this.colrow,
    required this.width,
    required this.height,
    this.asym = 'both',
    this.skip = false,
    this.mirrored,
    this.tags = const [],
    this.data = const {},
    this.mirrorKey,
  });

  /// An empty meta, for points built by anchors.
  _Meta.empty()
    : name = '',
      zone = '',
      column = '',
      row = '',
      colrow = '',
      width = 0,
      height = 0,
      asym = 'both',
      skip = false,
      mirrored = null,
      tags = const [],
      data = const {},
      mirrorKey = null;

  String name;
  String zone;
  String column;
  String row;
  String colrow;
  double width;
  double height;
  String asym;
  bool skip;
  bool? mirrored;
  List<String> tags;
  Map<String, Object?> data;
  ErgoKey? mirrorKey;

  _Meta clone() => _Meta(
    name: name,
    zone: zone,
    column: column,
    row: row,
    colrow: colrow,
    width: width,
    height: height,
    asym: asym,
    skip: skip,
    mirrored: mirrored,
    tags: List<String>.of(tags),
    data: ergoDeepCopy(data) as Map<String, Object?>,
    mirrorKey: mirrorKey,
  );
}

class _Work {
  _Work(this.x, this.y, this.r, this.meta);

  factory _Work.empty() => _Work(0, 0, 0, _Meta.empty());

  double x;
  double y;
  double r;
  _Meta meta;

  _Work clone() => _Work(x, y, r, meta.clone());

  void shiftBy(
    double sx,
    double sy, {
    bool relative = true,
    bool resist = false,
  }) {
    var vx = sx;
    final vy = sy;
    if (!resist && meta.mirrored == true) vx = -vx;
    var dx = vx;
    var dy = vy;
    if (relative) {
      final rotated = _rotateVector(vx, vy, r);
      dx = rotated.$1;
      dy = rotated.$2;
    }
    x += dx;
    y += dy;
  }

  void rotateBy(
    double angle, {
    bool resist = false,
    double? originX,
    double? originY,
  }) {
    var a = angle;
    if (!resist && meta.mirrored == true) a = -a;
    if (originX != null && originY != null) {
      final rotated = _rotatePoint(x, y, a, originX, originY);
      x = rotated.$1;
      y = rotated.$2;
    }
    r += a;
  }

  void mirrorAcross(double axis) {
    x = 2 * axis - x;
    r = -r;
  }

  double angleTo(_Work other) {
    final dx = other.x - x;
    final dy = other.y - y;
    return -math.atan2(dx, dy) * 180 / math.pi;
  }
}

(double, double) _rotateVector(double x, double y, double degrees) {
  if (degrees == 0) return (x, y);
  final rad = degrees * math.pi / 180;
  final c = math.cos(rad);
  final s = math.sin(rad);
  return (x * c - y * s, x * s + y * c);
}

(double, double) _rotatePoint(
  double x,
  double y,
  double degrees,
  double originX,
  double originY,
) {
  final rotated = _rotateVector(x - originX, y - originY, degrees);
  return (originX + rotated.$1, originY + rotated.$2);
}

// ---------------------------------------------------------------------
// Anchors.

_Work _resolveAnchor(
  ErgoAnchor anchor, {
  required _Work start,
  required Map<String, _Work> points,
  required Map<String, double> units,
  required String name,
}) {
  if (anchor.isUnset) return start.clone();

  if (anchor.isChain) {
    var current = start.clone();
    var index = 1;
    for (final step in anchor.chainParts) {
      current = _resolveAnchor(
        step,
        start: current,
        points: points,
        units: units,
        name: '$name[${index++}]',
      );
    }
    return current;
  }

  if (anchor.ref != null && anchor.aggregate != null) {
    throw ErgoFormatException(
      'fields "ref" and "aggregate" cannot appear together',
      field: name,
    );
  }

  _Work point;
  if (anchor.ref != null) {
    final target = points[anchor.ref!];
    if (target == null) {
      throw ErgoFormatException(
        'unknown point reference "${anchor.ref}"',
        field: name,
      );
    }
    point = target.clone();
  } else if (anchor.refAnchor != null) {
    point = _resolveAnchor(
      anchor.refAnchor!,
      start: start,
      points: points,
      units: units,
      name: '$name.ref',
    );
  } else if (anchor.aggregate != null) {
    point = _resolveAggregate(
      anchor.aggregate!,
      start: start,
      points: points,
      units: units,
      name: '$name.aggregate',
    );
  } else {
    point = start.clone();
  }

  final resist = anchor.resist;

  void rotator(Object? value, String fieldName) {
    if (value == null) return;
    final numeric = _numericOrNull(value, units);
    if (numeric != null) {
      point.rotateBy(numeric, resist: resist);
    } else {
      final target = _resolveAnchor(
        _asAnchor(value, fieldName),
        start: start,
        points: points,
        units: units,
        name: fieldName,
      );
      point.r = point.angleTo(target);
    }
  }

  rotator(anchor.orient, '$name.orient');
  final shift = anchor.shift;
  if (shift != null) {
    final xy = _evalShift(shift, units, '$name.shift');
    point.shiftBy(xy.$1, xy.$2, resist: resist);
  }
  rotator(anchor.rotate, '$name.rotate');

  final affect = anchor.affect;
  if (affect != null) {
    final candidate = point;
    point = start.clone();
    point.meta = candidate.meta;
    for (final ch in affect.split('')) {
      switch (ch) {
        case 'x':
          point.x = candidate.x;
        case 'y':
          point.y = candidate.y;
        case 'r':
          point.r = candidate.r;
        default:
          throw ErgoFormatException(
            'affect should contain only x, y and r, got "$ch"',
            field: '$name.affect',
          );
      }
    }
  }

  return point;
}

double? _numericOrNull(Object value, Map<String, double> units) {
  if (value is num) {
    final result = value.toDouble();
    return result.isFinite ? result : null;
  }
  if (value is String) return ergoTryEvalExpression(value, units);
  return null;
}

ErgoAnchor _asAnchor(Object value, String field) {
  if (value is ErgoAnchor) return value;
  if (value is String) return ErgoAnchor(ref: value);
  if (value is List) {
    return ErgoAnchor.chain([for (final e in value) _asAnchor(e, field)]);
  }
  throw ErgoFormatException('expected a point name or an anchor', field: field);
}

_Work _resolveAggregate(
  ErgoAggregate aggregate, {
  required _Work start,
  required Map<String, _Work> points,
  required Map<String, double> units,
  required String name,
}) {
  final method = aggregate.effectiveMethod;
  if (method != 'average' && method != 'intersect') {
    throw ErgoFormatException(
      'unknown aggregator method "$method"',
      field: name,
    );
  }
  final parts = <_Work>[];
  var index = 1;
  for (final part in aggregate.parts) {
    parts.add(
      _resolveAnchor(
        _asAnchor(part, '$name.parts[$index]'),
        start: start,
        points: points,
        units: units,
        name: '$name.parts[${index++}]',
      ),
    );
  }
  if (method == 'average') {
    if (parts.isEmpty) return _Work.empty();
    var x = 0.0;
    var y = 0.0;
    var r = 0.0;
    for (final part in parts) {
      x += part.x;
      y += part.y;
      r += part.r;
    }
    final count = parts.length;
    return _Work(x / count, y / count, r / count, _Meta.empty());
  }
  if (parts.length != 2) {
    throw ErgoFormatException(
      'intersect expects exactly two parts, but it got ${parts.length}',
      field: name,
    );
  }
  final first = parts[0];
  final second = parts[1];
  final d1 = _rotateVector(0, 1, first.r);
  final d2 = _rotateVector(0, 1, second.r);
  final denom = d1.$1 * d2.$2 - d1.$2 * d2.$1;
  if (denom == 0) {
    throw ErgoFormatException('the points do not intersect', field: name);
  }
  final ex = second.x - first.x;
  final ey = second.y - first.y;
  final t = (ex * d2.$2 - ey * d2.$1) / denom;
  return _Work(first.x + t * d1.$1, first.y + t * d1.$2, 0, _Meta.empty());
}

(double, double) _evalShift(
  Object value,
  Map<String, double> units,
  String field,
) {
  if (value is List) {
    if (value.length != 2) {
      throw ErgoFormatException(
        'shift should be an array of length 2',
        field: field,
      );
    }
    return (
      _evalCoord(value[0], units, field),
      _evalCoord(value[1], units, field),
    );
  }
  final single = ergoEvalValue(value, units, field);
  return (single, single);
}

double _evalCoord(Object? value, Map<String, double> units, String field) {
  if (value == null || ergoIsUnset(value)) return 0;
  return ergoEvalValue(value, units, field);
}

// ---------------------------------------------------------------------
// Zones.

class _KeySpec {
  _KeySpec({
    required this.stagger,
    required this.spread,
    required this.splay,
    required this.originX,
    required this.originY,
    required this.orient,
    required this.shiftX,
    required this.shiftY,
    required this.rotate,
    required this.adjust,
    required this.padding,
    required this.width,
    required this.height,
    required this.skip,
    required this.asym,
    required this.mirrorKey,
    required this.tags,
    required this.data,
    required this.name,
    required this.colrow,
  });

  final double stagger;
  final double spread;
  final double splay;
  final double originX;
  final double originY;
  final double orient;
  final double shiftX;
  final double shiftY;
  final double rotate;
  final ErgoAnchor adjust;
  final double padding;
  final double width;
  final double height;
  final bool skip;
  final String asym;
  final ErgoKey? mirrorKey;
  final List<String> tags;
  final Map<String, Object?> data;
  final String name;
  final String colrow;
}

String _canonicalAsym(String raw, String field) => switch (raw) {
  'both' => 'both',
  'source' || 'origin' || 'base' || 'primary' || 'left' => 'source',
  'clone' || 'image' || 'derived' || 'secondary' || 'right' => 'clone',
  _ => throw ErgoFormatException(
    'asym should be one of [both, source, clone], got "$raw"',
    field: field,
  ),
};

String _template(String text, String Function(String path) lookup) =>
    text.replaceAllMapped(
      RegExp(r'\{\{([^}]*)\}\}'),
      (match) => lookup(match.group(1)!.trim()),
    );

Object? _deepLookup(Object? root, List<String> segments) {
  var current = root;
  for (final segment in segments) {
    if (current is Map) {
      current = current[segment];
    } else {
      return null;
    }
  }
  return current;
}

Object? _templateValue(Object? value, String Function(String path) lookup) {
  if (value is String) return _template(value, lookup);
  if (value is List) {
    return [for (final e in value) _templateValue(e, lookup)];
  }
  if (value is Map) {
    return {
      for (final e in value.entries) e.key: _templateValue(e.value, lookup),
    };
  }
  return value;
}

_KeySpec _evaluateKey({
  required ErgoKey merged,
  required String zoneName,
  required String columnName,
  required String rowName,
  required Map<String, double> units,
}) {
  final fieldBase = 'points.zones.$zoneName.$columnName.$rowName';
  double numField(Object? value, double fallback, String name) => value == null
      ? fallback
      : ergoEvalValue(value, units, '$fieldBase.$name');

  (double, double) xyField(Object? value, String name) {
    if (value == null) return (0, 0);
    if (value is List) {
      if (value.length != 2) {
        throw ErgoFormatException(
          '$name should be an array of length 2',
          field: '$fieldBase.$name',
        );
      }
      return (
        _evalCoord(value[0], units, '$fieldBase.$name'),
        _evalCoord(value[1], units, '$fieldBase.$name'),
      );
    }
    final single = ergoEvalValue(value, units, '$fieldBase.$name');
    return (single, single);
  }

  final origin = xyField(merged.origin, 'origin');
  final shift = xyField(merged.shift, 'shift');

  final colrowRaw = merged.colrow ?? '{{col.name}}_{{row}}';
  final nameRaw = merged.name ?? '{{zone.name}}_{{colrow}}';
  final data = merged.data ?? const <String, Object?>{};

  String lookup(String path, String colrowNow, String nameNow) {
    final segments = path.split('.');
    if (segments[0] == 'zone') {
      return segments.length > 1 && segments[1] == 'name' ? zoneName : '';
    }
    if (segments[0] == 'col') {
      return segments.length > 1 && segments[1] == 'name' ? columnName : '';
    }
    if (path == 'row') return rowName;
    if (path == 'colrow') return colrowNow;
    if (path == 'name') return nameNow;
    final value = _deepLookup(data, segments);
    return value?.toString() ?? '';
  }

  final colrow = _template(colrowRaw, (p) => lookup(p, colrowRaw, nameRaw));
  final name = _template(nameRaw, (p) => lookup(p, colrow, nameRaw));

  String templated(String text) =>
      _template(text, (p) => lookup(p, colrow, name));

  final templatedData = <String, Object?>{
    for (final entry in data.entries)
      entry.key: _templateValue(entry.value, (p) => lookup(p, colrow, name)),
  };

  return _KeySpec(
    stagger: numField(merged.stagger, units[r'$default_stagger']!, 'stagger'),
    spread: numField(merged.spread, units[r'$default_spread']!, 'spread'),
    splay: numField(merged.splay, units[r'$default_splay']!, 'splay'),
    originX: origin.$1,
    originY: origin.$2,
    orient: numField(merged.orient, 0, 'orient'),
    shiftX: shift.$1,
    shiftY: shift.$2,
    rotate: numField(merged.rotate, 0, 'rotate'),
    adjust: merged.adjust ?? const ErgoAnchor(),
    padding: numField(merged.padding, units[r'$default_padding']!, 'padding'),
    width: numField(merged.width, units[r'$default_width']!, 'width'),
    height: numField(merged.height, units[r'$default_height']!, 'height'),
    skip: merged.skip ?? false,
    asym: _canonicalAsym(merged.asym ?? 'both', '$fieldBase.asym'),
    mirrorKey: merged.mirror,
    tags: [for (final tag in merged.tags ?? const <String>[]) templated(tag)],
    data: templatedData,
    name: name,
    colrow: colrow,
  );
}

ErgoKey _defaultKey(Map<String, double> units) => ErgoKey(
  stagger: units[r'$default_stagger'],
  spread: units[r'$default_spread'],
  splay: units[r'$default_splay'],
  origin: const [0, 0],
  orient: 0,
  shift: const [0, 0],
  rotate: 0,
  adjust: const ErgoAnchor(),
  width: units[r'$default_width'],
  height: units[r'$default_height'],
  padding: units[r'$default_padding'],
  skip: false,
  asym: 'both',
  colrow: '{{col.name}}_{{row}}',
  name: '{{zone.name}}_{{colrow}}',
);

class _Rotation {
  const _Rotation(this.angle, this.originX, this.originY);
  final double angle;
  final double originX;
  final double originY;
}

List<String> _actualRows(ErgoZone zone, ErgoColumn column) {
  final rows = <String>[];
  for (final name in zone.rows.keys) {
    if (!(column.rows[name]?.isUnset ?? false)) rows.add(name);
  }
  for (final name in column.rows.keys) {
    if (!rows.contains(name) && !(column.rows[name]?.isUnset ?? false)) {
      rows.add(name);
    }
  }
  if (rows.isEmpty) rows.add('default');
  return rows;
}

List<_Work> _renderZone(
  ErgoConfig config,
  ErgoZone zone,
  _Work zoneAnchorPoint,
  Map<String, _Work> points,
  Map<String, double> units,
) {
  final rotations = <_Rotation>[
    _Rotation(zoneAnchorPoint.r, zoneAnchorPoint.x, zoneAnchorPoint.y),
  ];
  final zoneAnchor = zoneAnchorPoint.clone()..r = 0;

  final columns = zone.columns.isEmpty
      ? const [ErgoColumn('default')]
      : zone.columns;

  final rendered = <String, _Work>{};
  var firstColumn = true;

  for (final column in columns) {
    final rowNames = _actualRows(zone, column);
    final specs = <_KeySpec>[];
    for (final rowName in rowNames) {
      var merged = _defaultKey(
        units,
      ).extend(config.key).extend(zone.key).extend(column.key);
      final zoneRow = zone.rows[rowName];
      if (zoneRow != null) merged = merged.extend(zoneRow);
      final columnRow = column.rows[rowName];
      if (columnRow != null) merged = merged.extend(columnRow);
      specs.add(
        _evaluateKey(
          merged: merged,
          zoneName: zone.name,
          columnName: column.name,
          rowName: rowName,
          units: units,
        ),
      );
    }

    if (!firstColumn) zoneAnchor.x += specs.first.spread;
    zoneAnchor.y += specs.first.stagger;
    final colAnchor = zoneAnchor.clone();

    if (specs.first.splay != 0) {
      final originPoint = colAnchor.clone()
        ..shiftBy(specs.first.originX, specs.first.originY, relative: false);
      var cx = originPoint.x;
      var cy = originPoint.y;
      for (final rotation in rotations) {
        final rotated = _rotatePoint(
          cx,
          cy,
          rotation.angle,
          rotation.originX,
          rotation.originY,
        );
        cx = rotated.$1;
        cy = rotated.$2;
      }
      rotations.add(_Rotation(specs.first.splay, cx, cy));
    }

    var running = colAnchor.clone();
    for (final rotation in rotations) {
      running.rotateBy(
        rotation.angle,
        originX: rotation.originX,
        originY: rotation.originY,
      );
    }

    for (var i = 0; i < specs.length; i++) {
      final spec = specs[i];
      var point = running.clone();
      point.r += spec.orient;
      point.shiftBy(spec.shiftX, spec.shiftY);
      point.r += spec.rotate;

      running = point.clone();

      // Ergogen resolves a key's adjust against no earlier points:
      // it can shift and turn the running point, nothing else.
      point = _resolveAnchor(
        spec.adjust,
        start: point,
        points: const {},
        units: units,
        name: '${spec.name}.adjust',
      );
      point.meta = _Meta(
        name: spec.name,
        zone: zone.name,
        column: column.name,
        row: rowNames[i],
        colrow: spec.colrow,
        width: spec.width,
        height: spec.height,
        asym: spec.asym,
        skip: spec.skip,
        tags: spec.tags,
        data: spec.data,
        mirrorKey: spec.mirrorKey,
      );
      _insertPoint(rendered, spec.name, point, zone: zone.name);

      running.shiftBy(0, spec.padding);
    }

    firstColumn = false;
  }

  return rendered.values.toList();
}

List<_Work> _simplifyNames(List<_Work> points) {
  final map = <String, _Work>{};
  for (final point in points) {
    _insertPoint(map, point.meta.name, point, zone: point.meta.zone);
  }
  var changed = true;
  while (changed) {
    changed = false;
    for (final name in map.keys.where((k) => k.endsWith('_default')).toList()) {
      final point = map.remove(name)!;
      final shortened = name.substring(0, name.length - '_default'.length);
      point.meta.name = shortened;
      _insertPoint(map, shortened, point, zone: point.meta.zone);
      changed = true;
    }
  }
  return map.values.toList();
}

List<_Work> _renderPathZone(ErgoPathZone zone, Map<String, double> units) {
  final spacing = zone.spacing ?? units['u']!;
  if (!(spacing > 0) || !spacing.isFinite) {
    throw ErgoFormatException(
      'path zone "${zone.name}" spacing must be positive',
      field: 'points.zones.${zone.name}.spacing',
    );
  }
  if (!(zone.startOffset >= 0) || !zone.startOffset.isFinite) {
    throw ErgoFormatException(
      'path zone "${zone.name}" startOffset must not be negative',
      field: 'points.zones.${zone.name}.startOffset',
    );
  }
  final width = zone.key.width == null
      ? units[r'$default_width']!
      : ergoEvalValue(
          zone.key.width,
          units,
          'points.zones.${zone.name}.key.width',
        );
  final height = zone.key.height == null
      ? units[r'$default_height']!
      : ergoEvalValue(
          zone.key.height,
          units,
          'points.zones.${zone.name}.key.height',
        );

  final metrics = zone.path.computeMetrics().toList();
  var total = 0.0;
  for (final metric in metrics) {
    total += metric.length;
  }

  final rendered = <_Work>[];
  for (var i = 0; i < zone.keys.length; i++) {
    final keyName = zone.keys[i];
    final distance = zone.startOffset + i * spacing;
    if (distance > total + 1e-9) {
      throw ErgoFormatException(
        'path zone "${zone.name}": key "$keyName" at $distance mm is '
        'beyond the path length $total mm',
        field: 'points.zones.${zone.name}',
      );
    }
    var remaining = distance;
    Tangent? tangent;
    for (var m = 0; m < metrics.length; m++) {
      final metric = metrics[m];
      if (remaining <= metric.length || m == metrics.length - 1) {
        tangent = metric.getTangentForOffset(
          remaining.clamp(0, metric.length).toDouble(),
        );
        break;
      }
      remaining -= metric.length;
    }
    if (tangent == null) {
      throw ErgoFormatException(
        'path zone "${zone.name}": no tangent at $distance mm',
        field: 'points.zones.${zone.name}',
      );
    }
    final position = tangent.position;
    // Tangent.angle negates atan2 by convention; the path is given
    // y up, so the counter-clockwise rotation of the tangent vector
    // is the key's r.
    final double r = zone.alignToTangent
        ? math.atan2(tangent.vector.dy, tangent.vector.dx) * 180 / math.pi
        : 0;

    String lookup(String path) {
      final segments = path.split('.');
      if (segments[0] == 'zone') {
        return segments.length > 1 && segments[1] == 'name' ? zone.name : '';
      }
      if (path == 'colrow' || path == 'name') return keyName;
      if (path == 'row' || path == 'col.name') return '';
      final value = _deepLookup(zone.key.data, segments);
      return value?.toString() ?? '';
    }

    final data = <String, Object?>{
      for (final entry in (zone.key.data ?? const <String, Object?>{}).entries)
        entry.key: _templateValue(entry.value, lookup),
    };
    rendered.add(
      _Work(
        position.dx.toDouble(),
        position.dy.toDouble(),
        r,
        _Meta(
          name: keyName,
          zone: zone.name,
          column: '',
          row: '',
          colrow: keyName,
          width: width,
          height: height,
          tags: [
            for (final tag in zone.key.tags ?? const <String>[])
              _template(tag, lookup),
          ],
          data: data,
          mirrorKey: zone.key.mirror,
        ),
      ),
    );
  }
  return rendered;
}

// ---------------------------------------------------------------------
// Zone finishing, axes and mirroring.

void _finishZone(
  ErgoZone zone,
  List<_Work> fresh,
  Map<String, _Work> points,
  Map<String, double> units,
) {
  if (zone.rotate != 0) {
    for (final point in fresh) {
      point.rotateBy(zone.rotate, originX: 0, originY: 0);
    }
  }
  for (final point in fresh) {
    _insertPoint(points, point.meta.name, point, zone: zone.name);
  }
  final mirror = zone.mirror;
  if (mirror != null) {
    final axis = _parseAxis(
      mirror,
      points,
      units,
      'points.zones.${zone.name}.mirror',
    );
    for (final point in fresh) {
      final mirrored = _performMirror(point, axis, units);
      if (mirrored != null) {
        _insertPoint(points, mirrored.$1, mirrored.$2, zone: zone.name);
      }
    }
  }
}

double _parseAxis(
  ErgoMirror mirror,
  Map<String, _Work> points,
  Map<String, double> units,
  String field,
) {
  if (mirror.x != null) return mirror.x!;
  final anchor = _resolveAnchor(
    mirror.ref ?? const ErgoAnchor(),
    start: _Work.empty(),
    points: points,
    units: units,
    name: field,
  );
  return anchor.x + mirror.distance / 2;
}

(String, _Work)? _performMirror(
  _Work point,
  double axis,
  Map<String, double> units,
) {
  point.meta.mirrored = false;
  if (point.meta.asym == 'source') return null;

  final copy = point.clone()..mirrorAcross(axis);
  final mirroredName = 'mirror_${point.meta.name}';
  String? colrowOverride;

  final config = copy.meta.mirrorKey;
  if (config != null) {
    if (config.width != null) {
      copy.meta.width = ergoEvalValue(
        config.width,
        units,
        '$mirroredName.width',
      );
    }
    if (config.height != null) {
      copy.meta.height = ergoEvalValue(
        config.height,
        units,
        '$mirroredName.height',
      );
    }
    if (config.tags != null) copy.meta.tags = List<String>.of(config.tags!);
    if (config.data != null) {
      copy.meta.data = _mergePlainMaps(copy.meta.data, config.data!);
    }
    if (config.skip != null) copy.meta.skip = config.skip!;
    if (config.asym != null) {
      copy.meta.asym = _canonicalAsym(config.asym!, '$mirroredName.asym');
    }
    colrowOverride = config.colrow;
  }

  copy.meta.name = mirroredName;
  copy.meta.colrow = 'mirror_${colrowOverride ?? copy.meta.colrow}';
  copy.meta.mirrored = true;

  if (point.meta.asym == 'clone') point.meta.skip = true;
  return (mirroredName, copy);
}

Map<String, Object?> _mergePlainMaps(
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
    } else if (value is Map && result[entry.key] is Map) {
      result[entry.key] = _mergePlainMaps(
        {
          for (final e in (result[entry.key]! as Map).entries)
            e.key.toString(): e.value as Object?,
        },
        {for (final e in value.entries) e.key.toString(): e.value as Object?},
      );
    } else if (result.containsKey(entry.key) &&
        result[entry.key] is List &&
        value is List) {
      final merged = List<Object?>.of(result[entry.key]! as List);
      final theirs = value;
      for (var i = 0; i < theirs.length; i++) {
        if (i < merged.length) {
          merged[i] = ergoDeepCopy(theirs[i]);
        } else {
          merged.add(ergoDeepCopy(theirs[i]));
        }
      }
      result[entry.key] = merged;
    } else {
      result[entry.key] = ergoDeepCopy(value);
    }
  }
  return result;
}

ErgoPointMeta _publicMeta(_Meta meta) => ErgoPointMeta(
  name: meta.name,
  zone: meta.zone,
  column: meta.column,
  row: meta.row,
  colrow: meta.colrow,
  width: meta.width,
  height: meta.height,
  asym: meta.asym,
  isMirrored: meta.mirrored == true,
  tags: List<String>.unmodifiable(meta.tags),
  data: Map<String, Object?>.unmodifiable(
    ergoDeepCopy(meta.data) as Map<String, Object?>,
  ),
);
