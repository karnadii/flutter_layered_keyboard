import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';

import '../gestures/region_direction.dart';
import '../gestures/region_engines/region_engine.dart';
import '../gestures/region_engines/region_engine_host.dart';
import '../gestures/region_engines/touchpad_engine.dart';
import '../gestures/region_press_owner.dart';
import '../gestures/region_press_session.dart';
import '../layout/key_shape.dart';
import '../layout/region_geometry.dart';
import '../models/key_binding.dart';
import '../models/keyboard_region.dart';
import '../popup/popup_host_space.dart';
import '../popup/popup_types.dart';
import '../popup/radial_menu.dart';
import '../popup/radial_menu_geometry.dart';
import '../theme/keyboard_theme.dart';
import 'layered_keyboard_scope.dart';

/// One bound region of a keyboard: its surface, touch handling and semantics.
///
/// The touch sequence itself lives in a [RegionPressSession] owned by the
/// keyboard's [RegionPressOwner], so it survives this widget. The widget only
/// reports pointers and draws the pressed state.
///
/// A region takes no focus. It is skipped by D-pad traversal, because the
/// keyboard's own D-pad focus already moves between its keys, and a stick or a
/// pad is a second way to send the same arrows; it never takes focus from the
/// text field either. Screen readers operate it through custom semantics
/// actions instead.
@internal
class KeyboardRegionSurface extends StatefulWidget {
  /// Creates the surface of [region] at [geometry].
  const KeyboardRegionSurface({
    super.key,
    required this.regionId,
    required this.region,
    required this.geometry,
  });

  /// The id the region is bound by.
  final String regionId;

  /// What the region does.
  final KeyboardRegion region;

  /// Where the region sits in the keyboard body.
  final RegionGeometry geometry;

  @override
  State<KeyboardRegionSurface> createState() => _KeyboardRegionSurfaceState();
}

class _KeyboardRegionSurfaceState extends State<KeyboardRegionSurface> {
  /// A region outside a keyboard still gets an owner, through the same path.
  final RegionPressOwner _localOwner = RegionPressOwner();
  RegionPressOwner? _sharedOwner;
  RegionPressSession? _session;
  RegionEngineSlot? _slot;
  RegionEngine? _attachedEngine;
  OverlayEntry? _gestureOverlay;
  KeyboardRegionTheme _overlayRegionTheme = const KeyboardRegionTheme();
  KeyboardPopupTheme _overlayPopupTheme = const KeyboardPopupTheme();
  Color _overlayTextColor = const Color(0xFF000000);

  RegionPressOwner get _owner => _sharedOwner ?? _localOwner;

  /// The binding actually driving this region, which a kept touch may have
  /// taken from an earlier layer.
  KeyboardRegion get _activeRegion => _slot?.engine?.region ?? widget.region;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final scope = LayeredKeyboardScope.maybeOf(context);
    _sharedOwner = scope?.regionPressOwner;
    final slot = scope?.controller.regionEngines.slotFor(widget.regionId);
    if (identical(slot, _slot)) return;
    _slot?.removeListener(_handleSlotChanged);
    _slot = slot;
    _slot?.addListener(_handleSlotChanged);
    _syncAttachment();
  }

  @override
  void dispose() {
    _removeGestureOverlay();
    _session = null;
    // The listener goes first: detaching notifies the slot, and ancestors are
    // no longer safe to look up from dispose.
    _slot?.removeListener(_handleSlotChanged);
    _slot = null;
    _attachedEngine?.detach();
    _attachedEngine = null;
    _localOwner.dispose();
    super.dispose();
  }

  /// The engine changed or drew something new.
  void _handleSlotChanged() {
    _syncAttachment();
    _syncGestureOverlay();
    if (mounted) setState(() {});
  }

  /// Keeps the surface's presence known to the engine.
  ///
  /// Going away does not end the sequence: the engine keeps its contacts and
  /// binding for a later surface, as a kept touch across layers requires.
  void _syncAttachment() {
    final engine = _slot?.engine;
    if (identical(engine, _attachedEngine)) return;
    _attachedEngine?.detach();
    _attachedEngine = engine;
    engine?.attach();
  }

  void _onSessionFinished(RegionPressSession session) {
    if (!identical(_session, session)) return;
    _session = null;
    _removeGestureOverlay();
    if (mounted) setState(() {});
  }

  void _handlePointerDown(PointerDownEvent event) {
    final current = _session;
    if (current != null && current.isHeld) {
      _owner.addPointer(event.pointer, current, event);
      _syncGestureOverlay();
      return;
    }

    final scope = LayeredKeyboardScope.maybeOf(context);
    final controller = scope?.controller;
    if (controller == null) return;
    final box = context.findRenderObject();
    final rect = box is RenderBox && box.hasSize
        ? box.localToGlobal(Offset.zero) & box.size
        : Rect.zero;
    final host = resolvePopupHost(context);
    _overlayRegionTheme = scope!.theme.effectiveRegion;
    _overlayPopupTheme = scope.theme.effectivePopup;
    _overlayTextColor = scope.theme.textColor;
    final session = RegionPressSession(
      pointer: event.pointer,
      regionId: widget.regionId,
      controller: controller,
      regionRect: rect,
      hostRect: host.origin & host.size,
      hostTopInset: host.origin.dy + host.topInset,
      scaleFactor: scope.scaleFactor,
      longPressDuration: scope.longPressDuration,
      feedback: scope.feedback,
    );
    final bound = _owner.bind(session);
    _session = bound;
    if (!identical(bound, session)) return;
    bound.onFinished = _onSessionFinished;
    bound.start(event);
    if (mounted) setState(() {});
    _syncGestureOverlay();
  }

  void _handlePointerMove(PointerMoveEvent event) {
    if (_sharedOwner == null) _localOwner.handlePointerMove(event);
  }

  void _handlePointerUp(PointerUpEvent event) {
    if (_sharedOwner == null) _localOwner.handlePointerUp(event);
  }

  void _handlePointerCancel(PointerCancelEvent event) {
    if (_sharedOwner == null) _localOwner.handlePointerCancel(event);
  }

  /// Shows what the held region draws above the keys: the round arrow pad of
  /// a pointing stick, or the arc of an open radial menu.
  ///
  /// It lives in the app's overlay so it can reach past the region's own box,
  /// and it ignores pointers: the finger keeps driving the region below.
  void _syncGestureOverlay() {
    final engine = _slot?.engine;
    final showsMenu =
        engine != null && engine.hasContacts && engine.visuals.isRadialMenuOpen;
    final boundRegion = engine?.region;
    final showsStickPad =
        engine != null &&
        engine.hasContacts &&
        boundRegion is PointingStickRegion &&
        boundRegion.output is ArrowsPointingStickOutput;
    if ((!showsMenu && !showsStickPad) || !mounted) {
      _removeGestureOverlay();
      return;
    }
    final overlay = Overlay.maybeOf(context);
    if (overlay == null) return;
    final entry = _gestureOverlay;
    if (entry == null) {
      _gestureOverlay = OverlayEntry(builder: _buildGestureOverlay);
      overlay.insert(_gestureOverlay!);
    } else {
      entry.markNeedsBuild();
    }
  }

  void _removeGestureOverlay() {
    final entry = _gestureOverlay;
    _gestureOverlay = null;
    if (entry == null) return;
    try {
      entry.remove();
    } catch (_) {
      // The overlay is already gone, with nothing left to remove.
    }
  }

  Widget _buildGestureOverlay(BuildContext context) {
    final engine = _slot?.engine;
    if (engine == null) return const SizedBox.shrink();
    if (engine.region is RadialMenuRegion) {
      return _buildRadialMenu(context, engine);
    }
    return _buildStickPad(engine);
  }

  Widget _buildStickPad(RegionEngine engine) {
    final visuals = engine.visuals;
    final down = visuals.downPosition;
    if (down == null) return const SizedBox.shrink();
    final radius = 42.0 * engine.environment.scaleFactor;
    return IgnorePointer(
      child: ExcludeSemantics(
        child: Stack(
          children: [
            Positioned(
              left: down.dx - radius,
              top: down.dy - radius,
              width: radius * 2,
              height: radius * 2,
              child: CustomPaint(
                key: const ValueKey('pointing-stick-overlay'),
                painter: _StickPadPainter(
                  directions: visuals.directions,
                  surfaceColor: _overlayRegionTheme.backgroundColor,
                  activeColor:
                      _overlayRegionTheme.pressedColor ?? _overlayTextColor,
                  idleColor: _overlayTextColor.withValues(alpha: 0.55),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRadialMenu(BuildContext context, RegionEngine engine) {
    final visuals = engine.visuals;
    final down = visuals.downPosition;
    final region = engine.region;
    if (!visuals.isRadialMenuOpen ||
        down == null ||
        region is! RadialMenuRegion) {
      return const SizedBox.shrink();
    }
    final environment = engine.environment;
    final scale = environment.scaleFactor;
    final hostRect = environment.hostRect;
    final geometry = RadialMenuGeometry(
      downPosition: down,
      hostRect: hostRect,
      topInset: environment.hostTopInset,
      itemCount: region.items.length,
      sweepAngle: region.sweepAngle,
      radius: region.radius * scale,
      itemSize: RadialMenuGeometry.itemSizeFor(scale),
    );
    return IgnorePointer(
      child: ExcludeSemantics(
        child: RadialMenuPopup(
          key: LayeredKeyboardWidgetKeys.radialMenu,
          geometry: geometry,
          items: region.items,
          highlightedIndex: visuals.highlightedRadialItem,
          regionTheme: _overlayRegionTheme,
          popupTheme: _overlayPopupTheme,
          textColor: _overlayTextColor,
          scaleFactor: scale,
          origin: hostRect.topLeft,
        ),
      ),
    );
  }

  /// The custom actions that let a screen reader operate the region.
  Map<CustomSemanticsAction, VoidCallback> _customActions() {
    final controller = LayeredKeyboardScope.maybeOf(context)?.controller;
    if (controller == null) return const {};
    final engine = _slot?.engine;
    void tap(KeyBinding binding) => controller.tapKey(binding);
    void clickTouchpad({bool isRight = false}) {
      final touchpad = engine;
      if (touchpad is TouchpadEngine) touchpad.click(isRight: isRight);
    }

    Map<CustomSemanticsAction, VoidCallback> steps() => {
      const CustomSemanticsAction(label: 'Increase'): () => engine?.increase(),
      const CustomSemanticsAction(label: 'Decrease'): () => engine?.decrease(),
    };
    return switch (_activeRegion) {
      TouchpadRegion(mode: MouseTouchpadMode()) => {
        const CustomSemanticsAction(label: 'Click'): () => clickTouchpad(),
        const CustomSemanticsAction(label: 'Right click'): () =>
            clickTouchpad(isRight: true),
      },
      TouchpadRegion() || TransparentRegion() => const {},
      JoystickRegion(:final isSelfCentering) when isSelfCentering => const {},
      JoystickRegion() => steps(),
      TriggerRegion() || WheelRegion() => steps(),
      PointingStickRegion(:final output)
          when output is ArrowsPointingStickOutput =>
        {
          for (final direction in RegionDirection.values)
            CustomSemanticsAction(label: direction.semanticLabel): () =>
                tap(direction.binding),
        },
      PointingStickRegion() => const {},
      DPadRegion(:final centerAction) => {
        for (final direction in RegionDirection.values)
          CustomSemanticsAction(label: direction.semanticLabel): () =>
              tap(direction.binding),
        if (centerAction != null)
          CustomSemanticsAction(label: centerAction.defaultSemanticLabel): () =>
              tap(KeyBinding(action: centerAction)),
      },
      RadialMenuRegion(:final items) => {
        for (final item in items)
          CustomSemanticsAction(label: item.effectiveSemanticLabel): () => tap(
            KeyBinding(
              action: item.action,
              label: item.label,
              icon: item.icon,
              semanticLabel: item.semanticLabel,
            ),
          ),
      },
    };
  }

  /// What a screen reader announces for a region that has a value.
  String? _semanticsValue(KeyboardRegion region, RegionPressVisuals visuals) =>
      switch (region) {
        TriggerRegion() => '${(visuals.value * 100).round()}%',
        WheelRegion() => '${visuals.detentFraction.toStringAsFixed(2)} detents',
        JoystickRegion(:final isSelfCentering) when !isSelfCentering =>
          '${visuals.vector.dx.toStringAsFixed(2)}, '
              '${visuals.vector.dy.toStringAsFixed(2)}',
        _ => null,
      };

  @override
  Widget build(BuildContext context) {
    final scope = LayeredKeyboardScope.of(context);
    final regionTheme = scope.theme.effectiveRegion;
    final engine = _slot?.engine;
    final region = _activeRegion;
    final isPressed = engine?.hasContacts ?? false;
    final visuals = engine?.visuals ?? const RegionPressVisuals();
    final label = region.semanticLabel ?? region.defaultSemanticLabel;
    final actions = _customActions();
    final value = _semanticsValue(region, visuals);

    return Semantics(
      container: true,
      label: label,
      value: value,
      customSemanticsActions: actions.isEmpty ? null : actions,
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: _handlePointerDown,
        onPointerMove: _handlePointerMove,
        onPointerUp: _handlePointerUp,
        onPointerCancel: _handlePointerCancel,
        child: RawGestureDetector(
          behavior: HitTestBehavior.opaque,
          // A region owns every drag that starts on it. The eager recognizer
          // wins the arena at pointer-down, so a scroll strip or the pinned
          // grid above it never turns the drag into a scroll.
          gestures: {
            EagerGestureRecognizer:
                GestureRecognizerFactoryWithHandlers<EagerGestureRecognizer>(
                  () => EagerGestureRecognizer(),
                  (EagerGestureRecognizer instance) {},
                ),
          },
          child: CustomPaint(
            painter: _RegionSurfacePainter(
              shape: widget.geometry.shape,
              borderRadius:
                  regionTheme.borderRadius ??
                  const BorderRadius.all(Radius.zero),
              textDirection:
                  Directionality.maybeOf(context) ?? TextDirection.ltr,
              color: isPressed
                  ? regionTheme.pressedColor ?? regionTheme.backgroundColor
                  : regionTheme.backgroundColor,
              border: regionTheme.border,
            ),
            child: _RegionContent(
              region: region,
              visuals: visuals,
              isPressed: isPressed,
              regionTheme: regionTheme,
              textColor: scope.theme.textColor,
            ),
          ),
        ),
      ),
    );
  }
}

/// The kind-specific drawing inside a region's surface.
class _RegionContent extends StatelessWidget {
  const _RegionContent({
    required this.region,
    required this.visuals,
    required this.isPressed,
    required this.regionTheme,
    required this.textColor,
  });

  final KeyboardRegion region;
  final RegionPressVisuals visuals;
  final bool isPressed;
  final KeyboardRegionTheme regionTheme;
  final Color textColor;

  @override
  Widget build(BuildContext context) {
    final active = regionTheme.pressedColor ?? textColor;
    final idle = regionTheme.border?.color ?? textColor.withValues(alpha: 0.55);
    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    return switch (region) {
      TouchpadRegion() => CustomPaint(
        painter: _TouchpadPainter(
          color: isPressed ? active : idle,
          fraction: reducedMotion ? 0 : visuals.detentFraction,
        ),
      ),
      JoystickRegion(:final isSelfCentering) => TweenAnimationBuilder<Offset>(
        tween: Tween<Offset>(
          begin: Offset.zero,
          end: isPressed || !isSelfCentering ? visuals.vector : Offset.zero,
        ),
        // The knob follows the finger directly and springs back after release.
        // A reduced-motion setting gets the spring without animation, and a
        // stick that does not self-centre keeps its held value.
        duration: isPressed || !isSelfCentering || reducedMotion
            ? Duration.zero
            : const Duration(milliseconds: 160),
        curve: Curves.easeOutCubic,
        builder: (context, vector, _) => CustomPaint(
          painter: _JoystickPainter(
            vector: vector,
            baseColor: idle,
            knobColor: active,
          ),
        ),
      ),
      PointingStickRegion() => CustomPaint(
        painter: _StickNubPainter(color: isPressed ? active : idle),
      ),
      DPadRegion(:final centerAction, :final centerRadius) => CustomPaint(
        painter: _DPadPainter(
          directions: isPressed ? visuals.directions : const {},
          isCenterPressed: isPressed && visuals.isCenterPressed,
          hasCenter: centerAction != null,
          centerRadius: centerRadius,
          activeColor: active,
          idleColor: idle,
        ),
      ),
      TriggerRegion(:final axis, :final isSelfCentering) =>
        TweenAnimationBuilder<double>(
          tween: Tween<double>(
            begin: 0,
            end: isPressed || !isSelfCentering ? visuals.value : 0,
          ),
          duration: isPressed || !isSelfCentering || reducedMotion
              ? Duration.zero
              : const Duration(milliseconds: 120),
          builder: (context, value, _) => CustomPaint(
            painter: _TriggerPainter(
              value: value,
              axis: axis,
              trackColor: idle,
              fillColor: active,
            ),
          ),
        ),
      WheelRegion(:final axis) => CustomPaint(
        painter: _WheelPainter(
          fraction: reducedMotion ? 0 : visuals.detentFraction,
          axis: axis,
          color: isPressed ? active : idle,
        ),
      ),
      RadialMenuRegion() => CustomPaint(
        painter: _RadialMenuHintPainter(color: isPressed ? active : idle),
      ),
      // A transparent region is resolved before it is shown, so it never
      // paints.
      TransparentRegion() => const SizedBox.shrink(),
    };
  }
}

/// Paints a touchpad's outline, its click line and a scroll ridge.
class _TouchpadPainter extends CustomPainter {
  const _TouchpadPainter({required this.color, required this.fraction});

  final Color color;
  final double fraction;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(
      math.max(1, math.min(size.width, size.height) * 0.1),
    );
    if (rect.isEmpty) return;
    final outline = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1, math.min(rect.width, rect.height) * 0.04);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        rect,
        Radius.circular(math.min(rect.width, rect.height) * 0.12),
      ),
      outline,
    );
    // The click line, where a clickpad presses.
    final clickY = rect.bottom - rect.height * 0.08;
    canvas.drawLine(
      Offset(rect.left + rect.width * 0.3, clickY),
      Offset(rect.right - rect.width * 0.3, clickY),
      Paint()
        ..color = color
        ..strokeWidth = math.max(1, rect.height * 0.02)
        ..strokeCap = StrokeCap.round,
    );
    // A ridge that follows the scroll fraction, as the wheel's ridges do.
    final ridgeY = rect.center.dy + fraction * rect.height * 0.2;
    canvas.drawLine(
      Offset(rect.left + rect.width * 0.38, ridgeY),
      Offset(rect.right - rect.width * 0.38, ridgeY),
      Paint()
        ..color = color.withValues(alpha: 0.5)
        ..strokeWidth = math.max(1, rect.height * 0.015)
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_TouchpadPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.fraction != fraction;
}

/// Paints a region's surface and outline through its shape.
class _RegionSurfacePainter extends CustomPainter {
  const _RegionSurfacePainter({
    required this.shape,
    required this.borderRadius,
    required this.textDirection,
    required this.color,
    required this.border,
  });

  final KeyShape? shape;
  final BorderRadiusGeometry borderRadius;
  final TextDirection textDirection;
  final Color? color;
  final BorderSide? border;

  Path _path(Size size) {
    final rect = Offset.zero & size;
    final shape = this.shape;
    if (shape == null || shape is RectangleKeyShape) {
      return Path()
        ..addRRect(borderRadius.resolve(textDirection).toRRect(rect));
    }
    return shape.pathFor(rect);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final path = _path(size);
    final color = this.color;
    if (color != null) {
      canvas.drawPath(path, Paint()..color = color);
    }
    final border = this.border;
    if (border != null &&
        border.style != BorderStyle.none &&
        border.width > 0) {
      canvas.drawPath(
        path,
        Paint()
          ..color = border.color
          ..style = PaintingStyle.stroke
          ..strokeWidth = border.width,
      );
    }
  }

  @override
  bool shouldRepaint(_RegionSurfacePainter oldDelegate) =>
      oldDelegate.shape != shape ||
      oldDelegate.borderRadius != borderRadius ||
      oldDelegate.textDirection != textDirection ||
      oldDelegate.color != color ||
      oldDelegate.border != border;
}

/// Paints a joystick's base circle and its knob at [vector].
class _JoystickPainter extends CustomPainter {
  const _JoystickPainter({
    required this.vector,
    required this.baseColor,
    required this.knobColor,
  });

  final Offset vector;
  final Color baseColor;
  final Color knobColor;

  @override
  void paint(Canvas canvas, Size size) {
    final centre = size.center(Offset.zero);
    final radius = math.min(size.width, size.height) / 2;
    if (radius <= 0) return;
    canvas.drawCircle(
      centre,
      radius * 0.8,
      Paint()
        ..color = baseColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1, radius * 0.05),
    );
    // The knob's centre travels short of the base circle by its own radius,
    // so the knob stays inside the circle at full tilt.
    canvas.drawCircle(
      centre + vector * radius * 0.6,
      radius * 0.2,
      Paint()..color = knobColor,
    );
  }

  @override
  bool shouldRepaint(_JoystickPainter oldDelegate) =>
      oldDelegate.vector != vector ||
      oldDelegate.baseColor != baseColor ||
      oldDelegate.knobColor != knobColor;
}

/// Paints the resting nub of a pointing stick.
class _StickNubPainter extends CustomPainter {
  const _StickNubPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final centre = size.center(Offset.zero);
    final radius = math.min(size.width, size.height) / 2;
    if (radius <= 0) return;
    canvas.drawCircle(centre, radius * 0.32, Paint()..color = color);
    canvas.drawCircle(
      centre,
      radius * 0.16,
      Paint()..color = color.withValues(alpha: 0.45),
    );
  }

  @override
  bool shouldRepaint(_StickNubPainter oldDelegate) =>
      oldDelegate.color != color;
}

/// Paints the four arrows and the centre button of a D-pad.
class _DPadPainter extends CustomPainter {
  const _DPadPainter({
    required this.directions,
    required this.isCenterPressed,
    required this.hasCenter,
    required this.centerRadius,
    required this.activeColor,
    required this.idleColor,
  });

  final Set<RegionDirection> directions;
  final bool isCenterPressed;
  final bool hasCenter;
  final double centerRadius;
  final Color activeColor;
  final Color idleColor;

  @override
  void paint(Canvas canvas, Size size) {
    final centre = size.center(Offset.zero);
    final radius = math.min(size.width, size.height) / 2;
    if (radius <= 0) return;

    if (hasCenter) {
      final centreCircle = radius * centerRadius;
      canvas.drawCircle(
        centre,
        centreCircle,
        Paint()
          ..color = isCenterPressed ? activeColor : idleColor
          ..style = isCenterPressed ? PaintingStyle.fill : PaintingStyle.stroke
          ..strokeWidth = math.max(1, radius * 0.04),
      );
    }

    for (final arrow in RegionDirection.values) {
      final isActive = directions.contains(arrow);
      _paintArrow(
        canvas,
        centre,
        radius,
        arrow,
        isActive ? activeColor : idleColor,
      );
    }
  }

  void _paintArrow(
    Canvas canvas,
    Offset centre,
    double radius,
    RegionDirection arrow,
    Color color,
  ) {
    final axis = switch (arrow) {
      RegionDirection.up => const Offset(0, -1),
      RegionDirection.down => const Offset(0, 1),
      RegionDirection.left => const Offset(-1, 0),
      RegionDirection.right => const Offset(1, 0),
    };
    final side = Offset(-axis.dy, axis.dx);
    final tip = centre + axis * radius * 0.82;
    final back = centre + axis * radius * 0.42;
    final path = Path()
      ..moveTo(tip.dx, tip.dy)
      ..lineTo(
        (back + side * radius * 0.18).dx,
        (back + side * radius * 0.18).dy,
      )
      ..lineTo(
        (back - side * radius * 0.18).dx,
        (back - side * radius * 0.18).dy,
      )
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_DPadPainter oldDelegate) =>
      !setEquals(oldDelegate.directions, directions) ||
      oldDelegate.isCenterPressed != isCenterPressed ||
      oldDelegate.hasCenter != hasCenter ||
      oldDelegate.centerRadius != centerRadius ||
      oldDelegate.activeColor != activeColor ||
      oldDelegate.idleColor != idleColor;
}

/// Paints a trigger's track and its fill level.
class _TriggerPainter extends CustomPainter {
  const _TriggerPainter({
    required this.value,
    required this.axis,
    required this.trackColor,
    required this.fillColor,
  });

  final double value;
  final Axis axis;
  final Color trackColor;
  final Color fillColor;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(
      math.max(1, math.min(size.width, size.height) * 0.12),
    );
    if (rect.isEmpty) return;
    final radius = Radius.circular(math.min(rect.width, rect.height) * 0.25);
    final track = RRect.fromRectAndRadius(rect, radius);
    canvas.drawRRect(
      track,
      Paint()
        ..color = trackColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1, math.min(rect.width, rect.height) * 0.08),
    );
    final fraction = value.clamp(0.0, 1.0);
    final fill = switch (axis) {
      Axis.vertical => Rect.fromLTRB(
        rect.left,
        rect.bottom - rect.height * fraction,
        rect.right,
        rect.bottom,
      ),
      Axis.horizontal => Rect.fromLTRB(
        rect.left,
        rect.top,
        rect.left + rect.width * fraction,
        rect.bottom,
      ),
    };
    if (fill.isEmpty) return;
    canvas
      ..save()
      ..clipRRect(track)
      ..drawRect(fill, Paint()..color = fillColor)
      ..restore();
  }

  @override
  bool shouldRepaint(_TriggerPainter oldDelegate) =>
      oldDelegate.value != value ||
      oldDelegate.axis != axis ||
      oldDelegate.trackColor != trackColor ||
      oldDelegate.fillColor != fillColor;
}

/// Paints a wheel's ridges, moved by the fraction of a detent.
class _WheelPainter extends CustomPainter {
  const _WheelPainter({
    required this.fraction,
    required this.axis,
    required this.color,
  });

  final double fraction;
  final Axis axis;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const ridgeCount = 5;
    final spacing = switch (axis) {
      Axis.vertical => size.height / ridgeCount,
      Axis.horizontal => size.width / ridgeCount,
    };
    if (spacing <= 0) return;
    final paint = Paint()
      ..color = color
      ..strokeWidth = math.max(1, spacing * 0.12)
      ..strokeCap = StrokeCap.round;
    final shift = fraction * spacing;
    for (var i = -1; i <= ridgeCount; i++) {
      final at = i * spacing + shift;
      final start = switch (axis) {
        Axis.vertical => Offset(size.width * 0.2, at),
        Axis.horizontal => Offset(at, size.height * 0.2),
      };
      final end = switch (axis) {
        Axis.vertical => Offset(size.width * 0.8, at),
        Axis.horizontal => Offset(at, size.height * 0.8),
      };
      canvas.drawLine(start, end, paint);
    }
  }

  @override
  bool shouldRepaint(_WheelPainter oldDelegate) =>
      oldDelegate.fraction != fraction ||
      oldDelegate.axis != axis ||
      oldDelegate.color != color;
}

/// Paints the resting hint of a radial menu: an arc with three dots.
class _RadialMenuHintPainter extends CustomPainter {
  const _RadialMenuHintPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final centre = Offset(size.width / 2, size.height * 0.62);
    final radius = math.min(size.width, size.height) * 0.22;
    if (radius <= 0) return;
    canvas.drawArc(
      Rect.fromCircle(center: centre, radius: radius),
      math.pi,
      math.pi,
      false,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1, radius * 0.08),
    );
    final dot = Paint()..color = color;
    for (var i = 0; i < 3; i++) {
      final angle = math.pi + (i + 1) * math.pi / 4;
      canvas.drawCircle(
        centre + Offset(math.cos(angle), math.sin(angle)) * radius,
        math.max(1, radius * 0.12),
        dot,
      );
    }
  }

  @override
  bool shouldRepaint(_RadialMenuHintPainter oldDelegate) =>
      oldDelegate.color != color;
}

/// Paints the arrow pad shown around a held pointing stick.
class _StickPadPainter extends CustomPainter {
  const _StickPadPainter({
    required this.directions,
    required this.surfaceColor,
    required this.activeColor,
    required this.idleColor,
  });

  final Set<RegionDirection> directions;
  final Color? surfaceColor;
  final Color activeColor;
  final Color idleColor;

  @override
  void paint(Canvas canvas, Size size) {
    final centre = size.center(Offset.zero);
    final radius = math.min(size.width, size.height) / 2;
    if (radius <= 0) return;
    canvas.drawCircle(
      centre,
      radius,
      Paint()
        ..color = (surfaceColor ?? const Color(0xFF000000)).withValues(
          alpha: 0.85,
        ),
    );
    canvas.drawCircle(
      centre,
      radius,
      Paint()
        ..color = idleColor.withValues(alpha: 0.4)
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1, radius * 0.03),
    );
    for (final arrow in RegionDirection.values) {
      final axis = switch (arrow) {
        RegionDirection.up => const Offset(0, -1),
        RegionDirection.down => const Offset(0, 1),
        RegionDirection.left => const Offset(-1, 0),
        RegionDirection.right => const Offset(1, 0),
      };
      final side = Offset(-axis.dy, axis.dx);
      final tip = centre + axis * radius * 0.68;
      final back = centre + axis * radius * 0.38;
      final path = Path()
        ..moveTo(tip.dx, tip.dy)
        ..lineTo(
          (back + side * radius * 0.16).dx,
          (back + side * radius * 0.16).dy,
        )
        ..lineTo(
          (back - side * radius * 0.16).dx,
          (back - side * radius * 0.16).dy,
        )
        ..close();
      canvas.drawPath(
        path,
        Paint()..color = directions.contains(arrow) ? activeColor : idleColor,
      );
    }
  }

  @override
  bool shouldRepaint(_StickPadPainter oldDelegate) =>
      !setEquals(oldDelegate.directions, directions) ||
      oldDelegate.surfaceColor != surfaceColor ||
      oldDelegate.activeColor != activeColor ||
      oldDelegate.idleColor != idleColor;
}
