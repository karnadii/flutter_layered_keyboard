import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../gestures/sensor_engines/sensor_engine.dart';
import '../models/keyboard_sensor.dart';
import '../models/sensor_binding.dart';
import '../models/touchpad_options.dart';
import '../theme/keyboard_theme.dart';
import 'sensor_painters.dart';

/// What a sensor looks like: its plate and the control drawn on it.
///
/// It follows [visuals] directly while a finger holds the sensor, and settles
/// back with a short animation after the lift. With reduced motion it settles
/// at once.
class SensorFace extends StatelessWidget {
  /// Creates the face of [sensor].
  const SensorFace({
    super.key,
    required this.sensor,
    required this.binding,
    required this.label,
    required this.visuals,
    required this.isPressed,
    required this.outline,
    required this.theme,
    required this.labelStyle,
    required this.scaleFactor,
    this.iconColor,
    this.isFloating = false,
    this.isKeySized = false,
    this.shadows = const [],
  });

  /// The control to draw.
  final KeyboardSensor sensor;

  /// What the sensor does now, or null when no layer says.
  final SensorBinding? binding;

  /// The short text on the control, or null for none.
  final String? label;

  /// The state of the sensor's engine.
  final SensorPressVisuals visuals;

  /// Whether a finger holds the sensor.
  final bool isPressed;

  /// The edge of the sensor.
  final SensorOutline outline;

  /// The sensor's resolved theme.
  final KeyboardSensorTheme theme;

  /// The style of a control's label, without a colour or size.
  final TextStyle labelStyle;

  /// The keyboard's scale.
  final double scaleFactor;

  /// The colour of an icon that stands on the plate like on a key, or null for
  /// the colour of resting marks.
  final Color? iconColor;

  /// Whether the sensor sits between keys that are cut around it.
  final bool isFloating;

  /// Whether the sensor takes the place of a key.
  final bool isKeySized;

  /// The shadows below the plate of a sensor that stands among keys.
  final List<BoxShadow> shadows;

  @override
  Widget build(BuildContext context) {
    final palette = SensorPalette(theme);
    return _Settling<double>(
      value: isPressed ? 1 : 0,
      isFollowing: false,
      duration: Duration(milliseconds: isPressed ? 90 : 240),
      createTween: _doubleTween,
      builder: (context, press) => CustomPaint(
        // A round button between keys stands on the keyboard itself.
        painter:
            isFloating &&
                (sensor is PointingStickSensor || sensor is RadialMenuSensor)
            ? null
            : SensorPlatePainter(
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

  /// What the layer's binding shows, or else the sensor.
  static ({IconData? icon, String? label}) _radialMenuGlyphOf(
    RadialMenuSensor sensor,
    SensorBinding? binding,
  ) => switch (binding) {
    RadialMenuBinding(:final icon, :final label)
        when icon != null || label != null =>
      (icon: icon, label: label),
    _ => (icon: sensor.icon, label: sensor.label),
  };

  TouchpadMotion? get _touchpadMotion => switch (binding) {
    TouchpadBinding(:final motion) => motion,
    _ => null,
  };

  Widget _buildControl(
    BuildContext context,
    SensorPalette palette,
    double press,
  ) {
    final textScaler = MediaQuery.textScalerOf(context);
    final isMultiTouch = _touchpadMotion == TouchpadMotion.multiTouch;
    return switch (sensor) {
      TouchpadSensor(:final clickpadZone, :final edgeScrolling) =>
        _TouchpadControl(
          fingers: visuals.fingers,
          edgeScrollAxis: visuals.edgeScrollAxis,
          builder: (fingers, edgeScrollAxis) => CustomPaint(
            painter: TouchpadPainter(
              outline: outline,
              palette: palette,
              // The other side has its own zones for multi-touch.
              clickpadZone: isMultiTouch ? null : clickpadZone,
              edgeScrolling: isMultiTouch ? null : edgeScrolling,
              isScrolling: _touchpadMotion == TouchpadMotion.scroll,
              fingers: fingers,
              edgeScrollAxis: edgeScrollAxis,
              press: press,
              scaleFactor: scaleFactor,
            ),
          ),
        ),
      JoystickSensor(:final isSelfCentering) => _Settling<Offset>(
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
      PointingStickSensor() => _Settling<Offset>(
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
      DPadSensor(:final directions, :final pressKeyId, :final centerRadius) =>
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
                hasCenter: pressKeyId != null,
                centerRadius: centerRadius,
                centerPress: centerPress,
              ),
            ),
          ),
        ),
      TriggerSensor(
        :final axis,
        :final isSelfCentering,
        :final pressThreshold,
        :final pressKeyId,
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
                threshold: pressKeyId == null ? null : pressThreshold,
                thresholdPress: thresholdPress,
                press: press,
                label: label,
                labelStyle: labelStyle,
                textScaler: textScaler,
              ),
            ),
          ),
        ),
      WheelSensor(:final axis, :final detentPixels) => _Settling<double>(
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
      RotaryEncoderSensor(:final detentsPerTurn) => _Settling<double>(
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
      final KnobSensor knob => _Settling<double>(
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
            label: label,
            labelStyle: labelStyle,
            textScaler: textScaler,
          ),
        ),
      ),
      final SliderSensor slider => _Settling<double>(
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
            label: label,
            labelStyle: labelStyle,
            textScaler: textScaler,
          ),
        ),
      ),
      final RadialMenuSensor sensor => CustomPaint(
        painter: RadialMenuButtonPainter(
          palette: palette,
          style: isFloating
              ? RadialMenuButtonStyle.round
              : isKeySized
              ? RadialMenuButtonStyle.key
              : RadialMenuButtonStyle.fan,
          glyph: _radialMenuGlyphOf(sensor, binding),
          iconColor: iconColor ?? palette.mark,
          labelStyle: labelStyle,
          textScaler: textScaler,
          textDirection: Directionality.maybeOf(context) ?? TextDirection.ltr,
          scaleFactor: scaleFactor,
          itemCount: switch (binding) {
            RadialMenuBinding(:final items) => items.length,
            _ => 0,
          },
          sweepAngle: sensor.sweepAngle * math.pi / 180,
          press: press,
        ),
      ),
      // A custom sensor's own face is built by its surface, which has its
      // engine; this is only the fallback for one without.
      CustomSensor() => const SizedBox.shrink(),
      UnlistedKeyboardSensor() => throw StateError('Never made.'),
      UnlistedValueSensor() => throw StateError('Never made.'),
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
    required this.sensorTheme,
    required this.surface,
  });

  /// The state of the stick's engine.
  final SensorPressVisuals visuals;

  /// The sensor's resolved theme.
  final KeyboardSensorTheme sensorTheme;

  /// The colour of the pad.
  final Color surface;

  @override
  Widget build(BuildContext context) {
    final hasReducedMotion = MediaQuery.disableAnimationsOf(context);
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: hasReducedMotion ? 1 : 0, end: 1),
      duration: hasReducedMotion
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
            palette: SensorPalette(sensorTheme),
            surface: surface,
            push: push,
            lean: visuals.vector,
          ),
        ),
      ),
    );
  }
}
