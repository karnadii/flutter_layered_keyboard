import 'dart:ui' show lerpDouble;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import 'layered_keyboard_scope.dart';

/// Eases the height of the key area when a layout with more or fewer rows
/// comes up.
///
/// The [child] has its final size at once and its bottom edge stays in place,
/// so the lower rows neither move nor change size. Only the visible part
/// grows: the toolbar rises and uncovers the new rows.
@internal
class KeyAreaTransition extends StatefulWidget {
  /// Creates a transition around [child].
  const KeyAreaTransition({
    super.key,
    required this.units,
    required this.panelId,
    required this.child,
  });

  /// How long a change of height takes.
  static const Duration duration = Duration(milliseconds: 220);

  /// Height of the key area in row units. A change starts the transition,
  /// while a height that follows the keyboard's width does not.
  final double units;

  /// The panel on top, or null. `PanelTransition` animates a change of it,
  /// also when the height changes with it.
  final String? panelId;

  /// The key area, or the panel in its place.
  final Widget child;

  @override
  State<KeyAreaTransition> createState() => _KeyAreaTransitionState();
}

class _KeyAreaTransitionState extends State<KeyAreaTransition>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: KeyAreaTransition.duration,
    value: 1,
  );
  late final CurvedAnimation _progress = CurvedAnimation(
    parent: _controller,
    curve: Curves.easeOutCubic,
  );
  double _oldHeight = 0;

  @override
  void didUpdateWidget(KeyAreaTransition oldWidget) {
    super.didUpdateWidget(oldWidget);
    _controller.duration =
        context
            .getInheritedWidgetOfExactType<LayeredKeyboardScope>()
            ?.theme
            .effectiveMotion
            .keyAreaDuration ??
        KeyAreaTransition.duration;
    if (oldWidget.panelId != widget.panelId) {
      _controller.value = 1;
    } else if (oldWidget.units != widget.units) {
      _start();
    }
  }

  void _start() {
    final box = context.findRenderObject();
    if (MediaQuery.disableAnimationsOf(context) ||
        !TickerMode.valuesOf(context).enabled ||
        box is! RenderBox ||
        !box.hasSize) {
      _controller.value = 1;
      return;
    }
    // A change during a transition starts from the height on screen.
    _oldHeight = box.size.height;
    _controller.forward(from: 0);
  }

  @override
  void dispose() {
    _progress.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _KeyAreaTransitionBox(
    progress: _progress,
    oldHeight: _oldHeight,
    child: widget.child,
  );
}

class _KeyAreaTransitionBox extends SingleChildRenderObjectWidget {
  const _KeyAreaTransitionBox({
    required this.progress,
    required this.oldHeight,
    required super.child,
  });

  final Animation<double> progress;
  final double oldHeight;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderKeyAreaTransition(progress: progress, oldHeight: oldHeight);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    (renderObject as _RenderKeyAreaTransition).oldHeight = oldHeight;
  }
}

class _RenderKeyAreaTransition extends RenderShiftedBox {
  _RenderKeyAreaTransition({required this.progress, required this._oldHeight})
    : super(null);

  /// The state keeps one animation for its life, so it never changes.
  final Animation<double> progress;

  double _oldHeight;
  set oldHeight(double value) {
    if (value == _oldHeight) return;
    _oldHeight = value;
    markNeedsLayout();
  }

  final LayerHandle<ClipRectLayer> _clipLayer = LayerHandle();

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    progress.addListener(markNeedsLayout);
  }

  @override
  void detach() {
    progress.removeListener(markNeedsLayout);
    super.detach();
  }

  @override
  void dispose() {
    _clipLayer.layer = null;
    super.dispose();
  }

  @override
  void performLayout() {
    final child = this.child;
    if (child == null) {
      size = constraints.smallest;
      return;
    }
    child.layout(constraints, parentUsesSize: true);
    size = constraints.constrain(
      Size(
        child.size.width,
        lerpDouble(_oldHeight, child.size.height, progress.value)!,
      ),
    );
    (child.parentData! as BoxParentData).offset = Offset(
      0,
      size.height - child.size.height,
    );
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final child = this.child;
    if (child == null || child.size.height <= size.height) {
      _clipLayer.layer = null;
      super.paint(context, offset);
      return;
    }
    _clipLayer.layer = context.pushClipRect(
      needsCompositing,
      offset,
      Offset.zero & size,
      super.paint,
      oldLayer: _clipLayer.layer,
    );
  }
}
