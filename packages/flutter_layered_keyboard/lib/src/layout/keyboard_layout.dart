import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show Axis, Offset;
import 'package:flutter/services.dart' show PhysicalKeyboardKey;

import '../copy_with.dart';
import 'floating_sensor.dart';
import 'key_shape.dart';
import 'layout_node.dart';
import 'polygon_outline.dart';

/// How far a placed child may pass its canvas edge, in units.
///
/// Fractional positions such as `0.1 + 0.2` round past the edge in floating
/// point, so an exact comparison would reject a child that fits.
const double _canvasTolerance = 1e-9;

/// A named layout tree.
///
/// It is a plain value: [root] describes geometry only, never bindings. A layer
/// refers to it by [id]. Two layouts are equal when their ids and trees are.
///
/// A layout may pin part of itself below the scrolling key area: [pinnedRoot]
/// holds that subtree. The pinned part keeps its natural height while [root]
/// scrolls when the available height is smaller than it.
///
/// ```dart
/// const KeyboardLayout(
///   'letters',
///   ColumnNode([
///     LayoutChild.flex(RowNode([LayoutChild.flex(KeySlot('a'), 1)]), 1),
///   ]),
/// );
/// ```
///
/// The const constructor cannot walk the tree, so it does not validate it.
/// [validate] rejects duplicate key ids and invalid grid cells; the resolver
/// calls it before it resolves anything. Use [KeyboardLayout.validated] to
/// check at construction.
@immutable
final class KeyboardLayout {
  /// Creates a layout named [id] with the tree [root].
  ///
  /// [pinnedRoot] is the part kept fixed below the scrolling area, or null.
  /// Its key ids must be new ones, not ids of [root].
  ///
  /// [floatingSensors] sit between keys and cut the keycaps around them.
  ///
  /// [physicalKeys] maps slot ids to the physical key at that slot. It is
  /// the layout's hardware, like its sensors: every layer showing this
  /// layout has the same physical keys, whatever its bindings or legends
  /// say. Pass a read-only map.
  const KeyboardLayout(
    this.id,
    this.root, {
    this.pinnedRoot,
    this.floatingSensors = const [],
    this.physicalKeys = const {},
  });

  /// Creates a layout and validates it immediately.
  ///
  /// Throws an [ArgumentError] for duplicate key ids or physical keys, an
  /// unknown physical-key slot, or an invalid grid.
  factory KeyboardLayout.validated(
    String id,
    LayoutNode root, {
    LayoutNode? pinnedRoot,
    List<FloatingSensor> floatingSensors = const [],
    Map<String, PhysicalKeyboardKey> physicalKeys = const {},
  }) {
    final layout = KeyboardLayout(
      id,
      root,
      pinnedRoot: pinnedRoot,
      floatingSensors: floatingSensors,
      physicalKeys: physicalKeys,
    );
    layout.validate();
    return layout;
  }

  /// The name layers use to refer to this layout.
  final String id;

  /// The top of the layout tree, the part that scrolls when space is short.
  final LayoutNode root;

  /// The subtree pinned below the scrolling part, or null.
  ///
  /// It is laid out at its natural height, so its rows stay visible while
  /// [root] scrolls. Its key ids share the layer's bindings with [root].
  final LayoutNode? pinnedRoot;

  /// The sensors between keys, from back to front.
  final List<FloatingSensor> floatingSensors;

  /// The physical key at each slot, by slot id.
  ///
  /// This is which switch on the board a slot is, independent of what a
  /// layer binds there: editing bindings, layers or legends never changes
  /// it. A slot may have none, and a physical key is on one slot at most.
  /// The reverse lookup is [physicalKeyIds].
  final Map<String, PhysicalKeyboardKey> physicalKeys;

  /// The slot each physical key is at, the reverse of [physicalKeys].
  ///
  /// Computed once per layout and cached. A layout that was not validated
  /// may map one physical key to two slots; [validate] rejects that, and
  /// here the last slot in [physicalKeys] order wins.
  Map<PhysicalKeyboardKey, String> get physicalKeyIds =>
      _physicalKeyIdsCache[this] ??= Map.unmodifiable({
        for (final entry in physicalKeys.entries) entry.value: entry.key,
      });

  // The class is const, so what is derived from it is cached beside it.
  static final Expando<Map<PhysicalKeyboardKey, String>> _physicalKeyIdsCache =
      Expando();

  /// How many row units [root] needs, before a body unit count overrides it.
  double get intrinsicUnits => root.intrinsicUnits;

  /// How many row units [pinnedRoot] needs, or zero without one.
  double get pinnedUnits => pinnedRoot?.intrinsicUnits ?? 0;

  /// How many units wide this layout is, for true-unit sizing.
  ///
  /// It comes from the same intrinsic sizes [intrinsicUnits] uses
  /// for height: a rows layout is its widest row (its flex factors
  /// read as units, so a 1.5u key counts one and a half), a grid
  /// its column count, a canvas its own width, and a nested flex
  /// container the sum or widest of its children. A pinned part
  /// wider than the scrolling part counts too. The value is
  /// computed once per layout and cached.
  double get widthUnits => _unitsOf(this).width;

  /// How many units tall this layout is, for true-unit sizing.
  ///
  /// It is [intrinsicUnits] plus [pinnedUnits]: the rows layout's
  /// row count, a grid's row count, a canvas's own height. The
  /// value is computed once per layout and cached.
  double get heightUnits => _unitsOf(this).height;

  // The class is const, so what is derived from it is cached beside it.
  static final Expando<_LayoutUnits> _unitsCache = Expando();

  static _LayoutUnits _unitsOf(KeyboardLayout layout) =>
      _unitsCache[layout] ??= _LayoutUnits(
        math.max(
          _widthOf(layout.root),
          layout.pinnedRoot == null ? 0 : _widthOf(layout.pinnedRoot!),
        ),
        layout.intrinsicUnits + layout.pinnedUnits,
      );

  /// How many units wide [node] is at its natural size.
  ///
  /// A row sums its children, reading a flex factor or a fixed size
  /// as units; a column is as wide as its widest child, whose own
  /// flex or fixed size is its height there, not its width.
  static double _widthOf(LayoutNode node) => switch (node) {
    KeySlot() || SensorSlot() || Gap() => 1,
    RowNode(:final children) => children.fold(
      0.0,
      (sum, child) => sum + (child.units ?? child.flex ?? _widthOf(child.node)),
    ),
    ColumnNode(:final children) => children.fold(
      0.0,
      (widest, child) => math.max(widest, _widthOf(child.node)),
    ),
    GridNode(:final columns) => columns.toDouble(),
    CanvasNode(:final width) => width,
    KeyGroupNode(:final width) => width,
    ScrollNode(:final axis, :final children, :final visibleUnits) =>
      axis == Axis.horizontal
          ? visibleUnits
          : children.fold(
              1.0,
              (widest, child) => math.max(widest, _widthOf(child)),
            ),
    UnlistedLayoutNode() => throw StateError('Never made.'),
  };

  /// Every key id in [root] and [pinnedRoot], in tree order.
  Iterable<String> get keyIds sync* {
    yield* walkLayout(root).whereType<KeySlot>().map((slot) => slot.id);
    final pinned = pinnedRoot;
    if (pinned != null) {
      yield* walkLayout(pinned).whereType<KeySlot>().map((slot) => slot.id);
    }
  }

  /// Every sensor id in [root], [pinnedRoot] and [floatingSensors], in order.
  Iterable<String> get sensorIds sync* {
    yield* walkLayout(root).whereType<SensorSlot>().map((slot) => slot.id);
    final pinned = pinnedRoot;
    if (pinned != null) {
      yield* walkLayout(pinned).whereType<SensorSlot>().map((slot) => slot.id);
    }
    yield* floatingSensors.map((sensor) => sensor.id);
  }

  /// Checks the trees, throwing an [ArgumentError] when one is invalid.
  ///
  /// It rejects a key id that appears twice, in one tree or across both, a
  /// sensor id that appears twice or that equals a key id, a sensor inside a
  /// scroll strip, a scroll strip id that appears twice, a grid cell outside
  /// its grid, two grid cells that overlap, a scroll strip without a positive
  /// visible extent, a canvas without a positive size, a placed child whose
  /// rotated bounds pass its canvas or with a non-positive size, a placed
  /// child with a non-finite rotation or pivot, a negative or non-finite fixed
  /// size, a non-positive or non-finite flex, a polygon shape (a slot's,
  /// a group's partitioned shape or a group plate's) whose vertices
  /// do not form one simple polygon inside the cell or a regular
  /// polygon with too few sides or a non-finite rotation, a floating sensor
  /// that names no keys, or keys that are not together outside the scroll
  /// strips, and a key group whose id collides with a key, sensor or group
  /// id, whose member is not a key or lies outside its frame, that is nested
  /// in another group, whose partitioned sectors or centre radius are out
  /// of range, whose outline padding is negative, whose touch mode the
  /// form does not allow, whose chord angle is out of range, or whose
  /// roll or chord members claim more than one centre member.
  ///
  /// A physical key must be at a key slot of this layout, and no two slots
  /// may share one.
  void validate() {
    final seenIds = <String>{};
    final seenSensors = <String>{};
    final seenStrips = <String>{};
    final seenGroups = <String>{};
    _validateTree(root, seenIds, seenSensors, seenStrips, seenGroups);
    final pinned = pinnedRoot;
    if (pinned != null) {
      _validateTree(pinned, seenIds, seenSensors, seenStrips, seenGroups);
    }
    for (final sensor in floatingSensors) {
      _validateFloating(sensor, seenIds, seenSensors, seenGroups);
    }
    _validatePhysicalKeys(seenIds);
  }

  /// Checks that every physical key is at a key slot of this layout, and
  /// that no physical key is at two slots.
  void _validatePhysicalKeys(Set<String> keyIds) {
    final slotFor = <PhysicalKeyboardKey, String>{};
    for (final MapEntry(key: slotId, value: physical) in physicalKeys.entries) {
      if (!keyIds.contains(slotId)) {
        throw ArgumentError.value(
          slotId,
          'layout "$id"',
          'Physical key slot "$slotId" is not a key of this layout',
        );
      }
      final other = slotFor[physical];
      if (other != null) {
        throw ArgumentError.value(
          physical,
          'layout "$id"',
          'Physical key is on two slots: "$other" and "$slotId"',
        );
      }
      slotFor[physical] = slotId;
    }
  }

  void _validateFloating(
    FloatingSensor sensor,
    Set<String> keyIds,
    Set<String> seenSensors,
    Set<String> seenGroups,
  ) {
    ArgumentError invalid(String message) =>
        ArgumentError.value(sensor, 'layout "$id"', message);

    if (seenGroups.contains(sensor.id)) {
      throw invalid('Sensor id "${sensor.id}" is also a key group id');
    }
    if (keyIds.contains(sensor.id)) {
      throw invalid('Sensor id "${sensor.id}" is also a key id');
    }
    if (!seenSensors.add(sensor.id)) {
      throw invalid('Duplicate sensor id "${sensor.id}"');
    }
    if (!sensor.size.isFinite || sensor.size <= 0) {
      throw invalid('Floating sensor size must be finite and positive');
    }
    if (sensor.between.isEmpty) {
      throw invalid('A floating sensor needs at least one key');
    }
    final pinned = pinnedRoot;
    if (!_hasFixedKeys(root, sensor.between) &&
        (pinned == null || !_hasFixedKeys(pinned, sensor.between))) {
      throw invalid(
        'The keys of a floating sensor must be in one part of the layout, '
        'outside its scroll strips',
      );
    }
  }

  /// Whether [tree] has every one of [keys] outside its scroll strips.
  static bool _hasFixedKeys(LayoutNode tree, List<String> keys) =>
      fixedKeyIds(tree).toSet().containsAll(keys);

  /// Checks a shape on the slot [id], naming the slot when its geometry
  /// parameters are invalid.
  ///
  /// Whether a polygon's spacing inset then leaves anything standing depends
  /// on the resolved cell and gap, so the resolver checks that (and reports
  /// the slot the same way) when it places the key.
  void _validateShape(String id, KeyShape? shape) {
    if (shape is RoundedRectangleKeyShape) {
      if (!shape.radius.isFinite || shape.radius < 0) {
        throw ArgumentError.value(
          id,
          'layout "${this.id}"',
          'Slot "$id": a rounded rectangle radius must be finite and not '
              'negative',
        );
      }
    } else if (shape is PolygonKeyShape) {
      final error = polygonFractionsError(shape.vertices);
      if (error != null) {
        throw ArgumentError.value(
          id,
          'layout "${this.id}"',
          'Slot "$id": $error',
        );
      }
    } else if (shape is RegularPolygonKeyShape) {
      if (shape.sides < 3) {
        throw ArgumentError.value(
          id,
          'layout "${this.id}"',
          'Slot "$id": a regular polygon needs at least three sides',
        );
      }
      if (!shape.rotation.isFinite) {
        throw ArgumentError.value(
          id,
          'layout "${this.id}"',
          'Slot "$id": a regular polygon rotation must be finite',
        );
      }
    }
  }

  void _validateTree(
    LayoutNode tree,
    Set<String> seenIds,
    Set<String> seenSensors,
    Set<String> seenStrips,
    Set<String> seenGroups,
  ) {
    for (final node in walkLayout(tree)) {
      switch (node) {
        case KeySlot(:final id, :final shape):
          _validateShape(id, shape);
          if (seenGroups.contains(id)) {
            throw ArgumentError.value(
              id,
              'layout "${this.id}"',
              'Key id "$id" is also a key group id',
            );
          }
          if (seenSensors.contains(id)) {
            throw ArgumentError.value(
              id,
              'layout "${this.id}"',
              'Key id "$id" is also a sensor id',
            );
          }
          if (!seenIds.add(id)) {
            throw ArgumentError.value(
              id,
              'layout "${this.id}"',
              'Duplicate key id "$id"',
            );
          }
        case SensorSlot(:final id, :final shape):
          _validateShape(id, shape);
          if (seenGroups.contains(id)) {
            throw ArgumentError.value(
              id,
              'layout "${this.id}"',
              'Sensor id "$id" is also a key group id',
            );
          }
          if (seenIds.contains(id)) {
            throw ArgumentError.value(
              id,
              'layout "${this.id}"',
              'Sensor id "$id" is also a key id',
            );
          }
          if (!seenSensors.add(id)) {
            throw ArgumentError.value(
              id,
              'layout "${this.id}"',
              'Duplicate sensor id "$id"',
            );
          }
        case RowNode(:final children) || ColumnNode(:final children):
          for (final child in children) {
            final flex = child.flex;
            final units = child.units;
            if ((flex == null) == (units == null)) {
              throw ArgumentError.value(
                child,
                'layout "$id"',
                'A child needs exactly one of flex and units',
              );
            }
            if (flex != null && (!flex.isFinite || flex <= 0)) {
              throw ArgumentError.value(
                flex,
                'layout "$id"',
                'Flex must be finite and greater than zero',
              );
            }
            if (units != null && (!units.isFinite || units < 0)) {
              throw ArgumentError.value(
                units,
                'layout "$id"',
                'Fixed units must be finite and not negative',
              );
            }
          }
        case GridNode(:final columns, :final rows, :final cells):
          if (columns <= 0 || rows <= 0) {
            throw ArgumentError.value(
              '$columns x $rows',
              'layout "$id"',
              'Grid columns and rows must be positive',
            );
          }
          final occupied = <int>{};
          for (final cell in cells) {
            final int endColumn = cell.column + cell.columnSpan;
            final int endRow = cell.row + cell.rowSpan;
            if (cell.column < 0 ||
                cell.row < 0 ||
                cell.columnSpan < 1 ||
                cell.rowSpan < 1 ||
                endColumn > columns ||
                endRow > rows) {
              throw ArgumentError.value(
                cell,
                'layout "$id"',
                'Grid cell is outside the $columns x $rows grid',
              );
            }
            for (var row = cell.row; row < endRow; row++) {
              for (var column = cell.column; column < endColumn; column++) {
                if (!occupied.add(row * columns + column)) {
                  throw ArgumentError.value(
                    cell,
                    'layout "$id"',
                    'Grid cell overlaps another cell at '
                        'column $column, row $row',
                  );
                }
              }
            }
          }
        case ScrollNode(:final id, :final visibleUnits, :final children):
          if (!seenStrips.add(id)) {
            throw ArgumentError.value(
              id,
              'layout "${this.id}"',
              'Duplicate scroll strip id "$id"',
            );
          }
          if (!visibleUnits.isFinite || visibleUnits <= 0) {
            throw ArgumentError.value(
              visibleUnits,
              'layout "${this.id}"',
              'Scroll strip "$id" visible units must be finite and positive',
            );
          }
          for (final child in children) {
            for (final descendant in walkLayout(child)) {
              if (descendant is SensorSlot) {
                throw ArgumentError.value(
                  descendant.id,
                  'layout "${this.id}"',
                  'Sensor "${descendant.id}" cannot be inside scroll strip '
                      '"$id": its scrolling would compete with the sensor',
                );
              }
            }
          }
        case CanvasNode(:final width, :final height, :final children):
          if (!width.isFinite ||
              width <= 0 ||
              !height.isFinite ||
              height <= 0) {
            throw ArgumentError.value(
              '$width x $height',
              'layout "$id"',
              'Canvas width and height must be finite and positive',
            );
          }
          for (final child in children) {
            _validatePlacedChild(child, width, height, 'canvas');
          }
        case final KeyGroupNode group:
          _validateGroup(group, seenIds, seenSensors, seenGroups);
        case Gap():
          break;
        case UnlistedLayoutNode():
          throw StateError('Never made.');
      }
    }
  }

  /// Checks one placed child inside a [width] by [height] [frame].
  void _validatePlacedChild(
    CanvasChild child,
    double width,
    double height,
    String frame,
  ) {
    final validSize =
        child.width.isFinite &&
        child.width > 0 &&
        child.height.isFinite &&
        child.height > 0;
    if (!validSize) {
      throw ArgumentError.value(
        child,
        'layout "$id"',
        'Placed child width and height must be finite and positive',
      );
    }
    final validTurn =
        child.rotation.isFinite &&
        (child.pivot == null ||
            (child.pivot!.dx.isFinite && child.pivot!.dy.isFinite));
    if (!validTurn) {
      throw ArgumentError.value(
        child,
        'layout "$id"',
        'Placed child rotation and pivot must be finite',
      );
    }
    // A turned child may start outside the frame, as a KLE key turned
    // about a shared pivot does; what must fit is where it ends up. An
    // upright child keeps the plain position check.
    final validPosition = child.rotation == 0
        ? child.x.isFinite &&
              child.y.isFinite &&
              child.x >= -_canvasTolerance &&
              child.y >= -_canvasTolerance &&
              child.x + child.width <= width + _canvasTolerance &&
              child.y + child.height <= height + _canvasTolerance
        : child.x.isFinite &&
              child.y.isFinite &&
              _rotatedBoundsInside(child, width, height);
    if (!validPosition) {
      throw ArgumentError.value(
        child,
        'layout "$id"',
        'Placed child is outside the $width x $height $frame',
      );
    }
  }

  /// Checks one key group node against the ids seen so far in its tree.
  void _validateGroup(
    KeyGroupNode group,
    Set<String> seenIds,
    Set<String> seenSensors,
    Set<String> seenGroups,
  ) {
    ArgumentError invalid(Object? value, String message) =>
        ArgumentError.value(value, 'layout "$id"', message);

    final groupId = group.id;
    if (seenIds.contains(groupId)) {
      throw invalid(groupId, 'Key group id "$groupId" is also a key id');
    }
    if (seenSensors.contains(groupId)) {
      throw invalid(groupId, 'Key group id "$groupId" is also a sensor id');
    }
    if (!seenGroups.add(groupId)) {
      throw invalid(groupId, 'Duplicate key group id "$groupId"');
    }
    if (!group.width.isFinite ||
        group.width <= 0 ||
        !group.height.isFinite ||
        group.height <= 0) {
      throw invalid(
        group,
        'Key group "$groupId" width and height must be finite and positive',
      );
    }
    if (!group.chordAngle.isFinite || group.chordAngle < 0) {
      throw invalid(
        group.chordAngle,
        'Key group "$groupId" chord angle must be finite and not negative',
      );
    }
    final padding = group.outline.padding;
    if (padding != null && (!padding.isFinite || padding < 0)) {
      throw invalid(
        padding,
        'Key group "$groupId" outline padding must be finite and not negative',
      );
    }
    final plateShape = group.outline.plateShape;
    if (plateShape != null) _validateShape(groupId, plateShape);
    if (group.isPartitioned) {
      if (group.sectorIds.length < 2) {
        throw invalid(
          group,
          'Key group "$groupId" partitioned needs at least two sectors',
        );
      }
      if (!group.centerRadius.isFinite ||
          group.centerRadius < 0 ||
          group.centerRadius > 0.8) {
        throw invalid(
          group.centerRadius,
          'Key group "$groupId" centre radius must be from 0 to 0.8',
        );
      }
      if (group.centerId != null && group.centerRadius == 0) {
        throw invalid(
          group.centerRadius,
          'Key group "$groupId" centre member "${group.centerId}" needs a '
          'centre radius above 0',
        );
      }
      if (!group.startAngle.isFinite) {
        throw invalid(
          group.startAngle,
          'Key group "$groupId" start angle must be finite',
        );
      }
      if (group.touch == KeyGroupTouch.independent) {
        throw invalid(
          group,
          'Key group "$groupId" is partitioned: its touch must be roll or '
          'chord, not independent',
        );
      }
      if (group.touch == KeyGroupTouch.chord) {
        final limit = 180 / group.sectorIds.length;
        if (group.chordAngle > limit) {
          throw invalid(
            group.chordAngle,
            'Key group "$groupId" chord angle must be from 0 to half the '
            'narrowest gap between neighbouring members ($limit degrees)',
          );
        }
      }
      final shape = group.shape;
      if (shape == null) {
        throw invalid(group, 'Key group "$groupId" partitioned needs a shape');
      }
      _validateShape(groupId, shape);
      return;
    }
    if (group.members.isEmpty) {
      throw invalid(group, 'Key group "$groupId" needs at least one member');
    }
    for (final member in group.members) {
      final memberNode = member.node;
      if (memberNode is KeyGroupNode) {
        throw invalid(
          memberNode,
          'Key group "$groupId" cannot contain another key group',
        );
      }
      if (memberNode is! KeySlot) {
        throw invalid(
          memberNode,
          'Key group "$groupId" members must be key slots',
        );
      }
      _validatePlacedChild(member, group.width, group.height, 'group frame');
    }
    if (group.touch != KeyGroupTouch.independent) {
      final frameCenter = Offset(group.width / 2, group.height / 2);
      final centreCandidates = [
        for (final member in group.members)
          if (groupMemberIsCentreCandidate(member, frameCenter))
            (member.node as KeySlot).id,
      ];
      if (centreCandidates.length > 1) {
        throw invalid(
          group,
          'Key group "$groupId" has more than one centre member '
          '($centreCandidates); a roll or chord group can have at most one',
        );
      }
      if (group.touch == KeyGroupTouch.chord) {
        final centreId = centreCandidates.isEmpty
            ? null
            : centreCandidates.single;
        final angles = [
          for (final member in group.members)
            if ((member.node as KeySlot).id != centreId)
              groupAngleDegrees(frameCenter, canvasChildRotatedCenter(member)),
        ];
        final gap = groupNarrowestGap(angles);
        if (gap != null && group.chordAngle > gap / 2) {
          throw invalid(
            group.chordAngle,
            'Key group "$groupId" chord angle must be from 0 to half the '
            'narrowest gap between neighbouring members (${gap / 2} degrees)',
          );
        }
      }
    }
  }

  /// A copy with the given fields replaced.
  ///
  /// A field left out keeps its value, and null clears one that may be null.
  ///
  /// A rebuilt layout keeps its [physicalKeys] unless they are replaced too.
  KeyboardLayout Function({
    String id,
    LayoutNode root,
    LayoutNode? pinnedRoot,
    List<FloatingSensor> floatingSensors,
    Map<String, PhysicalKeyboardKey> physicalKeys,
  })
  get copyWith => _copyWith;

  KeyboardLayout _copyWith({
    Object? id = unset,
    Object? root = unset,
    Object? pinnedRoot = unset,
    Object? floatingSensors = unset,
    Object? physicalKeys = unset,
  }) => KeyboardLayout(
    given(id, this.id),
    given(root, this.root),
    pinnedRoot: given(pinnedRoot, this.pinnedRoot),
    floatingSensors: given(floatingSensors, this.floatingSensors),
    physicalKeys: given(physicalKeys, this.physicalKeys),
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is KeyboardLayout &&
          other.id == id &&
          other.root == root &&
          other.pinnedRoot == pinnedRoot &&
          listEquals(other.floatingSensors, floatingSensors) &&
          mapEquals(other.physicalKeys, physicalKeys);

  @override
  int get hashCode => Object.hash(
    id,
    root,
    pinnedRoot,
    Object.hashAll(floatingSensors),
    Object.hashAllUnordered(
      physicalKeys.entries.map((entry) => Object.hash(entry.key, entry.value)),
    ),
  );

  @override
  String toString() =>
      'KeyboardLayout($id, $root'
      '${pinnedRoot == null ? '' : ', pinned: $pinnedRoot'}'
      '${floatingSensors.isEmpty ? '' : ', floating: $floatingSensors'}'
      '${physicalKeys.isEmpty ? '' : ', physical: ${physicalKeys.length}'})';
}

/// Whether the rotated bounds of [child] lie inside a [width] by [height]
/// canvas, allowing for a rounding past the edge.
bool _rotatedBoundsInside(CanvasChild child, double width, double height) {
  final bounds = canvasChildRotatedBounds(child);
  return bounds.left >= -_canvasTolerance &&
      bounds.top >= -_canvasTolerance &&
      bounds.right <= width + _canvasTolerance &&
      bounds.bottom <= height + _canvasTolerance;
}

/// The cached true-unit size of one layout.
class _LayoutUnits {
  const _LayoutUnits(this.width, this.height);

  final double width;
  final double height;
}
