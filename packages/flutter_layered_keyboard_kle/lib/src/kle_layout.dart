import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show Color, Offset, Rect;
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

import 'kle_format_exception.dart';
import 'kle_json_parser.dart';
import 'kle_key.dart';

/// The metadata object KLE writes as the first element of a layout.
///
/// KLE calls the background color `backcolor`; here it is
/// [backgroundColor]. Everything else the source carried — radii,
/// switch brands, plate and PCB flags, and any keys this package does
/// not know — stays in [extras] as raw parsed values.
@immutable
class KleMetadata {
  /// Creates metadata; every field is optional.
  const KleMetadata({
    this.name,
    this.author,
    this.notes,
    this.backgroundColor,
    this.extras = const {},
  });

  /// The layout's name, or null.
  final String? name;

  /// The layout's author, or null.
  final String? author;

  /// The layout's notes, or null.
  final String? notes;

  /// The editor background color, or null.
  final Color? backgroundColor;

  /// Every other metadata entry, as parsed.
  final Map<String, Object?> extras;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is KleMetadata &&
          other.name == name &&
          other.author == author &&
          other.notes == notes &&
          other.backgroundColor == backgroundColor &&
          mapEquals(other.extras, extras);

  @override
  int get hashCode => Object.hash(
    name,
    author,
    notes,
    backgroundColor,
    Object.hashAllUnordered(
      extras.entries.map((entry) => Object.hash(entry.key, entry.value)),
    ),
  );

  @override
  String toString() =>
      'KleMetadata(name: $name, author: $author, extras: ${extras.length})';
}

/// A keyboard-layout-editor.com (KLE) layout, parsed.
///
/// Build one with [KleLayout.parse], then turn it into the core's
/// geometry with [toLayout] and its bindings with [toLayer]. The two
/// are separate, as in the core: a layout is geometry, a layer is
/// bindings on a layout. A host registers both on a `Keymap`:
///
/// ```dart
/// final kle = KleLayout.parse(source);
/// final keymap = Keymap(
///   name: 'imported',
///   layers: [kle.toLayer('base', layoutId: 'kle')],
///   layouts: [kle.toLayout()],
/// );
/// ```
@immutable
class KleLayout {
  /// Creates a layout from already-parsed [keys] and [metadata].
  const KleLayout({required this.keys, this.metadata = const KleMetadata()});

  /// Parses KLE [source]: standard JSON, or KLE's lenient form with
  /// unquoted keys (and, as in KLE's raw-data tab, without the outer
  /// brackets).
  ///
  /// Positions follow KLE exactly. `x` and `y` in a property bag are
  /// deltas added to the cursor; after each key the cursor advances by
  /// that key's primary width; `w` and `h` return to 1 and `x2`, `y2`,
  /// `w2`, `h2`, `n`, `l` and `d` return to unset after each key, while
  /// `r`, `rx`, `ry`, `a`, `c` and `g` carry over. At the end of a row
  /// the cursor drops one row and returns to `rx`; an `rx` or `ry` in
  /// a row's first property bag puts the cursor back at the rotation
  /// origin. A bag applies in KLE's fixed order (`r`, `rx`, `ry`, `a`,
  /// fonts, profile, `c`, `t`, `x`, `y`, `w`, `h`, `x2`, `y2`, `w2`,
  /// `h2`, `n`, `l`, `d`, `g`) whatever order its keys are written in,
  /// and most properties apply only when truthy — `r`, `rx`, `ry`, `a`
  /// and `g` apply whenever present. Legend lines map to the twelve
  /// slots through KLE's alignment table for `a` from 0 to 7, and a
  /// line whose slot the table marks -1 is dropped.
  ///
  /// Decal keys (`d`) take part in the cursor walk but are not in
  /// [keys]. Bad input throws a [KleFormatException]: a metadata
  /// object anywhere but first, an `r`, `rx` or `ry` outside a row's
  /// first element, a property of the wrong type or shape, or text
  /// that is not a value at all.
  factory KleLayout.parse(String source) {
    if (source.trim().isEmpty) {
      throw const KleFormatException(
        row: -1,
        key: null,
        reason: 'expected a value at offset 0',
      );
    }
    final decoded = _decodeLayout(source);

    var metadata = const KleMetadata();
    final keys = <KleKey>[];

    // Carried-over state.
    var cursorX = 0.0;
    var cursorY = 0.0;
    var rotation = 0.0;
    var rotationX = 0.0;
    var rotationY = 0.0;
    var align = 4;
    Color? color;
    var ghost = false;

    // Per-key state, reset after every key string.
    var width = 1.0;
    var height = 1.0;
    double? x2;
    double? y2;
    double? width2;
    double? height2;
    var nub = false;
    var decal = false;

    KleFormatException bad(int row, int? key, String reason) =>
        KleFormatException(row: row, key: key, reason: reason);

    double? numProp(Map<String, Object?> bag, String name, int row, int key) {
      final value = bag[name];
      if (value == null) return null;
      if (value is num) {
        if (!value.isFinite) {
          throw bad(row, key, 'property "$name" must be finite');
        }
        return value.toDouble();
      }
      throw bad(row, key, 'property "$name" must be a number');
    }

    void applyBag(
      Map<String, Object?> bag, {
      required int row,
      required int key,
    }) {
      if (key != 0 &&
          (bag['r'] != null || bag['rx'] != null || bag['ry'] != null)) {
        throw bad(
          row,
          key,
          'rotation can only be specified in the first property bag '
          'of a row',
        );
      }
      final r = numProp(bag, 'r', row, key);
      if (r != null) rotation = r;
      final rx = numProp(bag, 'rx', row, key);
      if (rx != null) rotationX = rx;
      final ry = numProp(bag, 'ry', row, key);
      if (ry != null) rotationY = ry;
      if (rx != null || ry != null) {
        cursorX = rotationX;
        cursorY = rotationY;
      }
      final a = bag['a'];
      if (a != null) {
        if (a is! num || !a.isFinite) {
          throw bad(row, key, 'property "a" must be a number from 0 to 7');
        }
        if (a.truncateToDouble() != a.toDouble() || a < 0 || a > 7) {
          throw bad(row, key, 'property "a" must be an integer from 0 to 7');
        }
        align = a.toInt();
      }
      // f, f2, fa, p, t, sm, sb and st are read by the editor to draw
      // legends; they do not change where a key is or what it says
      // here, so they are accepted and ignored.
      final c = bag['c'];
      if (c != null) {
        if (c is! String) {
          throw bad(row, key, 'property "c" must be a color string');
        }
        if (c.isNotEmpty) color = _parseColor(c, row, key);
      }
      final dx = numProp(bag, 'x', row, key);
      if (dx != null && dx != 0) cursorX += dx;
      final dy = numProp(bag, 'y', row, key);
      if (dy != null && dy != 0) cursorY += dy;
      final w = numProp(bag, 'w', row, key);
      if (w != null && w != 0) {
        if (w <= 0) throw bad(row, key, 'property "w" must be positive');
        width = w;
        // In KLE, w also sets the second rectangle's width; a later
        // w2 in the same or a following bag overrides it again.
        width2 = null;
      }
      final h = numProp(bag, 'h', row, key);
      if (h != null && h != 0) {
        if (h <= 0) throw bad(row, key, 'property "h" must be positive');
        height = h;
        height2 = null;
      }
      final newX2 = numProp(bag, 'x2', row, key);
      if (newX2 != null && newX2 != 0) x2 = newX2;
      final newY2 = numProp(bag, 'y2', row, key);
      if (newY2 != null && newY2 != 0) y2 = newY2;
      final newW2 = numProp(bag, 'w2', row, key);
      if (newW2 != null && newW2 != 0) {
        if (newW2 <= 0) throw bad(row, key, 'property "w2" must be positive');
        width2 = newW2;
      }
      final newH2 = numProp(bag, 'h2', row, key);
      if (newH2 != null && newH2 != 0) {
        if (newH2 <= 0) throw bad(row, key, 'property "h2" must be positive');
        height2 = newH2;
      }
      bool? boolProp(String name) {
        final value = bag[name];
        if (value == null) return null;
        if (value is! bool) {
          throw bad(row, key, 'property "$name" must be true or false');
        }
        return value;
      }

      if (boolProp('n') ?? false) nub = true;
      // l (stepped in the editor) needs no state here: a stepped key
      // is recognised by its second rectangle differing.
      if (boolProp('d') ?? false) decal = true;
      final g = boolProp('g');
      if (g != null) ghost = g;
    }

    var dataRow = 0;
    for (var top = 0; top < decoded.length; top++) {
      final element = decoded[top];
      if (element is Map<String, Object?>) {
        if (top != 0) {
          throw bad(-1, null, 'keyboard metadata must be the first element');
        }
        metadata = _parseMetadata(element);
        continue;
      }
      if (element is! List<Object?>) {
        throw bad(dataRow, null, 'expected an array of keys for a row');
      }
      for (var k = 0; k < element.length; k++) {
        final item = element[k];
        if (item is String) {
          if (!decal) {
            keys.add(
              KleKey(
                id: 'kle:${keys.length}',
                x: cursorX,
                y: cursorY,
                width: width,
                height: height,
                x2: x2,
                y2: y2,
                width2: width2,
                height2: height2,
                rotation: rotation,
                rotationX: rotationX,
                rotationY: rotationY,
                labels: List<String?>.unmodifiable(_mapLabels(item, align)),
                color: color,
                isHoming: nub,
                isGhost: ghost,
              ),
            );
          }
          cursorX += width;
          width = 1;
          height = 1;
          x2 = null;
          y2 = null;
          width2 = null;
          height2 = null;
          nub = false;
          decal = false;
        } else if (item is Map<String, Object?>) {
          applyBag(item, row: dataRow, key: k);
        } else {
          throw bad(dataRow, k, 'expected a key label or a property object');
        }
      }
      cursorY += 1;
      cursorX = rotationX;
      dataRow++;
    }
    return KleLayout(keys: List<KleKey>.unmodifiable(keys), metadata: metadata);
  }

  /// The keys, in file order, with decal keys dropped.
  final List<KleKey> keys;

  /// The layout metadata, or an empty one when the source had none.
  final KleMetadata metadata;

  /// The layout these keys sit on, fitted to their rotated bounds.
  ///
  /// Each key's position and size are its first rectangle, turned by
  /// its `r` about (`rx`, `ry`). A stepped key instead takes the union
  /// bounds of its two rectangles, shaped by the union's polygon in
  /// fractions of those bounds — an ISO Enter keeps its L. When the
  /// two rectangles do not touch, no single polygon is their union;
  /// the key then fills its union bounds as a plain rectangle.
  KeyboardLayout toLayout({String id = 'kle', double padding = 0}) {
    final children = <CanvasChild>[];
    for (final key in keys) {
      final first = Rect.fromLTWH(key.x, key.y, key.width, key.height);
      KeyShape? shape;
      var placed = first;
      if (key.isStepped) {
        final second = Rect.fromLTWH(
          key.x + (key.x2 ?? 0),
          key.y + (key.y2 ?? 0),
          key.width2 == null || key.width2 == 0 ? key.width : key.width2!,
          key.height2 == null || key.height2 == 0 ? key.height : key.height2!,
        );
        placed = first.expandToInclude(second);
        final fractions = _unionPolygonFractions(first, second, placed);
        if (fractions != null) shape = KeyShape.polygon(fractions);
      }
      children.add(
        CanvasChild(
          KeySlot(key.id, shape: shape),
          x: placed.left,
          y: placed.top,
          width: placed.width,
          height: placed.height,
          rotation: key.rotation,
          pivot: Offset(key.rotationX, key.rotationY),
        ),
      );
    }
    return KeyboardLayout(id, CanvasNode.fitted(children, padding: padding));
  }

  /// One layer binding these keys, named [name].
  ///
  /// [layoutId] is the id of the layout from [toLayout] the layer
  /// shows; it is null for the keymap's default layout. [bind] turns
  /// each key into its binding, and a null from it leaves the slot
  /// empty — that is how a host leaves a hole on purpose. Without
  /// [bind], a single-character primary label types that character,
  /// the names Enter and Return, Backspace and Bksp, Shift (as a
  /// modifier), Tab, Space, Caps Lock and Esc map to their built-in
  /// bindings, an empty key at least 4u wide is a spacebar, any
  /// other empty key is a blank keycap bound to `KeyBinding.noop()`,
  /// and any other label becomes a custom action carrying the label.
  /// Front legends (slots 9 to 11) become the bottom-centre legend,
  /// ghost keys
  /// lose 60% of their color's opacity, and with [importColors] each
  /// key's `c` becomes its style color. Homing keys look like any
  /// other key. Decal keys never appear here: [KleLayout.parse]
  /// drops them.
  KeyboardLayer toLayer(
    String name, {
    String? layoutId,
    KeyBinding? Function(KleKey key)? bind,
    bool importColors = false,
  }) {
    final bindings = <String, KeyBinding>{};
    for (final key in keys) {
      final binding = bind != null ? bind(key) : _defaultBind(key);
      final finished = _finishBinding(key, binding, importColors);
      if (finished != null) bindings[key.id] = finished;
    }
    return KeyboardLayer(name: name, layoutId: layoutId, bindings: bindings);
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is KleLayout &&
          other.metadata == metadata &&
          listEquals(other.keys, keys);

  @override
  int get hashCode => Object.hash(metadata, Object.hashAll(keys));

  @override
  String toString() => 'KleLayout(${keys.length} keys, metadata: $metadata)';
}

/// Decodes [source] as rows, deciding the bracketless raw-data form
/// from the parsed structure rather than the first character.
///
/// A source that parses as one complete value whose elements are rows
/// (or a metadata map followed by rows) is the full form. Anything
/// else — a single row of strings and property bags, several rows
/// separated by commas, or a trailing comma after the last row — is
/// read bracketed as `[source]`, and a syntax error there has its
/// offset shifted back by the added bracket so it stays relative to
/// [source].
List<Object?> _decodeLayout(String source) {
  Object? candidate;
  var parsed = false;
  try {
    candidate = KleJsonParser(source).parse();
    parsed = true;
  } on KleFormatException {
    // Not one complete value: the bracketless form below may be.
  }
  if (parsed && _isFullLayout(candidate)) {
    return candidate as List<Object?>;
  }
  try {
    return KleJsonParser('[$source]').parse() as List<Object?>;
  } on KleFormatException catch (error) {
    throw KleFormatException(
      row: error.row,
      key: error.key,
      reason: _withoutBracketOffset(error.reason),
    );
  }
}

/// Whether [value] reads as a full layout: rows, optionally preceded
/// by a metadata map.
///
/// A row array anywhere marks an attempt at the full form, so the
/// checks below keep reporting a misplaced metadata map or a
/// malformed row as such instead of this being read as one row.
bool _isFullLayout(Object? value) {
  if (value is! List<Object?>) return false;
  if (value.isEmpty) return true;
  if (value.any((element) => element is List<Object?>)) return true;
  return value.first is Map<String, Object?> &&
      value.skip(1).every((element) => element is List<Object?>);
}

/// [reason] with its error offset moved back one place, for a source
/// that had a bracket wrapped around it.
String _withoutBracketOffset(String reason) {
  return reason.replaceFirstMapped(RegExp(r'offset (\d+)'), (match) {
    final offset = int.parse(match.group(1)!) - 1;
    return 'offset ${offset < 0 ? 0 : offset}';
  });
}

/// KLE's alignment table: for each `a` value, where each legend line
/// of the source string lands among the twelve normalized slots. -1
/// drops the line.
const _labelMap = <List<int>>[
  [0, 6, 2, 8, 9, 11, 3, 5, 1, 4, 7, 10],
  [1, 7, -1, -1, 9, 11, 4, -1, -1, -1, -1, 10],
  [3, -1, 5, -1, 9, 11, -1, -1, 4, -1, -1, 10],
  [4, -1, -1, -1, 9, 11, -1, -1, -1, -1, -1, 10],
  [0, 6, 2, 8, 10, -1, 3, 5, 1, 4, 7, -1],
  [1, 7, -1, -1, 10, -1, 4, -1, -1, -1, -1, -1],
  [3, -1, 5, -1, 10, -1, -1, -1, 4, -1, -1, -1],
  [4, -1, -1, -1, 10, -1, -1, -1, -1, -1, -1],
];

List<String?> _mapLabels(String raw, int align) {
  final slots = List<String?>.filled(12, null);
  final lines = raw.split('\n');
  final table = _labelMap[align];
  final count = lines.length < 12 ? lines.length : 12;
  for (var line = 0; line < count; line++) {
    final target = table[line];
    if (target < 0) continue;
    final text = _cleanLabel(lines[line]);
    if (text.isNotEmpty) slots[target] = text;
  }
  return slots;
}

final _breakPattern = RegExp(r'<\s*br\b[^>]*>', caseSensitive: false);
final _tagPattern = RegExp(r'<[^>]*>');
final _entityPattern = RegExp(r'&(#(?:[xX][0-9a-fA-F]+|[0-9]+)|[A-Za-z]+);');

const _entities = <String, String>{
  'amp': '&',
  'lt': '<',
  'gt': '>',
  'quot': '"',
  'apos': "'",
  'nbsp': ' ',
};

String _cleanLabel(String line) {
  var text = line.replaceAll(_breakPattern, ' ');
  text = text.replaceAll(_tagPattern, '');
  text = text.replaceAllMapped(_entityPattern, (match) {
    final body = match.group(1)!;
    if (body.startsWith('#')) {
      final digits = body.substring(1);
      final code = digits.startsWith('x') || digits.startsWith('X')
          ? int.tryParse(digits.substring(1), radix: 16)
          : int.tryParse(digits);
      if (code == null || code < 0 || code > 0x10FFFF) return match.group(0)!;
      return String.fromCharCode(code);
    }
    return _entities[body] ?? match.group(0)!;
  });
  return text.trim();
}

Color _parseColor(String source, int row, int? key) {
  KleFormatException bad() => KleFormatException(
    row: row,
    key: key,
    reason: 'invalid color "$source": expected #rgb or #rrggbb',
  );
  final text = source.trim();
  if (!text.startsWith('#')) throw bad();
  final hex = text.substring(1);
  bool isHex(String part) =>
      part.isNotEmpty &&
      part.codeUnits.every(
        (unit) =>
            (unit >= 0x30 && unit <= 0x39) ||
            (unit >= 0x41 && unit <= 0x46) ||
            (unit >= 0x61 && unit <= 0x66),
      );
  if (!isHex(hex)) throw bad();
  int channel(String part) => int.parse(part, radix: 16);
  return switch (hex.length) {
    3 => Color(
      0xFF000000 |
          (channel(hex[0]) * 0x11 << 16) |
          (channel(hex[1]) * 0x11 << 8) |
          channel(hex[2]) * 0x11,
    ),
    6 => Color(0xFF000000 | channel(hex)),
    8 => Color(
      (channel(hex.substring(6)) << 24) | channel(hex.substring(0, 6)),
    ),
    _ => throw bad(),
  };
}

KleMetadata _parseMetadata(Map<String, Object?> bag) {
  KleFormatException bad(String reason) =>
      KleFormatException(row: -1, key: null, reason: reason);
  String? stringField(String name) {
    final value = bag[name];
    if (value == null) return null;
    if (value is! String) {
      throw bad('metadata "$name" must be a string');
    }
    return value;
  }

  Color? backgroundColor;
  final rawColor = bag['backcolor'] ?? bag['backgroundColor'];
  if (rawColor != null) {
    if (rawColor is! String) {
      throw bad('metadata "backcolor" must be a color string');
    }
    backgroundColor = _parseColor(rawColor, -1, null);
  }
  final extras = <String, Object?>{...bag}
    ..remove('name')
    ..remove('author')
    ..remove('notes')
    ..remove('backcolor')
    ..remove('backgroundColor');
  return KleMetadata(
    name: stringField('name'),
    author: stringField('author'),
    notes: stringField('notes'),
    backgroundColor: backgroundColor,
    extras: Map<String, Object?>.unmodifiable(extras),
  );
}

/// The union outline of [first] and [second] as fractions of
/// [union], or null when the outline is not one simple polygon:
/// rectangles that do not touch, or that touch only at a point.
List<Offset>? _unionPolygonFractions(Rect first, Rect second, Rect union) {
  final xs = <double>{
    first.left,
    first.right,
    second.left,
    second.right,
  }.toList()..sort();
  final ys = <double>{
    first.top,
    first.bottom,
    second.top,
    second.bottom,
  }.toList()..sort();

  bool filled(int i, int j) {
    if (i < 0 || j < 0 || i + 1 >= xs.length || j + 1 >= ys.length) {
      return false;
    }
    final cx = (xs[i] + xs[i + 1]) / 2;
    final cy = (ys[j] + ys[j + 1]) / 2;
    bool inside(Rect rect) =>
        cx >= rect.left &&
        cx < rect.right &&
        cy >= rect.top &&
        cy < rect.bottom;
    return inside(first) || inside(second);
  }

  // Boundary edges, walked clockwise on screen (y grows down), so a
  // filled cell stays on the right of each directed edge.
  final outgoing = <Offset, List<Offset>>{};
  void addEdge(Offset from, Offset to) =>
      (outgoing[from] ??= <Offset>[]).add(to);
  for (var j = 0; j + 1 < ys.length; j++) {
    for (var i = 0; i + 1 < xs.length; i++) {
      if (!filled(i, j)) continue;
      final x0 = xs[i];
      final x1 = xs[i + 1];
      final y0 = ys[j];
      final y1 = ys[j + 1];
      if (!filled(i, j - 1)) addEdge(Offset(x0, y0), Offset(x1, y0));
      if (!filled(i + 1, j)) addEdge(Offset(x1, y0), Offset(x1, y1));
      if (!filled(i, j + 1)) addEdge(Offset(x1, y1), Offset(x0, y1));
      if (!filled(i - 1, j)) addEdge(Offset(x0, y1), Offset(x0, y0));
    }
  }
  if (outgoing.isEmpty) return null;
  for (final edges in outgoing.values) {
    // More than one way on from a vertex is a pinch point.
    if (edges.length != 1) return null;
  }

  final start = outgoing.keys.first;
  final path = <Offset>[];
  var current = start;
  while (true) {
    path.add(current);
    current = outgoing[current]!.single;
    if (current == start) break;
    if (path.length > outgoing.length) return null;
  }
  // Edges left over belong to a second, separate outline.
  if (path.length != outgoing.length) return null;

  // Drop points on a straight run, which the grid subdivision leaves
  // where a rectangle edge crosses the other's.
  final simplified = <Offset>[];
  for (var i = 0; i < path.length; i++) {
    final previous = path[(i + path.length - 1) % path.length];
    final next = path[(i + 1) % path.length];
    final into = path[i] - previous;
    final out = next - path[i];
    final cross = into.dx * out.dy - into.dy * out.dx;
    if (cross != 0) simplified.add(path[i]);
  }
  if (simplified.length < 4) return null;
  return [
    for (final point in simplified)
      Offset(
        (point.dx - union.left) / union.width,
        (point.dy - union.top) / union.height,
      ),
  ];
}

KeyBinding? _defaultBind(KleKey key) {
  final label = key.primaryLabel;
  if (label == null || label.isEmpty) {
    return key.width >= 4 ? const KeyBinding.space() : const KeyBinding.noop();
  }
  switch (label.toLowerCase()) {
    case 'enter' || 'return':
      return KeyBinding.enter(label: label);
    case 'backspace' || 'bksp':
      return KeyBinding.backspace(label: label);
    case 'shift':
      return KeyBinding.shift(label: label, role: KeyRole.modifier);
    case 'tab':
      return KeyBinding(action: const KeyboardAction.tab(), label: label);
    case 'space':
      return KeyBinding.space(label: label);
    case 'caps lock':
      return KeyBinding(
        action: const KeyboardAction.capsLock(),
        label: label,
        role: KeyRole.modifier,
      );
    case 'esc' || 'escape':
      return KeyBinding(
        action: const KeyboardAction.dismissKeyboard(),
        label: label,
      );
  }
  if (label.runes.length == 1) return KeyBinding.character(label);
  return KeyBinding(action: KeyboardAction.custom(label), label: label);
}

KeyBinding? _finishBinding(KleKey key, KeyBinding? binding, bool importColors) {
  if (binding == null) return null;
  var style = binding.style;
  if (importColors && key.color != null) {
    style = KeyStyle(color: key.color).over(style);
  }
  if (key.isGhost) {
    final base = style?.color ?? key.color ?? const Color(0xFFCCCCCC);
    final alpha = (base.a * 0.4).clamp(0.0, 1.0).toDouble();
    style = (style ?? const KeyStyle()).copyWith(
      color: base.withValues(alpha: alpha),
    );
  }
  final front = [
    for (var slot = 9; slot <= 11; slot++)
      if (slot < key.labels.length &&
          key.labels[slot] != null &&
          key.labels[slot]!.isNotEmpty)
        key.labels[slot]!,
  ].join(' ');
  if (style == binding.style && front.isEmpty) return binding;
  return binding.copyWith(
    style: style,
    legends: front.isEmpty
        ? null
        : {KeyLegendPosition.bottomCenter: KeyLegend(front)},
  );
}
