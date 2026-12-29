import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart'
    show LongPressGestureRecognizer, kTouchSlop;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart' show KeyDownEvent, LogicalKeyboardKey;
import 'package:flutter/widgets.dart';

import '../gestures/key_press_owner.dart';
import '../layout/key_geometry.dart';
import '../layout/key_group.dart';
import '../layout/key_shape.dart';
import '../layout/layout_resolver.dart';
import '../layout/sensor_geometry.dart';
import '../models/key_binding.dart';
import '../models/key_mark.dart';
import '../models/key_selection.dart';
import '../models/keyboard_interaction.dart';
import '../models/keyboard_sensor.dart';
import '../theme/key_style.dart';
import '../theme/keyboard_theme.dart';
import 'key_group_plate.dart';
import 'keyboard_press_owners_scope.dart';
import 'keyboard_sensor_surface.dart';
import 'rotated_paint.dart';
import 'layered_keyboard_key.dart';
import 'layered_keyboard_scope.dart';

/// Wraps or replaces one key.
///
/// Return [KeyBuilderDetails.child] inside another widget to decorate it, or
/// return something else to replace it; a replacement reads
/// `LayeredKeyboardScope.of(context)` for the controller and theme.
typedef KeyBuilder =
    Widget Function(BuildContext context, KeyBuilderDetails details);

/// The key a [KeyBuilder] builds.
@immutable
final class KeyBuilderDetails {
  /// Creates the details of one key.
  const KeyBuilderDetails({
    required this.slotId,
    required this.binding,
    required this.layerName,
    required this.child,
    this.showHint = true,
  });

  /// The slot of the key, which `LayeredKeyboardController.pressKey` and
  /// `showPressed` take. One [binding] may stand in several slots.
  final String slotId;

  /// What the key does.
  final KeyBinding binding;

  /// The layer the key is on.
  final String layerName;

  /// The default key.
  final Widget child;

  /// Whether the keys of this layer show their hints.
  ///
  /// Pass it on when building a `LayeredKeyboardKey` in place of [child].
  final bool showHint;
}

/// The metrics of the key area of a keyboard.
///
/// [width] is the key area's width, inside the safe area. [height] is an
/// explicit key area height, or null to size it from [bodyUnits] and the
/// layout's own units. [theme] is already scaled by [scaleFactor]; its
/// keyboard padding is scaled here.
LayoutMetrics keyboardBodyMetrics({
  required double width,
  required KeyboardTheme theme,
  required double scaleFactor,
  double? height,
  double? bodyUnits,
}) {
  final keyGap = Size(
    theme.effectiveHorizontalKeySpacing,
    theme.effectiveVerticalKeySpacing,
  );
  // Each keycap already keeps half a gap clear, so this half makes the margin
  // beside the outer keys exactly as wide as the gap between two keys.
  final sideMargin = keyGap.width / 2;
  final keyboardPadding = theme.board.padding;
  // No room for the padding: the rows take the whole height.
  final applyVerticalPadding =
      height == null || height > keyboardPadding.vertical * scaleFactor;
  return LayoutMetrics(
    width: width,
    unitHeight: theme.keyHeight * scaleFactor,
    height: height,
    bodyUnits: bodyUnits,
    keyGap: keyGap,
    keyCornerRadius: keyboardThemeCornerRadius(theme, scaleFactor),
    groupDefaultPadding: theme.effectiveKeyGroup.defaultPadding,
    padding: EdgeInsets.fromLTRB(
      keyboardPadding.left * scaleFactor + sideMargin,
      applyVerticalPadding ? keyboardPadding.top * scaleFactor : 0.0,
      keyboardPadding.right * scaleFactor + sideMargin,
      applyVerticalPadding ? keyboardPadding.bottom * scaleFactor : 0.0,
    ),
  );
}

/// The theme's key corner radius as one number, scaled by [scaleFactor].
///
/// A polygon key rounds every corner by the same radius, so the four
/// corners of a [BorderRadiusGeometry] are averaged (each elliptical corner
/// by the mean of its axes), resolved left to right because a keyboard's
/// keys are laid out physically, not in the app's text direction.
///
/// Internal: the true-unit metrics in `layered_keyboard.dart` ask for this
/// beside [keyboardBodyMetrics].
@internal
double keyboardThemeCornerRadius(KeyboardTheme theme, double scaleFactor) {
  final resolved = theme.keyBorderRadius.resolve(TextDirection.ltr);
  double corner(Radius radius) => (radius.x + radius.y) / 2;
  final average =
      (corner(resolved.topLeft) +
          corner(resolved.topRight) +
          corner(resolved.bottomLeft) +
          corner(resolved.bottomRight)) /
      4;
  return average * scaleFactor;
}

/// The layout id of the viewport of the strip [id].
///
/// A string cannot collide with a [String], so strips and keys share the child
/// space of the body layout.
String _stripBoxId(String id) => 'strip:$id';

/// The child id of the box of sensor [id].
///
/// It is its own type because [String] is an extension type over String: a
/// sensor id as a plain String would pass a key type test. Having this type
/// tells sensors, keys and strips apart.
@immutable
class _SensorBoxId {
  const _SensorBoxId(this.id);

  final String id;

  @override
  bool operator ==(Object other) => other is _SensorBoxId && other.id == id;

  @override
  int get hashCode => Object.hash(_SensorBoxId, id);

  @override
  String toString() => 'sensor:$id';
}

/// The child id of the plate box of key group [id].
@immutable
class _GroupPlateBoxId {
  const _GroupPlateBoxId(this.id);

  final String id;

  @override
  bool operator ==(Object other) => other is _GroupPlateBoxId && other.id == id;

  @override
  int get hashCode => Object.hash(_GroupPlateBoxId, id);

  @override
  String toString() => 'group:$id';
}

/// Registers one keyboard body's direct key groups with the shared
/// press owner, so its roll and chord touches are coordinated in this
/// body's coordinates.
///
/// Registration happens after the frame that lays the body out, and the
/// groups this body registered before are replaced, so a group that went
/// away detaches its held touches.
class _GroupGeometryRegistrar extends StatefulWidget {
  const _GroupGeometryRegistrar({required this.groups, required this.child});

  /// The groups standing directly in this body.
  final List<KeyGroupGeometry> groups;

  /// The body to register.
  final Widget child;

  @override
  State<_GroupGeometryRegistrar> createState() =>
      _GroupGeometryRegistrarState();
}

class _GroupGeometryRegistrarState extends State<_GroupGeometryRegistrar> {
  List<String> _registeredIds = const [];
  KeyPressOwner? _owner;

  @override
  Widget build(BuildContext context) {
    final owner = KeyboardPressOwnersScope.maybeOf(context)?.keyPressOwner;
    _owner = owner;
    if (owner != null) {
      final groups = widget.groups;
      final previousIds = _registeredIds;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final renderObject = context.findRenderObject();
        if (renderObject is! RenderBox || !renderObject.hasSize) return;
        owner.updateGroupGeometries(
          previousIds,
          groups,
          renderObject.globalToLocal,
        );
        _registeredIds = [for (final group in groups) group.id];
      });
    }
    return widget.child;
  }

  @override
  void dispose() {
    if (_owner != null && _registeredIds.isNotEmpty) {
      _owner!.removeGroupGeometries(_registeredIds);
    }
    super.dispose();
  }
}

/// The keys of a keyboard, placed at their resolved rectangles.
///
/// Every key is a [LayoutId] named by its [String], so [KeyboardBodyLayout] can
/// place it from geometry alone. A [String] keeps its element across layer
/// changes: [LayoutId] keys its child by the id.
///
/// A key inside a [ScrollStripGeometry] is placed by that strip's own layout
/// instead, under the strip's viewport.
@internal
class KeyboardBody extends StatelessWidget {
  /// Creates a key area of [size] holding [bindings] at [geometry].
  const KeyboardBody({
    super.key,
    required this.size,
    required this.geometry,
    required this.bindings,
    required this.layerName,
    this.sensors = const {},
    this.sensorGeometry = const {},
    this.keyBuilder,
    this.showKeyHints = true,
    this.strips = const [],
    this.stripControllerFor,
    this.hitPolicy = KeyShapeHitPolicy.nearest,
    this.groups = const [],
  });

  /// The size of the key area, outer padding included.
  final Size size;

  /// Where each key goes, relative to the top-left corner of the key area.
  final Map<String, KeyGeometry> geometry;

  /// The layer the keys are on.
  final String layerName;

  /// The key at each slot, by id.
  final Map<String, KeyBinding> bindings;

  /// The control at each sensor slot, by id.
  final Map<String, KeyboardSensor> sensors;

  /// Where each sensor goes, relative to the top-left corner of the key area.
  final Map<String, SensorGeometry> sensorGeometry;

  /// Wraps or replaces each key.
  final KeyBuilder? keyBuilder;

  /// Whether the keys show hints and slide down to them.
  final bool showKeyHints;

  /// The scroll strips of the layout.
  final List<ScrollStripGeometry> strips;

  /// The scroll controller of a strip, kept across rebuilds and layers.
  final ScrollController Function(String id)? stripControllerFor;

  /// What a touch outside every key shape does.
  final KeyShapeHitPolicy hitPolicy;

  /// Where each key group is, plates included.
  final List<KeyGroupGeometry> groups;

  @override
  Widget build(BuildContext context) {
    // A slot without a binding is empty space, so it gets no widget —
    // except in select mode, where it is selectable like any slot.
    final scope = LayeredKeyboardScope.maybeOf(context);
    final selectMode = scope?.interaction == KeyboardInteraction.select;
    final stripOfKey = <String, ScrollStripGeometry>{};
    for (final strip in strips) {
      for (final id in strip.keyIds) {
        stripOfKey[id] = strip;
      }
    }
    final entries = <({int order, Widget child})>[];
    final directIds =
        geometry.keys
            .where((id) => bindings.containsKey(id) || selectMode)
            .where((id) => !stripOfKey.containsKey(id))
            .toList()
          // Reading order, so D-pad focus and semantics follow the physical grid
          // even when the tree lists cells in another order.
          ..sort(
            (a, b) =>
                geometry[a]!.focusOrder.compareTo(geometry[b]!.focusOrder),
          );
    for (final id in directIds) {
      entries.add((
        order: geometry[id]!.focusOrder,
        child: LayoutId(
          id: id,
          // A pressed key repaints on its own, not with the whole keyboard.
          child: RepaintBoundary(child: _buildKey(context, id)),
        ),
      ));
    }

    // Plates paint behind every key, so their entry sorts first; the
    // render object also stacks them first, whatever the entries order.
    if (scope != null) {
      for (final group in groups) {
        if (group.platePath == null) continue;
        entries.add((
          order: -1,
          child: LayoutId(
            key: ValueKey('group:${group.id}'),
            id: _GroupPlateBoxId(group.id),
            child: RepaintBoundary(
              child: KeyGroupPlate(
                geometry: group,
                theme: scope.theme,
                scaleFactor: scope.scaleFactor,
              ),
            ),
          ),
        ));
      }
    }

    // A sensor slot without a sensor is inert, so it gets no widget and no
    // place in hit testing — except in select mode, where it selects.
    for (final entry in sensorGeometry.entries) {
      final sensor = sensors[entry.key];
      if (sensor == null) {
        if (!selectMode) continue;
        entries.add((
          order: entry.value.paintOrder,
          child: LayoutId(
            key: ValueKey('sensor:${entry.key}'),
            id: _SensorBoxId(entry.key),
            child: RepaintBoundary(
              child: _EmptySlot(
                slotId: entry.key,
                bounds: entry.value.rotation == 0
                    ? entry.value.bounds
                    : entry.value.rotatedBounds,
                isSensor: true,
                frameSize: entry.value.bounds.size,
                rotation: entry.value.rotation,
              ),
            ),
          ),
        ));
        continue;
      }
      entries.add((
        order: entry.value.paintOrder,
        child: LayoutId(
          key: ValueKey('sensor:${entry.key}'),
          id: _SensorBoxId(entry.key),
          child: RepaintBoundary(
            child: KeyboardSensorSurface(
              sensorId: entry.key,
              sensor: sensor,
              geometry: entry.value,
            ),
          ),
        ),
      ));
    }

    final topLevel = strips.where((strip) => strip.parentId == null).toList()
      ..sort((a, b) => a.firstFocusOrder.compareTo(b.firstFocusOrder));
    for (final strip in topLevel) {
      final controllerFor = stripControllerFor;
      assert(
        controllerFor != null,
        'A layout with a scroll strip needs a scroll controller for it',
      );
      entries.add((
        order: strip.firstFocusOrder,
        child: LayoutId(
          key: ValueKey(_stripBoxId(strip.id)),
          id: _stripBoxId(strip.id),
          child: KeyboardScrollStrip(
            strip: strip,
            strips: strips,
            geometry: geometry,
            bindings: bindings,
            layerName: layerName,
            keyBuilder: keyBuilder,
            showKeyHints: showKeyHints,
            controllerFor: controllerFor!,
            groups: groups,
          ),
        ),
      ));
    }
    entries.sort((a, b) => a.order.compareTo(b.order));

    // Groups whose members stand directly in this body are coordinated
    // by the shared press owner, in this body's coordinates. Groups in
    // a scroll strip are not: their keys touch as ordinary keys.
    final directGroups = [
      for (final group in groups)
        if (!group.memberIds.any(stripOfKey.containsKey)) group,
    ];

    return _GroupGeometryRegistrar(
      groups: directGroups,
      child: SizedBox.fromSize(
        size: size,
        child: _ShapedCustomMultiChildLayout(
          geometry: geometry,
          sensorGeometry: sensorGeometry,
          hitPolicy: hitPolicy,
          stripPaintOrders: {
            for (final strip in topLevel)
              _stripBoxId(strip.id): strip.paintOrder,
          },
          groups: groups,
          delegate: KeyboardBodyLayout(
            geometry,
            sensorGeometry: sensorGeometry,
            stripViewports: {
              for (final strip in topLevel) strip.id: strip.viewport,
            },
            groups: groups,
          ),
          children: [for (final entry in entries) entry.child],
        ),
      ),
    );
  }

  /// The group of the key [id], if the layout put it in one.
  KeyGroupGeometry? _groupOf(String id) {
    final groupId = geometry[id]?.groupId;
    if (groupId == null) return null;
    for (final group in groups) {
      if (group.id == groupId) return group;
    }
    return null;
  }

  Widget _buildKey(BuildContext context, String id) {
    if (!bindings.containsKey(id)) {
      final keyGeometry = geometry[id]!;
      return _EmptySlot(
        slotId: id,
        bounds: selectionBoundsOf(keyGeometry),
        frameSize: keyGeometry.hitBounds.size,
        rotation: keyGeometry.rotation,
        group: _groupOf(id),
      );
    }
    final binding = bindings[id]!;
    final key = LayeredKeyboardKey(
      binding: binding,
      showHint: showKeyHints,
      slotId: id,
    );
    final built =
        keyBuilder?.call(
          context,
          KeyBuilderDetails(
            slotId: id,
            binding: binding,
            layerName: layerName,
            showHint: showKeyHints,
            child: key,
          ),
        ) ??
        key;
    final group = _groupOf(id);
    final grouped = group == null
        ? built
        : KeyGroupScope(geometry: group, child: built);
    final keyGeometry = geometry[id];
    if (keyGeometry == null) return grouped;
    return KeyGeometryScope(geometry: keyGeometry, child: grouped);
  }
}

/// A scroll strip of the key area.
///
/// The strip clips its content to the viewport, shifts it by the scroll offset
/// and keeps that offset in a [ScrollController] of the keyboard, so it
/// survives rebuilds and layer switches with the same strip id.
@internal
class KeyboardScrollStrip extends StatefulWidget {
  /// Creates the strip described by [strip].
  const KeyboardScrollStrip({
    super.key,
    required this.strip,
    required this.strips,
    required this.geometry,
    required this.bindings,
    required this.layerName,
    required this.controllerFor,
    this.keyBuilder,
    this.showKeyHints = true,
    this.groups = const [],
  });

  /// Where the strip is and which keys it shows.
  final ScrollStripGeometry strip;

  /// Every strip of the layout, to find the ones nested in this one.
  final List<ScrollStripGeometry> strips;

  /// Where each key of the layout is.
  final Map<String, KeyGeometry> geometry;

  /// The layer the keys are on.
  final String layerName;

  /// The key at each slot, by id.
  final Map<String, KeyBinding> bindings;

  /// The scroll controller of a strip, by strip id.
  final ScrollController Function(String id) controllerFor;

  /// Wraps or replaces each key.
  final KeyBuilder? keyBuilder;

  /// Whether the keys show hints and slide down to them.
  final bool showKeyHints;

  /// Where each key group is, plates included.
  final List<KeyGroupGeometry> groups;

  @override
  State<KeyboardScrollStrip> createState() => _KeyboardScrollStripState();
}

class _KeyboardScrollStripState extends State<KeyboardScrollStrip> {
  late ScrollController _controller;

  /// Where each pointer that started in the strip is, by pointer.
  ///
  /// The scroll notification names no pointer, so a drag is matched to its
  /// pointer by position, as the scrolling grid does.
  final Map<int, Offset> _pointerPositions = {};

  @override
  void initState() {
    super.initState();
    _controller = widget.controllerFor(widget.strip.id);
  }

  @override
  void didUpdateWidget(covariant KeyboardScrollStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.strip.id != widget.strip.id) {
      _controller = widget.controllerFor(widget.strip.id);
    }
  }

  @override
  void dispose() {
    _pointerPositions.clear();
    super.dispose();
  }

  /// The pointer down at [position], if any.
  ///
  /// Touch slop covers the rounding between the tracked position and the
  /// position the drag reports.
  int? _pointerAt(Offset position) {
    int? nearest;
    var best = double.infinity;
    for (final entry in _pointerPositions.entries) {
      final distance = (entry.value - position).distance;
      if (distance == 0) return entry.key;
      if (distance < best) {
        best = distance;
        nearest = entry.key;
      }
    }
    return best <= kTouchSlop ? nearest : null;
  }

  bool _handleScrollNotification(ScrollNotification notification) {
    if (notification is ScrollStartNotification) {
      final details = notification.dragDetails;
      if (details != null && notification.metrics.maxScrollExtent > 0) {
        final pointer = _pointerAt(details.globalPosition);
        if (pointer != null) {
          KeyboardPressOwnersScope.maybeOf(
            context,
          )?.keyPressOwner.cancelForScroll(pointer);
        }
      }
    }
    // The keyboard's scrolling is private: a host scroll view must not react
    // to it, exactly as for the scrolling grid.
    return true;
  }

  ScrollPhysics? _physicsFor(ScrollStripGeometry strip) {
    if (!strip.canScroll || strip.visibleExtent <= 0) {
      return const NeverScrollableScrollPhysics();
    }
    if (!strip.shouldSnapToPages) return null;
    return _SnapScrollPhysics(pageExtent: strip.visibleExtent);
  }

  @override
  Widget build(BuildContext context) {
    final strip = widget.strip;
    final viewport = strip.viewport;
    final scope = LayeredKeyboardScope.maybeOf(context);
    final selectMode = scope?.interaction == KeyboardInteraction.select;
    final entries = <({int order, Widget child})>[];
    for (final id in strip.keyIds) {
      if (!widget.bindings.containsKey(id) && !selectMode) continue;
      final keyGeometry = widget.geometry[id]!;
      entries.add((
        order: keyGeometry.focusOrder,
        child: Positioned.fromRect(
          key: ValueKey(id),
          // A turned key's box is its bounds, as in the body proper.
          rect:
              (keyGeometry.rotation == 0
                      ? keyGeometry.hitBounds
                      : keyGeometry.bounds)
                  .shift(-viewport.topLeft),
          child: _RevealOnFocus(
            child: RepaintBoundary(child: _buildKey(context, id)),
          ),
        ),
      ));
    }
    for (final nested in widget.strips) {
      if (nested.parentId != strip.id) continue;
      entries.add((
        order: nested.firstFocusOrder,
        child: Positioned.fromRect(
          key: ValueKey(_stripBoxId(nested.id)),
          rect: nested.viewport.shift(-viewport.topLeft),
          child: KeyboardScrollStrip(
            strip: nested,
            strips: widget.strips,
            geometry: widget.geometry,
            bindings: widget.bindings,
            layerName: widget.layerName,
            keyBuilder: widget.keyBuilder,
            showKeyHints: widget.showKeyHints,
            controllerFor: widget.controllerFor,
            groups: widget.groups,
          ),
        ),
      ));
    }
    entries.sort((a, b) => a.order.compareTo(b.order));

    // Plates of groups whose members the strip shows paint behind them.
    final plates = <Widget>[];
    if (scope != null) {
      for (final group in widget.groups) {
        if (group.platePath == null) continue;
        if (!group.memberIds.any(strip.keyIds.contains)) continue;
        plates.add(
          Positioned.fromRect(
            key: ValueKey('group:${group.id}'),
            rect: group.bounds.shift(-viewport.topLeft),
            child: KeyGroupPlate(
              geometry: group,
              theme: scope.theme,
              scaleFactor: scope.scaleFactor,
            ),
          ),
        );
      }
    }

    final contentSize = switch (strip.axis) {
      Axis.horizontal => Size(strip.contentExtent, viewport.height),
      Axis.vertical => Size(viewport.width, strip.contentExtent),
    };

    return NotificationListener<ScrollNotification>(
      onNotification: _handleScrollNotification,
      child: SingleChildScrollView(
        primary: false,
        scrollDirection: strip.axis,
        // A horizontal strip stays physically left to right in an RTL app,
        // like the layout, while the keys keep their own directionality.
        reverse:
            strip.axis == Axis.horizontal &&
            Directionality.maybeOf(context) == TextDirection.rtl,
        controller: _controller,
        physics: _physicsFor(strip),
        // Inside the scrollable, so pointer positions are seen before the
        // drag recognizer that the scroll notification comes from.
        child: Listener(
          behavior: HitTestBehavior.translucent,
          onPointerDown: (event) =>
              _pointerPositions[event.pointer] = event.position,
          onPointerMove: (event) =>
              _pointerPositions[event.pointer] = event.position,
          onPointerUp: (event) => _pointerPositions.remove(event.pointer),
          onPointerCancel: (event) => _pointerPositions.remove(event.pointer),
          child: SizedBox.fromSize(
            size: contentSize,
            child: Stack(
              children: [...plates, for (final entry in entries) entry.child],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildKey(BuildContext context, String id) {
    final keyGeometry = widget.geometry[id]!;
    KeyGroupGeometry? groupOf() {
      final groupId = keyGeometry.groupId;
      if (groupId == null) return null;
      for (final group in widget.groups) {
        if (group.id == groupId) return group;
      }
      return null;
    }

    if (!widget.bindings.containsKey(id)) {
      return _EmptySlot(
        slotId: id,
        bounds: selectionBoundsOf(keyGeometry),
        frameSize: keyGeometry.hitBounds.size,
        rotation: keyGeometry.rotation,
        group: groupOf(),
      );
    }
    final binding = widget.bindings[id]!;
    final key = LayeredKeyboardKey(
      binding: binding,
      showHint: widget.showKeyHints,
      slotId: id,
    );
    final built =
        widget.keyBuilder?.call(
          context,
          KeyBuilderDetails(
            slotId: id,
            binding: binding,
            layerName: widget.layerName,
            showHint: widget.showKeyHints,
            child: key,
          ),
        ) ??
        key;
    final group = groupOf();
    final grouped = group == null
        ? built
        : KeyGroupScope(geometry: group, child: built);
    // Strip keys otherwise paint without their geometry; a turned key
    // needs it to turn at all.
    if (keyGeometry.rotation == 0) return grouped;
    return KeyGeometryScope(geometry: keyGeometry, child: grouped);
  }
}

/// An empty slot in select mode: tappable, focusable space that
/// selects the slot, so an editor can assign a binding to it.
///
/// It shows nothing but a mark, when the slot has one: style and
/// badge only, sized like a keycap, never moving anything.
class _EmptySlot extends StatefulWidget {
  const _EmptySlot({
    required this.slotId,
    required this.bounds,
    this.isSensor = false,
    this.frameSize,
    this.rotation = 0,
    this.group,
  });

  /// The empty slot's id.
  final String slotId;

  /// The slot's bounds in the keyboard's coordinates, for selection:
  /// a turned slot's turned bounds.
  final Rect bounds;

  /// Whether the slot is a sensor slot.
  final bool isSensor;

  /// The slot's unrotated size, centred in its turned bounds box.
  final Size? frameSize;

  /// How far the slot turns, in radians clockwise.
  final double rotation;

  /// The group this slot belongs to, if any.
  final KeyGroupGeometry? group;

  @override
  State<_EmptySlot> createState() => _EmptySlotState();
}

class _EmptySlotState extends State<_EmptySlot> {
  int? _downPointer;
  Offset? _downPosition;
  bool _isDown = false;
  bool _isFocused = false;
  bool _groupLongPressHandled = false;
  KeyMarks? _marks;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final marks = LayeredKeyboardScope.of(context).marks;
    if (identical(marks, _marks)) return;
    _marks?.removeListener(_onMarksChanged);
    _marks = marks;
    marks?.addListener(_onMarksChanged);
  }

  /// The mark that was last drawn, so another one's mark rebuilds nothing.
  KeyMark? _shownMark;

  void _onMarksChanged() {
    if (mounted && _marks?[widget.slotId] != _shownMark) setState(() {});
  }

  @override
  void dispose() {
    _marks?.removeListener(_onMarksChanged);
    super.dispose();
  }

  void _select() {
    final scope = LayeredKeyboardScope.of(context);
    if (scope.interaction != KeyboardInteraction.select) return;
    scope.onKeySelected?.call(
      KeySelection(
        slotId: widget.slotId,
        layerName: scope.controller.currentLayerName,
        bounds: widget.bounds,
        isSensor: widget.isSensor,
        groupId: widget.group?.id,
      ),
    );
  }

  /// Selects this slot's group on a long press, when the host asked to
  /// hear of group selections.
  void _selectGroup() {
    final scope = LayeredKeyboardScope.of(context);
    final group = widget.group;
    final onGroupSelected = scope.onGroupSelected;
    if (group == null || onGroupSelected == null) return;
    onGroupSelected(
      KeyGroupSelection(
        groupId: group.id,
        layerName: scope.controller.currentLayerName,
        memberIds: List.unmodifiable(group.memberIds),
        bounds: group.bounds,
      ),
    );
    _groupLongPressHandled = true;
  }

  void _handleDown(PointerDownEvent event) {
    if (_downPointer != null) return;
    setState(() {
      _downPointer = event.pointer;
      _downPosition = event.position;
      _isDown = true;
    });
  }

  void _handleUp(PointerUpEvent event) {
    if (_downPointer != event.pointer) return;
    final down = _downPosition;
    final groupHandled = _groupLongPressHandled;
    setState(() {
      _downPointer = null;
      _downPosition = null;
      _isDown = false;
      _groupLongPressHandled = false;
    });
    if (groupHandled) return;
    if (down != null && (event.position - down).distance <= kTouchSlop) {
      _select();
    }
  }

  void _handleCancel(PointerCancelEvent event) {
    if (_downPointer != event.pointer) return;
    setState(() {
      _downPointer = null;
      _downPosition = null;
      _isDown = false;
      _groupLongPressHandled = false;
    });
  }

  KeyStyle? _markStyle(LayeredKeyboardScope scope, KeyMark mark) {
    final kindStyle = mark.kind == null
        ? null
        : scope.theme.effectiveMark.styleFor(mark.kind!);
    final own = mark.style;
    if (own == null) return kindStyle;
    return own.over(kindStyle);
  }

  @override
  Widget build(BuildContext context) {
    final scope = LayeredKeyboardScope.of(context);
    final theme = scope.theme;
    final mark = _shownMark = scope.marks?[widget.slotId];
    final style = mark == null ? null : _markStyle(scope, mark);
    final border = _isFocused ? theme.effectiveFocus.border : style?.border;
    final margin = EdgeInsets.symmetric(
      horizontal: theme.effectiveHorizontalKeySpacing / 2,
      vertical: theme.effectiveVerticalKeySpacing / 2,
    );
    Widget visual = Padding(
      padding: margin,
      child: Container(
        decoration: BoxDecoration(
          color: _isDown
              ? (style?.pressedColor ?? theme.keyPressedColor)
              : style?.color,
          borderRadius: theme.keyBorderRadius,
          border: border == null ? null : Border.fromBorderSide(border),
        ),
      ),
    );
    final badge = mark?.badge;
    if (badge != null) {
      final frame = widget.frameSize ?? widget.bounds.size;
      final side = math.min(frame.width, frame.height) / 4;
      visual = Stack(
        children: [
          visual,
          Positioned.fill(
            child: Align(
              alignment: mark!.badgeAlignment,
              child: SizedBox.square(dimension: side, child: badge),
            ),
          ),
        ],
      );
    }
    // A turned slot's box is its turned bounds, with its unrotated
    // visual centred and turned inside it, as a key's is.
    if (widget.rotation != 0 && widget.frameSize != null) {
      visual = Center(
        child: SizedBox.fromSize(
          size: widget.frameSize!,
          child: RotatedPaint(rotation: widget.rotation, child: visual),
        ),
      );
    }
    final markLabel = mark?.resolvedSemanticLabel(scope.strings);
    final semanticsLabel = markLabel != null && markLabel.isNotEmpty
        ? '${widget.slotId}, $markLabel'
        : widget.slotId;
    return Semantics(
      button: true,
      label: semanticsLabel,
      onTap: _select,
      customSemanticsActions: {
        CustomSemanticsAction(label: scope.strings.select): _select,
        if (widget.group != null && scope.onGroupSelected != null)
          CustomSemanticsAction(label: scope.strings.selectGroup): _selectGroup,
      },
      child: Focus(
        canRequestFocus:
            scope.enableFocusNavigation ||
            scope.interaction == KeyboardInteraction.select,
        skipTraversal:
            !(scope.enableFocusNavigation ||
                scope.interaction == KeyboardInteraction.select),
        onFocusChange: (focused) {
          if (mounted && focused != _isFocused) {
            setState(() => _isFocused = focused);
          }
        },
        onKeyEvent: (node, event) {
          if (event is! KeyDownEvent) return KeyEventResult.ignored;
          final isSelect =
              event.logicalKey == LogicalKeyboardKey.enter ||
              event.logicalKey == LogicalKeyboardKey.select ||
              event.logicalKey == LogicalKeyboardKey.space;
          if (!isSelect) return KeyEventResult.ignored;
          _select();
          return KeyEventResult.handled;
        },
        child: Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: _handleDown,
          onPointerUp: _handleUp,
          onPointerCancel: _handleCancel,
          child: RawGestureDetector(
            behavior: HitTestBehavior.opaque,
            gestures: {
              LongPressGestureRecognizer:
                  GestureRecognizerFactoryWithHandlers<
                    LongPressGestureRecognizer
                  >(
                    () => LongPressGestureRecognizer(
                      duration: scope.longPressDuration,
                    ),
                    (instance) {
                      instance.onLongPress = _selectGroup;
                    },
                  ),
            },
            child: visual,
          ),
        ),
      ),
    );
  }
}

/// Reveals a key that takes focus inside a strip.
///
/// D-pad focus can move to a key that is scrolled out of view; the strip then
/// scrolls it into sight, and so do the scrollables above it.
class _RevealOnFocus extends StatefulWidget {
  const _RevealOnFocus({required this.child});

  final Widget child;

  @override
  State<_RevealOnFocus> createState() => _RevealOnFocusState();
}

class _RevealOnFocusState extends State<_RevealOnFocus> {
  bool _scheduled = false;

  void _reveal() {
    if (_scheduled) return;
    _scheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scheduled = false;
      if (!mounted) return;
      final disableAnimations = MediaQuery.disableAnimationsOf(context);
      Scrollable.ensureVisible(
        context,
        alignment: 0.5,
        duration: disableAnimations
            ? Duration.zero
            : const Duration(milliseconds: 150),
        curve: Curves.easeOutCubic,
      );
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  @override
  Widget build(BuildContext context) => Focus(
    canRequestFocus: false,
    skipTraversal: true,
    onFocusChange: (hasFocus) {
      if (hasFocus) _reveal();
    },
    child: widget.child,
  );
}

/// Snaps a strip to whole pages of [pageExtent].
///
/// The page is the visible length of the strip, so a page is exactly what the
/// strip shows, whatever its viewport.
class _SnapScrollPhysics extends ScrollPhysics {
  const _SnapScrollPhysics({required this.pageExtent, super.parent});

  final double pageExtent;

  @override
  _SnapScrollPhysics applyTo(ScrollPhysics? ancestor) =>
      _SnapScrollPhysics(pageExtent: pageExtent, parent: buildParent(ancestor));

  double _page(ScrollMetrics position) => position.pixels / pageExtent;

  double _targetPixels(
    ScrollMetrics position,
    Tolerance tolerance,
    double velocity,
  ) {
    var page = _page(position);
    if (velocity < -tolerance.velocity) {
      page -= 0.5;
    } else if (velocity > tolerance.velocity) {
      page += 0.5;
    }
    return page.roundToDouble() * pageExtent;
  }

  @override
  Simulation? createBallisticSimulation(
    ScrollMetrics position,
    double velocity,
  ) {
    // Out of range and moving further out: the parent puts us back in range.
    if ((velocity <= 0.0 && position.pixels <= position.minScrollExtent) ||
        (velocity >= 0.0 && position.pixels >= position.maxScrollExtent)) {
      return super.createBallisticSimulation(position, velocity);
    }
    final tolerance = toleranceFor(position);
    final target = _targetPixels(position, tolerance, velocity);
    if (target != position.pixels) {
      return ScrollSpringSimulation(
        spring,
        position.pixels,
        target,
        velocity,
        tolerance: tolerance,
      );
    }
    return null;
  }

  @override
  bool get allowImplicitScrolling => false;
}

/// Places every child of a [KeyboardBody] at its resolved hit bounds.
///
/// A turned key or sensor is placed at its rotated bounds instead: that
/// box is its semantics and focus rectangle, and the key centres its
/// unrotated self inside it.
@internal
class KeyboardBodyLayout extends MultiChildLayoutDelegate {
  /// Creates a delegate for [geometry].
  ///
  /// [stripViewports] holds the viewport of each top-level scroll strip, by
  /// strip id. [sensorGeometry] holds where each sensor goes, by sensor id.
  KeyboardBodyLayout(
    this.geometry, {
    this.sensorGeometry = const {},
    this.stripViewports = const {},
    this.groups = const [],
  });

  /// Where each key goes.
  final Map<String, KeyGeometry> geometry;

  /// Where each sensor goes.
  final Map<String, SensorGeometry> sensorGeometry;

  /// Where each top-level strip viewport goes, by strip id.
  final Map<String, Rect> stripViewports;

  /// Where each key group plate goes.
  final List<KeyGroupGeometry> groups;

  @override
  void performLayout(Size size) {
    for (final entry in geometry.entries) {
      if (!hasChild(entry.key)) continue;
      final rect = entry.value.rotation == 0
          ? entry.value.hitBounds
          : entry.value.bounds;
      layoutChild(entry.key, BoxConstraints.tight(rect.size));
      positionChild(entry.key, rect.topLeft);
    }
    for (final entry in sensorGeometry.entries) {
      final id = _SensorBoxId(entry.key);
      if (!hasChild(id)) continue;
      final rect = entry.value.rotation == 0
          ? entry.value.bounds
          : entry.value.rotatedBounds;
      layoutChild(id, BoxConstraints.tight(rect.size));
      positionChild(id, rect.topLeft);
    }
    for (final entry in stripViewports.entries) {
      final id = _stripBoxId(entry.key);
      if (!hasChild(id)) continue;
      final viewport = entry.value;
      layoutChild(id, BoxConstraints.tight(viewport.size));
      positionChild(id, viewport.topLeft);
    }
    for (final group in groups) {
      final plate = group.platePath;
      if (plate == null) continue;
      final bounds = plate.getBounds();
      final id = _GroupPlateBoxId(group.id);
      if (!hasChild(id)) continue;
      layoutChild(id, BoxConstraints.tight(bounds.size));
      positionChild(id, bounds.topLeft);
    }
  }

  @override
  bool shouldRelayout(KeyboardBodyLayout oldDelegate) =>
      oldDelegate.geometry != geometry ||
      !mapEquals(oldDelegate.sensorGeometry, sensorGeometry) ||
      !mapEquals(oldDelegate.stripViewports, stripViewports) ||
      !listEquals(oldDelegate.groups, groups);
}

/// A [CustomMultiChildLayout] whose children are hit through their shapes.
class _ShapedCustomMultiChildLayout extends CustomMultiChildLayout {
  const _ShapedCustomMultiChildLayout({
    required super.delegate,
    required this.geometry,
    required this.sensorGeometry,
    required this.hitPolicy,
    required this.stripPaintOrders,
    required this.groups,
    super.children,
  });

  final Map<String, KeyGeometry> geometry;
  final Map<String, SensorGeometry> sensorGeometry;
  final KeyShapeHitPolicy hitPolicy;
  final Map<String, int> stripPaintOrders;
  final List<KeyGroupGeometry> groups;

  @override
  RenderCustomMultiChildLayoutBox createRenderObject(BuildContext context) =>
      _RenderShapedMultiChildLayout(
        delegate: delegate,
        geometry: geometry,
        sensorGeometry: sensorGeometry,
        hitPolicy: hitPolicy,
        stripPaintOrders: stripPaintOrders,
        groups: groups,
      );

  @override
  void updateRenderObject(
    BuildContext context,
    covariant RenderCustomMultiChildLayoutBox renderObject,
  ) {
    super.updateRenderObject(context, renderObject);
    (renderObject as _RenderShapedMultiChildLayout)
      ..geometry = geometry
      ..sensorGeometry = sensorGeometry
      ..hitPolicy = hitPolicy
      ..stripPaintOrders = stripPaintOrders
      ..groups = groups;
  }
}

/// Routes a touch to the key whose shape is under it.
///
/// The layout already gives each key its cell. This only decides which cell's
/// key a touch belongs to, so the key widgets keep their own press handling and
/// a touch never starts two presses.
class _RenderShapedMultiChildLayout extends RenderCustomMultiChildLayoutBox {
  _RenderShapedMultiChildLayout({
    required super.delegate,
    required this.geometry,
    required this.sensorGeometry,
    required this.hitPolicy,
    required this.stripPaintOrders,
    required this.groups,
  });

  Map<String, KeyGeometry> geometry;
  Map<String, SensorGeometry> sensorGeometry;
  KeyShapeHitPolicy hitPolicy;
  Map<String, int> stripPaintOrders;
  List<KeyGroupGeometry> groups;

  /// The stacking position of [child], a key, sensor or strip box.
  int _paintOrderOf(RenderBox child) {
    final id = (child.parentData! as MultiChildLayoutParentData).id;
    // Plates paint behind every key and sensor.
    if (id is _GroupPlateBoxId) return -1;
    if (id is _SensorBoxId) {
      return sensorGeometry[id.id]?.paintOrder ?? 0;
    }
    final key = geometry[id];
    return key?.paintOrder ?? stripPaintOrders[id] ?? 0;
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    // Children are listed in reading order for focus and semantics, but a
    // free canvas stacks them in list order, so paint by stacking position.
    final children = <(int, RenderBox)>[];
    var index = 0;
    for (
      RenderBox? child = firstChild;
      child != null;
      child = childAfter(child)
    ) {
      children.add((index++, child));
    }
    children.sort((a, b) {
      final byPaint = _paintOrderOf(a.$2).compareTo(_paintOrderOf(b.$2));
      return byPaint != 0 ? byPaint : a.$1.compareTo(b.$1);
    });
    for (final (_, child) in children) {
      final parentData = child.parentData! as MultiChildLayoutParentData;
      context.paintChild(child, offset + parentData.offset);
    }
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    final targets =
        <
          ({
            RenderBox child,
            int index,
            int paintOrder,
            Object id,
            String? keyId,
            KeyGeometry? key,
            SensorGeometry? sensor,
          })
        >[];
    var index = 0;
    for (
      RenderBox? child = firstChild;
      child != null;
      child = childAfter(child)
    ) {
      final Object id = (child.parentData! as MultiChildLayoutParentData).id!;
      if (id is _GroupPlateBoxId) {
        // A plate never takes a touch by itself.
        index++;
        continue;
      }
      if (id is _SensorBoxId) {
        final sensor = sensorGeometry[id.id];
        if (sensor != null) {
          targets.add((
            child: child,
            index: index,
            paintOrder: sensor.paintOrder,
            id: id,
            keyId: null,
            key: null,
            sensor: sensor,
          ));
        }
      } else {
        // String is an extension type over String, so a type test cannot tell a
        // key from a strip box; having geometry can.
        final key = id is String ? geometry[id] : null;
        targets.add((
          child: child,
          index: index,
          paintOrder: key?.paintOrder ?? stripPaintOrders[id] ?? 0,
          id: id,
          keyId: key == null ? null : id as String,
          key: key,
          sensor: null,
        ));
      }
      index++;
    }
    // Topmost first: a free canvas stacks its children by list order, and
    // sensors and keys share one paint order.
    targets.sort((a, b) {
      final byPaint = b.paintOrder.compareTo(a.paintOrder);
      return byPaint != 0 ? byPaint : b.index.compareTo(a.index);
    });

    for (final target in targets) {
      final child = target.child;
      final parentData = child.parentData! as MultiChildLayoutParentData;
      final local = position - parentData.offset;
      final sensor = target.sensor;
      if (sensor != null) {
        if (!sensor.contains(position)) continue;
        return child.hitTest(result, position: local);
      }
      final key = target.key;
      if (key != null) {
        if (!_contains(key, position)) continue;
        return child.hitTest(
          result,
          position: _clampedToKey(key, local, child.size),
        );
      }
      // A scroll strip is one child with its own keys inside; it hit tests them
      // itself, so a touch in its viewport goes straight to it.
      if (!(parentData.offset & child.size).contains(position)) continue;
      return result.addWithPaintOffset(
        offset: parentData.offset,
        position: position,
        hitTest: (result, transformed) =>
            child.hitTest(result, position: transformed),
      );
    }

    // A partitioned group owns its plate: a touch there resolves by angle
    // and radius to a sector or the centre, also in the spacing gap
    // between slices. A dead hole takes the touch and gives it nothing.
    for (final group in groups.reversed) {
      if (!group.isPartitioned) continue;
      final plate = group.platePath;
      if (plate == null || !plate.contains(position)) continue;
      final memberId = group.resolvePartitionedMember(position);
      if (memberId == null) return false;
      for (final target in targets) {
        if (target.keyId != memberId) continue;
        final child = target.child;
        final parentData = child.parentData! as MultiChildLayoutParentData;
        final local = position - parentData.offset;
        return child.hitTest(
          result,
          position: _clampedToKey(geometry[memberId]!, local, child.size),
        );
      }
      return false;
    }
    // A touch on a free-form plate between its members goes to the nearest
    // member still standing, as a touch between canvas keys does. A touch
    // outside the plate is not the group's.
    if (hitPolicy == KeyShapeHitPolicy.nearest) {
      for (final group in groups.reversed) {
        if (group.isPartitioned) continue;
        final plate = group.platePath;
        if (plate == null || !plate.contains(position)) continue;
        String? nearest;
        var best = double.infinity;
        for (final target in targets) {
          final id = target.keyId;
          if (id == null || !group.memberIds.contains(id)) continue;
          final distance = _distanceTo(geometry[id]!, position);
          if (distance < best) {
            best = distance;
            nearest = id;
          }
        }
        if (nearest == null) continue;
        for (final target in targets) {
          if (target.keyId != nearest) continue;
          final child = target.child;
          final parentData = child.parentData! as MultiChildLayoutParentData;
          final local = position - parentData.offset;
          return child.hitTest(
            result,
            position: _clampedToKey(geometry[nearest]!, local, child.size),
          );
        }
      }
    }

    final ids = <String>{
      for (final target in targets)
        if (target.keyId != null) target.keyId!,
    };
    final targetId = _targetAt(position, ids);
    if (targetId == null) return false;
    for (final target in targets) {
      if (target.keyId != targetId) continue;
      final child = target.child;
      final parentData = child.parentData! as MultiChildLayoutParentData;
      final local = position - parentData.offset;
      return child.hitTest(
        result,
        position: _clampedToKey(geometry[targetId]!, local, child.size),
      );
    }
    return false;
  }

  /// [local] inside [key]'s box, for a child that was chosen from outside
  /// its box.
  ///
  /// The nearest key can be a neighbour, and Flutter only hit tests inside a
  /// child's box. Clamping lets the press start there; the pointer's global
  /// position is unchanged, so gestures still see the real one.
  ///
  /// A turned key's box is its bounds, with its unrotated self centred
  /// inside, so the clamp lands in that centred part: a touch in a
  /// turned corner still reaches the key's handler.
  static Offset _clampedToKey(KeyGeometry key, Offset local, Size size) {
    if (key.rotation == 0) return _clampedToChild(local, size);
    final inner = key.hitBounds.shift(-key.bounds.topLeft);
    return Offset(
      local.dx.clamp(inner.left, math.max(inner.left, inner.right - 0.01)),
      local.dy.clamp(inner.top, math.max(inner.top, inner.bottom - 0.01)),
    );
  }

  static Offset _clampedToChild(Offset local, Size size) => Offset(
    local.dx.clamp(0.0, math.max(0.0, size.width - 0.01)),
    local.dy.clamp(0.0, math.max(0.0, size.height - 0.01)),
  );

  /// The key a touch at [position] belongs to, or null for none.
  String? _targetAt(Offset position, Set<String> ids) {
    // Topmost first: a free canvas stacks its children by list order, so the
    // last placed key wins an overlap, not the first.
    final candidates = ids.toList()
      ..sort((a, b) {
        final byPaint = geometry[b]!.paintOrder.compareTo(
          geometry[a]!.paintOrder,
        );
        return byPaint != 0
            ? byPaint
            : geometry[b]!.focusOrder.compareTo(geometry[a]!.focusOrder);
      });
    for (final id in candidates) {
      if (_contains(geometry[id]!, position)) return id;
    }
    String? containing;
    for (final id in candidates) {
      final key = geometry[id]!;
      if (key.hitBounds.contains(key.toLocal(position))) {
        containing = id;
        break;
      }
    }
    if (hitPolicy == KeyShapeHitPolicy.none) return null;
    if (containing == null) return _keyBesideMargin(position, candidates);
    // A touch in a cell but outside every shape goes to the nearest one. The
    // cell it landed in wins ties, so a plain rectangle keeps its whole cell.
    var nearest = containing;
    var best = _distanceTo(geometry[containing]!, position);
    for (final id in candidates) {
      if (id == containing) continue;
      final distance = _distanceTo(geometry[id]!, position);
      if (distance < best) {
        best = distance;
        nearest = id;
      }
    }
    return nearest;
  }

  /// The outer key of a row that [position] lies just beside, if any.
  ///
  /// A row of fewer keys is indented, such as the one with A and L. The room
  /// left and right of it is up to half a key wide, too narrow to be meant as
  /// empty space, so a touch there belongs to the key next to it. Wider gaps
  /// stay inert.
  String? _keyBesideMargin(Offset position, List<String> candidates) {
    String? nearest;
    var best = double.infinity;
    for (final id in candidates) {
      final key = geometry[id]!;
      // The room beside a row's outer keys is an upright row's, so only
      // unrotated rectangle keys claim it.
      if (key.rotation != 0) continue;
      final shape = key.shape;
      if (shape != null && shape is! RectangleKeyShape) continue;
      final bounds = key.hitBounds;
      if (position.dy < bounds.top || position.dy >= bounds.bottom) continue;
      // Half a key, and the margin beside the outermost keys.
      final reach =
          bounds.width / 2 + (bounds.width - key.keycap.width) / 2 + 1;
      final isBeside = position.dx < bounds.left
          ? bounds.left <= reach
          : size.width - bounds.right <= reach;
      if (!isBeside) continue;
      final distance = _distanceToRect(bounds, position);
      if (distance < best) {
        best = distance;
        nearest = id;
      }
    }
    return nearest;
  }

  /// Whether [position], in body coordinates, is inside [geometry].
  ///
  /// The point is mapped into the key's frame first, so a turned key is
  /// touched where it lies; an upright key's frame is the body's.
  bool _contains(KeyGeometry geometry, Offset position) {
    final local = geometry.toLocal(position);
    final shape = geometry.shape;
    if (shape == null || shape is RectangleKeyShape) {
      return geometry.hitBounds.contains(local);
    }
    if (shape.usesOutlineSpacing) {
      // The touchable outline is the inset one: a touch in the spacing on
      // a shared edge belongs to no outline and falls through to the
      // nearest one below.
      return shape
          .outlinePathFor(
            geometry.keycap,
            geometry.outlineInset,
            geometry.outlineCornerRadius,
          )
          .contains(local);
    }
    return shape.contains(geometry.keycap, local);
  }

  /// How far [position] is from [geometry]'s outline.
  ///
  /// Measured in the key's frame, which turning preserves distances in:
  /// for a shaped key this is the distance to its turned outline in the
  /// body. A plain turned rectangle measures to its keycap outline, as
  /// its outline path does; an upright plain rectangle keeps its cell,
  /// as it always has.
  double _distanceTo(KeyGeometry geometry, Offset position) {
    final local = geometry.toLocal(position);
    final shape = geometry.shape;
    if (shape == null || shape is RectangleKeyShape) {
      return _distanceToRect(
        geometry.rotation == 0 ? geometry.hitBounds : geometry.keycap,
        local,
      );
    }
    final path = shape.usesOutlineSpacing
        ? shape.outlinePathFor(
            geometry.keycap,
            geometry.outlineInset,
            geometry.outlineCornerRadius,
          )
        : shape.pathFor(geometry.keycap);
    if (path.contains(local)) return 0;
    return _distanceToPath(path, local);
  }

  static double _distanceToRect(Rect rect, Offset point) {
    final dx = point.dx < rect.left
        ? rect.left - point.dx
        : (point.dx > rect.right ? point.dx - rect.right : 0.0);
    final dy = point.dy < rect.top
        ? rect.top - point.dy
        : (point.dy > rect.bottom ? point.dy - rect.bottom : 0.0);
    return math.sqrt(dx * dx + dy * dy);
  }

  /// How far [point] is from the outline of [path].
  ///
  /// The path is sampled, which is accurate enough to choose a key and only
  /// runs on pointer down.
  static double _distanceToPath(Path path, Offset point) {
    var best = double.infinity;
    for (final metric in path.computeMetrics()) {
      final length = metric.length;
      if (length <= 0) continue;
      final steps = (length / 2).ceil().clamp(8, 256);
      Offset? previous;
      for (var i = 0; i <= steps; i++) {
        final current = metric
            .getTangentForOffset(length * i / steps)
            ?.position;
        if (current == null) continue;
        if (previous == null) {
          best = math.min(best, (point - current).distance);
        } else {
          best = math.min(best, _distanceToSegment(point, previous, current));
        }
        previous = current;
      }
    }
    return best;
  }

  static double _distanceToSegment(Offset point, Offset a, Offset b) {
    final ab = b - a;
    final lengthSquared = ab.distanceSquared;
    if (lengthSquared == 0) return (point - a).distance;
    final ap = point - a;
    final t = ((ap.dx * ab.dx + ap.dy * ab.dy) / lengthSquared).clamp(0.0, 1.0);
    return (point - (a + ab * t)).distance;
  }
}
