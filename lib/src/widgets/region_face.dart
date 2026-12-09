import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../gestures/region_engines/region_engine.dart';
import '../models/keyboard_region.dart';
import '../theme/keyboard_theme.dart';
import 'region_painters.dart';

/// What a region looks like: its plate and the control drawn on it.
///
/// It follows [visuals] directly while a finger holds the region, and settles
/// back with a short animation after the lift. With reduced motion it settles
/// at once.
class RegionFace extends StatelessWidget {
  /// Creates the face of [region].
  const RegionFace({
    super.key,
    required this.region,
    required this.visuals,
    required this.isPressed,
    required this.outline,
    required this.theme,
    required this.labelStyle,
    required this.scaleFactor,
    this.isFloating = false,
    this.shadows = const [],
  });

  /// What the region does, which decides its control.
  final KeyboardRegion region;

  /// The state of the region's engine.
  final RegionPressVisuals visuals;

  /// Whether a finger holds the region.
  final bool isPressed;

  /// The edge of the region.
  final RegionOutline outline;

  /// The region's resolved theme.
  final KeyboardRegionTheme theme;

  /// The style of a control's label, without a colour or size.
  final TextStyle labelStyle;

  /// The keyboard's scale.
  final double scaleFactor;

  /// Whether the region sits between keys that are cut around it.
  final bool isFloating;

  /// The shadows below the plate of a region that stands among keys.
  final List<BoxShadow> shadows;

  @override
  Widget build(BuildContext context) {
    final palette = RegionPalette(theme);
    return _Settling<double>(
      value: isPressed ? 1 : 0,
      isFollowing: false,
      duration: Duration(milliseconds: isPressed ? 90 : 240),
      createTween: _doubleTween,
      builder: (context, press) => CustomPaint(
        // A nub between keys stands on the keyboard itself.
        painter: isFloating && region is PointingStickRegion
            ? null
            : RegionPlatePainter(
                outline: outline,
                palette: palette,
                border: theme.border,
                press: press,
                shadows: shadows,
              ),
        child: _buildControl(context, palette, press),
      ),
    );
  }

  Widget _buildControl(
    BuildContext context,
    RegionPalette palette,
    double press,
  ) {
    final textScaler = MediaQuery.textScalerOf(context);
    return switch (region) {
      TouchpadRegion(:final mode) => _TouchpadControl(
        fingers: visuals.fingers,
        edgeScrollAxis: visuals.edgeScrollAxis,
        builder: (fingers, edgeScrollAxis) => CustomPaint(
          painter: TouchpadPainter(
            outline: outline,
            palette: palette,
            mode: mode,
            fingers: fingers,
            edgeScrollAxis: edgeScrollAxis,
            press: press,
            scaleFactor: scaleFactor,
          ),
        ),
      ),
      JoystickRegion(:final isSelfCentering, :final label) => _Settling<Offset>(
        value: isPressed || !isSelfCentering ? visuals.vector : Offset.zero,
        isFollowing: isPressed,
        // The cap passes the middle once before it rests, like a sprung stick.
        curve: Curves.easeOutBack,
        duration: const Duration(milliseconds: 260),
        createTween: _offsetTween,
        builder: (context, vector) => CustomPaint(
          painter: JoystickPainter(
            palette: palette,
            vector: vector,
            origin: visuals.stickOrigin,
            press: press,
            label: label,
            labelStyle: labelStyle,
            textScaler: textScaler,
          ),
        ),
      ),
      PointingStickRegion() => _Settling<Offset>(
        value: isPressed ? visuals.vector : Offset.zero,
        isFollowing: isPressed,
        curve: Curves.easeOutBack,
        createTween: _offsetTween,
        builder: (context, lean) => CustomPaint(
          painter: PointingStickPainter(
            palette: palette,
            lean: lean,
            press: press,
            isFloating: isFloating,
          ),
        ),
      ),
      DPadRegion(:final directions, :final centerAction, :final centerRadius) =>
        _Settling<Offset>(
          value: isPressed ? pushOf(visuals.directions) : Offset.zero,
          isFollowing: false,
          duration: Duration(milliseconds: isPressed ? 70 : 180),
          createTween: _offsetTween,
          builder: (context, push) => _Settling<double>(
            value: isPressed && visuals.isCenterPressed ? 1 : 0,
            isFollowing: false,
            duration: const Duration(milliseconds: 90),
            createTween: _doubleTween,
            builder: (context, centerPress) => CustomPaint(
              painter: DPadPainter(
                palette: palette,
                push: push,
                isEightWay: directions == 8,
                hasCenter: centerAction != null,
                centerRadius: centerRadius,
                centerPress: centerPress,
              ),
            ),
          ),
        ),
      TriggerRegion(
        :final axis,
        :final isSelfCentering,
        :final digitalThreshold,
        :final label,
      ) =>
        _Settling<double>(
          value: isPressed || !isSelfCentering ? visuals.value : 0,
          isFollowing: isPressed,
          createTween: _doubleTween,
          builder: (context, value) => _Settling<double>(
            value: visuals.isThresholdReached ? 1 : 0,
            isFollowing: false,
            duration: const Duration(milliseconds: 90),
            createTween: _doubleTween,
            builder: (context, thresholdPress) => CustomPaint(
              painter: TriggerPainter(
                outline: outline,
                palette: palette,
                value: value,
                axis: axis,
                threshold: digitalThreshold,
                thresholdPress: thresholdPress,
                press: press,
                label: label,
                labelStyle: labelStyle,
                textScaler: textScaler,
              ),
            ),
          ),
        ),
      WheelRegion(:final axis, :final detentPixels) => _Settling<double>(
        value: visuals.travel,
        isFollowing: isPressed,
        createTween: _doubleTween,
        builder: (context, travel) => CustomPaint(
          painter: WheelPainter(
            outline: outline,
            palette: palette,
            travel: travel,
            axis: axis,
            detentPixels: detentPixels,
            press: press,
          ),
        ),
      ),
      RotaryEncoderRegion(:final detentsPerTurn, :final label) =>
        _Settling<double>(
          value: visuals.travel,
          isFollowing: isPressed,
          createTween: _doubleTween,
          builder: (context, travel) => CustomPaint(
            painter: KnobPainter(
              palette: palette,
              angle: travel * 2 * math.pi / detentsPerTurn,
              sweep: null,
              value: 0,
              origin: 0,
              tickCount: detentsPerTurn,
              press: press,
              label: label,
              labelStyle: labelStyle,
              textScaler: textScaler,
            ),
          ),
        ),
      final KnobRegion knob => _Settling<double>(
        value: visuals.value,
        isFollowing: isPressed && knob.steps == null,
        duration: const Duration(milliseconds: 90),
        createTween: _doubleTween,
        builder: (context, value) => CustomPaint(
          painter: KnobPainter(
            palette: palette,
            angle: (value - 0.5) * knob.sweepAngle * math.pi / 180,
            sweep: knob.sweepAngle * math.pi / 180,
            value: value,
            origin: knob.originValue,
            tickCount: knob.steps ?? 0,
            press: press,
            label: knob.label,
            labelStyle: labelStyle,
            textScaler: textScaler,
          ),
        ),
      ),
      final SliderRegion slider => _Settling<double>(
        value: visuals.value,
        isFollowing: isPressed && slider.steps == null,
        duration: const Duration(milliseconds: 90),
        createTween: _doubleTween,
        builder: (context, value) => CustomPaint(
          painter: SliderPainter(
            palette: palette,
            axis: slider.axis,
            value: value,
            origin: slider.originValue,
            steps: slider.steps,
            press: press,
            label: slider.label,
            labelStyle: labelStyle,
            textScaler: textScaler,
          ),
        ),
      ),
      RadialMenuRegion(:final items, :final sweepAngle) => CustomPaint(
        painter: RadialMenuHintPainter(
          palette: palette,
          itemCount: items.length,
          sweepAngle: sweepAngle,
          press: press,
        ),
      ),
      // A transparent region is resolved before it is shown, so it never
      // paints.
      TransparentRegion() => const SizedBox.shrink(),
    };
  }
}

Tween<double> _doubleTween(double value) => Tween<double>(begin: value);

Tween<Offset> _offsetTween(Offset value) => Tween<Offset>(begin: value);

/// Follows [value] at once while [isFollowing], and animates to it otherwise.
///
/// With reduced motion it always follows at once.
class _Settling<T extends Object> extends StatelessWidget {
  const _Settling({
    required this.value,
    required this.isFollowing,
    required this.createTween,
    required this.builder,
    this.duration = const Duration(milliseconds: 180),
    this.curve = Curves.easeOutCubic,
  });

  final T value;
  final bool isFollowing;
  final Tween<T> Function(T value) createTween;
  final Widget Function(BuildContext context, T value) builder;
  final Duration duration;
  final Curve curve;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<T>(
    tween: createTween(value)..end = value,
    duration: isFollowing || MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : duration,
    curve: curve,
    builder: (context, value, _) => builder(context, value),
  );
}

/// Remembers where the last fingers were, so their light fades out in place.
class _TouchpadControl extends StatefulWidget {
  const _TouchpadControl({
    required this.fingers,
    required this.edgeScrollAxis,
    required this.builder,
  });

  final Map<int, Offset> fingers;
  final Axis? edgeScrollAxis;
  final Widget Function(List<Offset> fingers, Axis? edgeScrollAxis) builder;

  @override
  State<_TouchpadControl> createState() => _TouchpadControlState();
}

class _TouchpadControlState extends State<_TouchpadControl> {
  List<Offset> _fingers = const [];
  Axis? _edgeScrollAxis;

  @override
  void initState() {
    super.initState();
    _remember();
  }

  @override
  void didUpdateWidget(_TouchpadControl oldWidget) {
    super.didUpdateWidget(oldWidget);
    _remember();
  }

  void _remember() {
    if (widget.fingers.isEmpty) return;
    _fingers = widget.fingers.values.toList(growable: false);
    _edgeScrollAxis = widget.edgeScrollAxis;
  }

  @override
  Widget build(BuildContext context) =>
      widget.builder(_fingers, _edgeScrollAxis);
}

/// The round arrow pad shown around a held pointing stick, which grows out of
/// the finger.
class PointingStickPad extends StatelessWidget {
  /// Creates the pad for the state in [visuals].
  const PointingStickPad({
    super.key,
    required this.visuals,
    required this.regionTheme,
    required this.surface,
  });

  /// The state of the stick's engine.
  final RegionPressVisuals visuals;

  /// The region's resolved theme.
  final KeyboardRegionTheme regionTheme;

  /// The colour of the pad.
  final Color surface;

  @override
  Widget build(BuildContext context) {
    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: reducedMotion ? 1 : 0, end: 1),
      duration: reducedMotion
          ? Duration.zero
          : const Duration(milliseconds: 140),
      curve: Curves.easeOutCubic,
      builder: (context, entrance, child) => Opacity(
        opacity: entrance,
        child: Transform.scale(scale: 0.7 + 0.3 * entrance, child: child),
      ),
      child: _Settling<Offset>(
        value: pushOf(visuals.directions),
        isFollowing: false,
        duration: const Duration(milliseconds: 90),
        createTween: _offsetTween,
        builder: (context, push) => CustomPaint(
          painter: PointingStickPadPainter(
            palette: RegionPalette(regionTheme),
            surface: surface,
            push: push,
            lean: visuals.vector,
          ),
        ),
      ),
    );
  }
}
