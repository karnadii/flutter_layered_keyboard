import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart' show kTouchSlop;
import 'package:flutter/widgets.dart';

import '../layout/key_geometry.dart';
import '../layout/layout_resolver.dart';
import '../models/key_binding.dart';
import '../models/key_id.dart';
import '../theme/keyboard_theme.dart';
import 'layered_keyboard_key.dart';
import 'layered_keyboard_scope.dart';

/// Wraps or replaces one key.
///
/// [child] is the default key for [definition]. Return it inside another
/// widget to decorate it, or return something else to replace it; a
/// replacement reads `LayeredKeyboardScope.of(context)` for the controller and
/// theme.
typedef KeyBuilder = Widget Function(
  BuildContext context,
  KeyBinding definition,
  Widget child,
);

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
  final keyboardPadding = theme.keyboardPadding;
  // No room for the padding: the rows take the whole height.
  final applyVerticalPadding =
      height == null || height > keyboardPadding.vertical * scaleFactor;
  return LayoutMetrics(
    width: width,
    unitHeight: theme.keyHeight * scaleFactor,
    height: height,
    bodyUnits: bodyUnits,
    keyGap: keyGap,
    padding: EdgeInsets.fromLTRB(
      keyboardPadding.left * scaleFactor + keyGap.width,
      applyVerticalPadding ? keyboardPadding.top * scaleFactor : 0.0,
      keyboardPadding.right * scaleFactor + keyGap.width,
      applyVerticalPadding ? keyboardPadding.bottom * scaleFactor : 0.0,
    ),
  );
}

/// The layout id of the viewport of the strip [id].
///
/// A string cannot collide with a [KeyId], so strips and keys share the child
/// space of the body layout.
String _stripBoxId(String id) => 'strip:$id';

/// The keys of a keyboard, placed at their resolved rectangles.
///
/// Every key is a [LayoutId] named by its [KeyId], so [KeyboardBodyLayout] can
/// place it from geometry alone. A [KeyId] keeps its element across layer
/// changes: [LayoutId] keys its child by the id.
///
/// A key inside a [ScrollStripGeometry] is placed by that strip's own layout
/// instead, under the strip's viewport.
@internal
class KeyboardBody extends StatelessWidget {
  /// Creates a key area of [size] holding [definitions] at [geometry].
  const KeyboardBody({
    super.key,
    required this.size,
    required this.geometry,
    required this.definitions,
    this.keyBuilder,
    this.strips = const [],
    this.stripControllerFor,
  });

  /// The size of the key area, outer padding included.
  final Size size;

  /// Where each key goes, relative to the top-left corner of the key area.
  final Map<KeyId, KeyGeometry> geometry;

  /// The key at each slot, by id.
  final Map<KeyId, KeyBinding> definitions;

  /// Wraps or replaces each key.
  final KeyBuilder? keyBuilder;

  /// The scroll strips of the layout.
  final List<ScrollStripGeometry> strips;

  /// The scroll controller of a strip, kept across rebuilds and layers.
  final ScrollController Function(String id)? stripControllerFor;

  @override
  Widget build(BuildContext context) {
    // A slot without a binding is empty space, so it gets no widget.
    final stripOfKey = <KeyId, ScrollStripGeometry>{};
    for (final strip in strips) {
      for (final id in strip.keyIds) {
        stripOfKey[id] = strip;
      }
    }
    final entries = <({int order, Widget child})>[];
    final directIds =
        geometry.keys
            .where(definitions.containsKey)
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
            definitions: definitions,
            keyBuilder: keyBuilder,
            controllerFor: controllerFor!,
          ),
        ),
      ));
    }
    entries.sort((a, b) => a.order.compareTo(b.order));

    return SizedBox.fromSize(
      size: size,
      child: CustomMultiChildLayout(
        delegate: KeyboardBodyLayout(
          geometry,
          stripViewports: {
            for (final strip in topLevel) strip.id: strip.viewport,
          },
        ),
        children: [for (final entry in entries) entry.child],
      ),
    );
  }

  Widget _buildKey(BuildContext context, KeyId id) {
    final definition = definitions[id]!;
    final key = LayeredKeyboardKey(definition: definition);
    return keyBuilder?.call(context, definition, key) ?? key;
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
    required this.definitions,
    required this.controllerFor,
    this.keyBuilder,
  });

  /// Where the strip is and which keys it shows.
  final ScrollStripGeometry strip;

  /// Every strip of the layout, to find the ones nested in this one.
  final List<ScrollStripGeometry> strips;

  /// Where each key of the layout is.
  final Map<KeyId, KeyGeometry> geometry;

  /// The key at each slot, by id.
  final Map<KeyId, KeyBinding> definitions;

  /// The scroll controller of a strip, by strip id.
  final ScrollController Function(String id) controllerFor;

  /// Wraps or replaces each key.
  final KeyBuilder? keyBuilder;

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
          LayeredKeyboardScope.maybeOf(context)?.keyPressOwner
              ?.cancelForScroll(pointer);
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
    if (!strip.snapToPages) return null;
    return _SnapScrollPhysics(pageExtent: strip.visibleExtent);
  }

  @override
  Widget build(BuildContext context) {
    final strip = widget.strip;
    final viewport = strip.viewport;
    final entries = <({int order, Widget child})>[];
    for (final id in strip.keyIds) {
      if (!widget.definitions.containsKey(id)) continue;
      final keyGeometry = widget.geometry[id]!;
      entries.add((
        order: keyGeometry.focusOrder,
        child: Positioned.fromRect(
          key: ValueKey(id),
          rect: keyGeometry.hitBounds.shift(-viewport.topLeft),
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
            definitions: widget.definitions,
            keyBuilder: widget.keyBuilder,
            controllerFor: widget.controllerFor,
          ),
        ),
      ));
    }
    entries.sort((a, b) => a.order.compareTo(b.order));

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
            child: Stack(children: [for (final entry in entries) entry.child]),
          ),
        ),
      ),
    );
  }

  Widget _buildKey(BuildContext context, KeyId id) {
    final definition = widget.definitions[id]!;
    final key = LayeredKeyboardKey(definition: definition);
    return widget.keyBuilder?.call(context, definition, key) ?? key;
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
@internal
class KeyboardBodyLayout extends MultiChildLayoutDelegate {
  /// Creates a delegate for [geometry].
  ///
  /// [stripViewports] holds the viewport of each top-level scroll strip, by
  /// strip id.
  KeyboardBodyLayout(this.geometry, {this.stripViewports = const {}});

  /// Where each key goes.
  final Map<KeyId, KeyGeometry> geometry;

  /// Where each top-level strip viewport goes, by strip id.
  final Map<String, Rect> stripViewports;

  @override
  void performLayout(Size size) {
    for (final entry in geometry.entries) {
      if (!hasChild(entry.key)) continue;
      final hitBounds = entry.value.hitBounds;
      layoutChild(entry.key, BoxConstraints.tight(hitBounds.size));
      positionChild(entry.key, hitBounds.topLeft);
    }
    for (final entry in stripViewports.entries) {
      final id = _stripBoxId(entry.key);
      if (!hasChild(id)) continue;
      final viewport = entry.value;
      layoutChild(id, BoxConstraints.tight(viewport.size));
      positionChild(id, viewport.topLeft);
    }
  }

  @override
  bool shouldRelayout(KeyboardBodyLayout oldDelegate) =>
      oldDelegate.geometry != geometry ||
      !mapEquals(oldDelegate.stripViewports, stripViewports);
}
