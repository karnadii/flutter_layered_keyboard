import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../models/key_binding.dart';
import '../theme/keyboard_theme.dart';
import 'layered_keyboard_scope.dart';

/// Builds a keycap that may be moving.
typedef KeyMotionBuilder =
    Widget Function(BuildContext context, KeyMotionDetails details);

/// How a [KeyMotion] moves its keycap now.
@immutable
final class KeyMotionDetails {
  /// Creates the details of one build.
  const KeyMotionDetails({this.slide, this.press});

  /// How far the first alternate has replaced the label, from 0 to 1, or null
  /// while it isn't moving.
  final Animation<double>? slide;

  /// How far the key is pressed, from 0 to 1, or null while it isn't moving.
  final Animation<double>? press;
}

/// Moves a keycap as it is pressed and as a finger slides down on it.
///
/// A press sinks the key and lets it spring back. A tap is often shorter than
/// the way down, so a release waits for the key to arrive. A slide follows the
/// finger, and the label returns after it.
final class KeyMotion extends StatefulWidget {
  /// Creates the motion of one key.
  const KeyMotion({
    super.key,
    this.binding,
    required this.isEnabled,
    required this.isPressed,
    this.slide = 0,
    required this.depth,
    required this.builder,
  });

  /// How long a key takes to go down.
  static const Duration pressDuration = Duration(milliseconds: 50);

  /// How long a key takes to spring back.
  static const Duration releaseDuration = Duration(milliseconds: 220);

  /// How long the label takes to catch up with a fast finger.
  static const Duration slideDuration = Duration(milliseconds: 70);

  /// How long the label takes to return after a slide.
  static const Duration slideReturnDuration = Duration(milliseconds: 200);

  /// The key. Another one in its place does not take over a slide. Null for
  /// something pressed like a key that isn't one.
  final KeyBinding? binding;

  /// Whether the key moves at all.
  final bool isEnabled;

  /// Whether the key is down.
  final bool isPressed;

  /// How far the finger has slid to the first alternate, from 0 to 1.
  final double slide;

  /// How far each edge of the key moves in when it is down.
  final double depth;

  /// Builds the keycap.
  final KeyMotionBuilder builder;

  @override
  State<KeyMotion> createState() => _KeyMotionState();
}

class _KeyMotionState extends State<KeyMotion> with TickerProviderStateMixin {
  /// The motion theme in scope, or an empty one (every built-in
  /// timing) when there is no scope above this key.
  ///
  /// Read without depending on the scope: it is read from
  /// `initState` and `didUpdateWidget`, where depending on an
  /// inherited widget is not allowed, and a theme change rebuilds
  /// the key above this one anyway.
  KeyboardMotionTheme get _motion =>
      context
          .getInheritedWidgetOfExactType<LayeredKeyboardScope>()
          ?.theme
          .effectiveMotion ??
      const KeyboardMotionTheme();
  // Most keys of a layer are never pressed, so they get no controllers.
  AnimationController? _press;
  AnimationController? _slide;

  @override
  void initState() {
    super.initState();
    if (!widget.isEnabled) return;
    if (widget.isPressed) _moveDown();
  }

  @override
  void didUpdateWidget(KeyMotion oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.isEnabled) {
      _press?.value = 0;
      _slide?.value = 0;
      return;
    }
    if (widget.binding != oldWidget.binding) _slide?.value = 0;
    if (widget.isPressed != oldWidget.isPressed) {
      widget.isPressed ? _moveDown() : _moveUp();
    }
    if (widget.slide != oldWidget.slide) _slideFrom(oldWidget.slide);
  }

  void _moveDown() {
    final press = _press ??= (AnimationController(vsync: this)
      ..addStatusListener((status) {
        if (status.isCompleted && !widget.isPressed) _moveUp();
      }));
    press.animateTo(
      1,
      duration: _motion.keyPressDuration ?? KeyMotion.pressDuration,
    );
  }

  void _moveUp() {
    final press = _press;
    if (press == null || press.status == AnimationStatus.forward) return;
    press.animateBack(
      0,
      duration: _motion.keyReleaseDuration ?? KeyMotion.releaseDuration,
    );
  }

  void _slideFrom(double old) {
    final slide = _slide ??= (AnimationController(vsync: this)
      ..addStatusListener((status) {
        if (status.isCompleted && widget.slide == 0) _returnLabel();
        // Drops the alternate from the key.
        if (status.isDismissed && mounted) setState(() {});
      }));
    final target = widget.slide;
    if (target == 0 && !widget.isPressed) {
      // A flick that typed the alternate shows it before the label returns.
      if (old == 1 && slide.status == AnimationStatus.forward) return;
      _returnLabel();
    } else if (!slide.isAnimating && (target - slide.value).abs() < 0.3) {
      slide.value = target;
    } else {
      slide.animateTo(
        target,
        duration: _motion.keySlideDuration ?? KeyMotion.slideDuration,
      );
    }
  }

  void _returnLabel() => _slide?.animateBack(
    0,
    duration: _motion.keySlideReturnDuration ?? KeyMotion.slideReturnDuration,
    curve: Curves.easeOutCubic,
  );

  @override
  void dispose() {
    _press?.dispose();
    _slide?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final slide = _slide;
    final isSliding = slide != null && (widget.slide > 0 || !slide.isDismissed);
    // Reduced motion draws the end state. A controller held at 0 would paint
    // the cap unpressed while the key is still down.
    final press = widget.isEnabled ? _press : null;
    return _SinkingKey(
      press: press,
      depth: widget.depth,
      child: widget.builder(
        context,
        KeyMotionDetails(slide: isSliding ? slide : null, press: press),
      ),
    );
  }
}

/// Paints [child] smaller while [press] is above 0.
class _SinkingKey extends SingleChildRenderObjectWidget {
  const _SinkingKey({
    required this.press,
    required this.depth,
    required super.child,
  });

  final AnimationController? press;
  final double depth;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderSinkingKey(press, depth);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    (renderObject as _RenderSinkingKey)
      ..press = press
      ..depth = depth;
  }
}

class _RenderSinkingKey extends RenderProxyBox {
  _RenderSinkingKey(this._press, this._depth);

  AnimationController? _press;
  set press(AnimationController? value) {
    if (identical(value, _press)) return;
    if (attached) _press?.removeListener(markNeedsPaint);
    _press = value;
    if (attached) _press?.addListener(markNeedsPaint);
    markNeedsPaint();
  }

  double _depth;
  set depth(double value) {
    if (value == _depth) return;
    _depth = value;
    markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _press?.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _press?.removeListener(markNeedsPaint);
    super.detach();
  }

  /// How far down the key is: 1 at the bottom, and a little below 0 as it
  /// springs back.
  double get _sink {
    final press = _press;
    if (press == null) return 0;
    return press.status == AnimationStatus.reverse
        ? 1 - Curves.easeOutBack.transform(1 - press.value)
        : Curves.easeOut.transform(press.value);
  }

  /// The edges move by a distance, not a share of the size, so the spacebar
  /// sinks as deep as a letter.
  Matrix4? get _transform {
    final inset = _sink * _depth * 2;
    if (inset == 0 || size.isEmpty) return null;
    final scaleX = math.max(0.5, 1 - inset / size.width);
    final scaleY = math.max(0.5, 1 - inset / size.height);
    return Matrix4.identity()
      ..translateByDouble(
        size.width * (1 - scaleX) / 2,
        size.height * (1 - scaleY) / 2,
        0,
        1,
      )
      ..scaleByDouble(scaleX, scaleY, 1, 1);
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    final sink = _transform;
    if (sink != null) transform.multiply(sink);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final transform = _transform;
    if (transform == null) {
      layer = null;
      super.paint(context, offset);
      return;
    }
    layer = context.pushTransform(
      needsCompositing,
      offset,
      transform,
      super.paint,
      oldLayer: layer is TransformLayer ? layer as TransformLayer? : null,
    );
  }
}
