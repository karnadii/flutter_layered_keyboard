import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show Color, Offset, Rect;
import 'package:flutter/services.dart' show PhysicalKeyboardKey;
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';

import 'kle_document.dart';
import 'kle_format_exception.dart';
import 'kle_key.dart';
import 'kle_legends.dart';
import 'kle_physical_keys.dart';

/// The metadata object KLE writes as the first element of a layout.
///
/// KLE calls the background color `backcolor`; here it is
/// [backgroundColor]. Everything else the source carried - radii,
/// switch brands, plate and PCB flags, and any keys this package does
/// not know - stays in [extras] as raw parsed values.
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

/// A keyboard-layout-editor.com (KLE) layout, resolved to absolute keys.
///
/// Build one by parsing KLE source with [KleLayout.parse], which reads the
/// authored document with [KleDocument.parse] and resolves it, then turn it
/// into the core's geometry with [toLayout] and its bindings with [toLayer].
/// The two are separate, as in the core: a layout is geometry, a layer is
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
///
/// To author a layout in Dart instead of parsing one, build a
/// [KleDocument] with [Kle.key] and [Kle.props], then call
/// [KleDocument.resolve].
@immutable
class KleLayout {
  /// Creates a layout from already-resolved [keys] and [metadata].
  const KleLayout({required this.keys, this.metadata = const KleMetadata()});

  /// Parses KLE [source] into its keys.
  ///
  /// This is [KleDocument.parse] followed by [KleDocument.resolve]: KLE's
  /// cursor, rotation, property and legend-alignment rules run exactly as
  /// KLE's editor applies them, and decal keys walk the cursor but are
  /// dropped from [keys]. Bad input throws a [KleFormatException] carrying
  /// the row and element.
  factory KleLayout.parse(String source) => KleDocument.parse(source).resolve();

  /// The keys, in file order, with decal keys dropped.
  final List<KleKey> keys;

  /// The layout metadata, or an empty one when the source had none.
  final KleMetadata metadata;

  /// Writes these keys back as KLE source.
  ///
  /// Each key is written as its own row at its absolute position, because a
  /// resolved layout no longer knows the property bags it came from. Legend
  /// markup, decal keys and legend colors are not recoverable either; the
  /// geometry, the printed legend text and the label font sizes are. KLE
  /// cannot clear a keycap color or a legend text color once set, so a key
  /// without one after a key that set one keeps the earlier color. Use
  /// [KleDocument] to keep the authored form and export that.
  String toSource({bool raw = false}) =>
      KleDocument.fromLayout(this).toSource(raw: raw);

  /// The layout these keys sit on, fitted to their rotated bounds.
  ///
  /// Each key's position and size are its first rectangle, turned by
  /// its `r` about (`rx`, `ry`). A stepped key instead takes the union
  /// bounds of its two rectangles, shaped by the union's polygon in
  /// fractions of those bounds - an ISO Enter keeps its L. When the
  /// two rectangles do not touch, no single polygon is their union;
  /// the key then fills its union bounds as a plain rectangle.
  ///
  /// [physicalKeys] is the physical key at each slot, by slot id, as
  /// [inferPhysicalKeys] returns it. Slot ids are the keys' [KleKey.id]s,
  /// and the layout rejects a slot it does not have.
  KeyboardLayout toLayout({
    String id = 'kle',
    double padding = 0,
    Map<String, PhysicalKeyboardKey> physicalKeys = const {},
  }) {
    _validateIds();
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
    return KeyboardLayout(
      id,
      CanvasNode.fitted(children, padding: padding),
      physicalKeys: physicalKeys,
    );
  }

  /// Works out which physical key each key is, from its legends and place.
  ///
  /// This is a heuristic for ANSI and ISO boards, and it assumes US
  /// legends. It reads the key legends (letters, digits, punctuation, F1 to
  /// F24, Esc, Tab, Caps, Enter, Backspace, Space, Ins, Del, Home, End, PgUp,
  /// PgDn, the arrows, Print Screen, Scroll Lock, Pause and Menu), tells
  /// left from right modifiers by the spacebar's centre, knows the two
  /// ISO-only keys, and maps the number pad by its cluster.
  /// `KlePhysicalKeyMapping` lists what it could not work out, and what it
  /// found twice.
  ///
  /// A board whose legends are not US - a UK `"` over `2`, say - can come
  /// out ambiguous, because those legends name more than one US key. Those
  /// keys are in `KlePhysicalKeyMapping.ambiguous`; pass [overrides] with
  /// your own mapping to settle them.
  ///
  /// [overrides] runs on every key with what was inferred for it, and its
  /// result replaces it: return a physical key to force one, or null to
  /// leave the key without one on purpose.
  ///
  /// Pass the mapping's keys to [toLayout]:
  ///
  /// ```dart
  /// final mapping = kle.inferPhysicalKeys();
  /// final layout = kle.toLayout(physicalKeys: mapping.keys);
  /// ```
  KlePhysicalKeyMapping inferPhysicalKeys({
    PhysicalKeyboardKey? Function(KleKey key, PhysicalKeyboardKey? inferred)?
    overrides,
  }) => inferKlePhysicalKeys(keys, overrides: overrides);

  /// One layer binding these keys, named [name].
  ///
  /// [layoutId] is the id of the layout from [toLayout] the layer
  /// shows; it is null for the keymap's default layout. [bind] turns
  /// each key into its binding, and a null from it leaves the slot
  /// empty - that is how a host leaves a hole on purpose.
  ///
  /// Without [bind], the import guesses each key's action from its
  /// legends: a single character types it, with the shifted legend when
  /// KLE draws one above it (`!\n1` types `1` and `!` with Shift); a
  /// letter types in lower case whatever case it is printed in; the
  /// names Enter and Return, Backspace and Bksp, Shift (as a modifier),
  /// Tab, Space, Caps Lock and Esc map to their built-in bindings; an
  /// empty key at least 4u wide is a spacebar and any other empty key is
  /// a blank keycap bound to `KeyBinding.noop()`; anything else becomes
  /// a custom action carrying the label.
  ///
  /// All twelve legend slots become the binding's legends, with KLE's
  /// text colors and font sizes when [importColors] is on for the colors
  /// (`t`), and always for the sizes (`f`, `f2`, `fa`). Ghost keys lose
  /// 60% of their color's opacity, and with [importColors] each key's `c`
  /// becomes its style color. Decal keys never appear here.
  KeyboardLayer toLayer(
    String name, {
    String? layoutId,
    KeyBinding? Function(KleKey key)? bind,
    bool importColors = false,
  }) {
    _validateIds();
    return buildKleLayer(
      keys,
      name,
      layoutId: layoutId,
      bind: bind,
      importColors: importColors,
    );
  }

  void _validateIds() {
    final seen = <String>{};
    for (final key in keys) {
      if (!seen.add(key.id)) {
        throw ArgumentError('duplicate slot id "${key.id}"');
      }
    }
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
