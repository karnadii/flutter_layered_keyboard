import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import 'layered_keyboard_scope.dart';

/// Animates the keyboard between its keys and its panels, and between panels.
///
/// When [panelId] changes, the old content is kept as a picture while the new
/// one is already live underneath. Only one of the two is ever in the tree, so
/// keys, focus, scroll positions and screen readers never see a copy.
///
/// The old content fades out first, then the new one fades in over the
/// same theme background, so the two never show through each other. An
/// opening panel rises a little into place and a closing one sinks. The
/// height eases from the old content's to the new one's with the bottom
/// edge fixed, so keys that are in both stay in place.
@internal
class PanelTransition extends StatefulWidget {
  /// Creates a transition around [child].
  const PanelTransition({
    super.key,
    required this.panelId,
    required this.depth,
    required this.child,
  });

  /// How long opening or changing a panel takes.
  static const Duration openDuration = Duration(milliseconds: 240);

  /// How long closing a panel takes.
  static const Duration closeDuration = Duration(milliseconds: 200);

  /// The panel on top, or null while the keys are shown.
  final String? panelId;

  /// How many panels are open. A smaller number than before is a close.
  final int depth;

  /// The content: the toolbar and the keys or panel below it.
  final Widget child;

  @override
  State<PanelTransition> createState() => _PanelTransitionState();
}

class _PanelTransitionState extends State<PanelTransition>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animation = AnimationController(
    vsync: this,
    value: 1,
  )..addStatusListener(_dropPictureWhenDone);

  ui.Image? _picture;
  double _oldHeight = 0;
  bool _isClosing = false;

  @override
  void didUpdateWidget(PanelTransition oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.panelId == widget.panelId) return;
    _isClosing = widget.depth < oldWidget.depth;
    _start();
  }

  void _start() {
    final box = context.findRenderObject();
    if (MediaQuery.disableAnimationsOf(context) ||
        !TickerMode.valuesOf(context).enabled ||
        box is! _RenderPanelTransition ||
        !box.hasSize ||
        box.size.isEmpty) {
      _animation.value = 1;
      _disposePicture();
      return;
    }
    // Taken before the old one goes: a change during a transition starts from
    // what is on screen, that old picture included.
    final picture = box.takePicture(MediaQuery.devicePixelRatioOf(context));
    _disposePicture();
    _picture = picture;
    _oldHeight = box.size.height;
    final motion = context
        .getInheritedWidgetOfExactType<LayeredKeyboardScope>()
        ?.theme
        .effectiveMotion;
    _animation
      ..duration =
          (_isClosing
              ? motion?.panelCloseDuration
              : motion?.panelOpenDuration) ??
          (_isClosing
              ? PanelTransition.closeDuration
              : PanelTransition.openDuration)
      ..forward(from: 0);
  }

  void _dropPictureWhenDone(AnimationStatus status) {
    if (!status.isCompleted || _picture == null) return;
    setState(_disposePicture);
  }

  void _disposePicture() {
    final picture = _picture;
    _picture = null;
    if (picture == null) return;
    // The render object may still paint it in this frame.
    WidgetsBinding.instance.addPostFrameCallback((_) => picture.dispose());
  }

  @override
  void dispose() {
    _animation.dispose();
    _disposePicture();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _PanelTransitionBox(
    animation: _animation,
    picture: _picture,
    oldHeight: _oldHeight,
    isClosing: _isClosing,
    child: widget.child,
  );
}

class _PanelTransitionBox extends SingleChildRenderObjectWidget {
  const _PanelTransitionBox({
    required this.animation,
    required this.picture,
    required this.oldHeight,
    required this.isClosing,
    required super.child,
  });

  final Animation<double> animation;
  final ui.Image? picture;
  final double oldHeight;
  final bool isClosing;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderPanelTransition(
        animation: animation,
        picture: picture,
        oldHeight: oldHeight,
        isClosing: isClosing,
      );

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    (renderObject as _RenderPanelTransition)
      ..animation = animation
      ..oldHeight = oldHeight
      ..isClosing = isClosing
      ..picture = picture;
  }
}

class _RenderPanelTransition extends RenderShiftedBox {
  _RenderPanelTransition({
    required this._animation,
    required this._picture,
    required this.oldHeight,
    required this.isClosing,
  }) : super(null);

  /// How far a panel rises as it opens, as a share of its height.
  static const double _travel = 0.05;

  double oldHeight;
  bool isClosing;

  Animation<double> get animation => _animation;
  Animation<double> _animation;
  set animation(Animation<double> value) {
    if (identical(value, _animation)) return;
    if (attached) _animation.removeListener(markNeedsLayout);
    _animation = value;
    if (attached) _animation.addListener(markNeedsLayout);
    markNeedsLayout();
  }

  ui.Image? _picture;
  set picture(ui.Image? value) {
    if (identical(value, _picture)) return;
    _picture = value;
    markNeedsLayout();
  }

  bool get _isAnimating => _picture != null && !_animation.isCompleted;

  final LayerHandle<ClipRectLayer> _clipLayer = LayerHandle();
  final LayerHandle<OpacityLayer> _childLayer = LayerHandle();

  /// What was painted last, as an image of this box.
  ///
  /// It reads the layer rather than asking the box to paint, because the box
  /// is already due for another paint when the panel changes.
  ui.Image? takePicture(double pixelRatio) {
    final layer = this.layer;
    if (layer is! OffsetLayer) return null;
    return layer.toImageSync(Offset.zero & size, pixelRatio: pixelRatio);
  }

  // Its own layer is what [takePicture] reads.
  @override
  bool get isRepaintBoundary => true;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _animation.addListener(markNeedsLayout);
  }

  @override
  void detach() {
    _animation.removeListener(markNeedsLayout);
    super.detach();
  }

  @override
  void dispose() {
    _clipLayer.layer = null;
    _childLayer.layer = null;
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
    final progress = Curves.easeOutCubic.transform(_animation.value);
    size = _isAnimating
        ? constraints.constrain(
            Size(
              child.size.width,
              ui.lerpDouble(oldHeight, child.size.height, progress)!,
            ),
          )
        : child.size;
    // Bottom aligned: the keyboard grows and shrinks at its top edge.
    (child.parentData! as BoxParentData).offset = Offset(
      0,
      size.height - child.size.height,
    );
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (!_isAnimating) {
      _clipLayer.layer = null;
      _childLayer.layer = null;
      super.paint(context, offset);
      return;
    }
    _clipLayer.layer = context.pushClipRect(
      needsCompositing,
      offset,
      Offset.zero & size,
      isClosing ? _paintClosing : _paintOpening,
      oldLayer: _clipLayer.layer,
    );
  }

  /// The old content goes before the new one shows, as both at once would be
  /// two sets of keys and labels on top of each other. The intervals do
  /// not overlap: the picture is gone before the child starts to fade in,
  /// so nothing shows through the incoming panel.
  static const Curve _fadeOut = Interval(0, 0.35, curve: Curves.easeOut);
  static const Curve _fadeIn = Interval(0.35, 0.85, curve: Curves.easeOut);

  /// The old content fades and the new panel rises in its place.
  void _paintOpening(PaintingContext context, Offset offset) {
    final time = _animation.value;
    final rise = 1 - Curves.easeOutCubic.transform(time);
    _paintPicture(context, offset, 1 - _fadeOut.transform(time));
    _paintChild(
      context,
      offset + Offset(0, rise * size.height * _travel),
      _fadeIn.transform(time),
    );
  }

  /// The old panel sinks and fades, and the new content appears in place.
  void _paintClosing(PaintingContext context, Offset offset) {
    final time = _animation.value;
    final sink = Curves.easeOut.transform(time);
    _paintChild(context, offset, _fadeIn.transform(time));
    _paintPicture(
      context,
      offset + Offset(0, sink * size.height * _travel),
      1 - _fadeOut.transform(time),
    );
  }

  void _paintChild(PaintingContext context, Offset offset, double opacity) {
    _childLayer.layer = context.pushOpacity(
      offset,
      (opacity * 255).round(),
      super.paint,
      oldLayer: _childLayer.layer,
    );
  }

  void _paintPicture(PaintingContext context, Offset offset, double opacity) {
    final picture = _picture;
    if (picture == null || opacity <= 0) return;
    context.canvas.drawImageRect(
      picture,
      Offset.zero & Size(picture.width.toDouble(), picture.height.toDouble()),
      offset + Offset(0, size.height - oldHeight) & Size(size.width, oldHeight),
      Paint()
        ..color = Color.fromRGBO(0, 0, 0, opacity)
        ..filterQuality = FilterQuality.none,
    );
  }
}
