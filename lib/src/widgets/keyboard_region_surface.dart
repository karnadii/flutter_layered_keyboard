import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';

import '../gestures/region_direction.dart';
import '../gestures/region_press_owner.dart';
import '../gestures/region_press_session.dart';
import '../layout/key_shape.dart';
import '../layout/region_geometry.dart';
import '../models/key_binding.dart';
import '../models/keyboard_region.dart';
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

class _KeyboardRegionSurfaceState extends State<KeyboardRegionSurface>
    implements RegionPressHost {
  /// A region outside a keyboard still gets an owner, through the same path.
  final RegionPressOwner _localOwner = RegionPressOwner();
  RegionPressOwner? _sharedOwner;
  RegionPressSession? _session;
  OverlayEntry? _stickPadOverlay;
  KeyboardRegionTheme _overlayRegionTheme = const KeyboardRegionTheme();
  Color _overlayTextColor = const Color(0xFF000000);

  RegionPressOwner get _owner => _sharedOwner ?? _localOwner;

  @override
  bool get isAttached => mounted;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sharedOwner = LayeredKeyboardScope.maybeOf(context)?.regionPressOwner;
  }

  @override
  void dispose() {
    _removeStickPadOverlay();
    final session = _session;
    _session = null;
    session?.detach();
    _localOwner.dispose();
    super.dispose();
  }

  void _onSessionFinished(RegionPressSession session) {
    if (!identical(_session, session)) return;
    _session = null;
    _removeStickPadOverlay();
    if (mounted) setState(() {});
  }

  void _handlePointerDown(PointerDownEvent event) {
    final current = _session;
    if (current != null && current.isHeld) {
      _owner.addPointer(event.pointer, current, event.position);
      _syncStickPadOverlay();
      return;
    }

    final scope = LayeredKeyboardScope.maybeOf(context);
    final controller = scope?.controller;
    if (controller == null) return;
    final box = context.findRenderObject();
    final rect = box is RenderBox && box.hasSize
        ? box.localToGlobal(Offset.zero) & box.size
        : Rect.zero;
    _overlayRegionTheme = scope!.theme.effectiveRegion;
    _overlayTextColor = scope.theme.textColor;
    final session = RegionPressSession(
      pointer: event.pointer,
      regionId: widget.regionId,
      region: widget.region,
      controller: controller,
      host: this,
      regionRect: rect,
      scaleFactor: scope.scaleFactor,
      feedback: scope.feedback,
    );
    final bound = _owner.bind(session);
    _session = bound;
    if (!identical(bound, session)) return;
    bound.onFinished = _onSessionFinished;
    bound.start(event.position);
    if (mounted) setState(() {});
    _syncStickPadOverlay();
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

  @override
  void updateVisuals() {
    if (!mounted) return;
    setState(() {});
    _syncStickPadOverlay();
  }

  /// Shows the round arrow pad of a held pointing stick above the keys.
  ///
  /// The pad lives in the app's overlay so it can reach past the region's own
  /// box, and it ignores pointers: the finger keeps driving the stick through
  /// the region below.
  void _syncStickPadOverlay() {
    final session = _session;
    if (widget.region is! PointingStickRegion ||
        session == null ||
        !session.isHeld ||
        !mounted) {
      _removeStickPadOverlay();
      return;
    }
    final overlay = Overlay.maybeOf(context);
    if (overlay == null) return;
    final entry = _stickPadOverlay;
    if (entry == null) {
      _stickPadOverlay = OverlayEntry(builder: _buildStickPad);
      overlay.insert(_stickPadOverlay!);
    } else {
      entry.markNeedsBuild();
    }
  }

  void _removeStickPadOverlay() {
    final entry = _stickPadOverlay;
    _stickPadOverlay = null;
    if (entry == null) return;
    try {
      entry.remove();
    } catch (_) {
      // The overlay is already gone, with nothing left to remove.
    }
  }

  Widget _buildStickPad(BuildContext context) {
    final session = _session;
    if (session == null) return const SizedBox.shrink();
    final visuals = session.visuals;
    final down = visuals.downPosition;
    if (down == null) return const SizedBox.shrink();
    final radius = 42.0 * session.scaleFactor;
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
                  direction: visuals.direction,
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

  /// The custom actions that let a screen reader operate the region.
  Map<CustomSemanticsAction, VoidCallback> _customActions() {
    final controller = LayeredKeyboardScope.maybeOf(context)?.controller;
    if (controller == null) return const {};
    void tap(KeyBinding binding) => controller.tapKey(binding);
    return switch (widget.region) {
      TrackpadRegion() || JoystickRegion() => const {},
      PointingStickRegion() => {
        for (final direction in RegionDirection.values)
          CustomSemanticsAction(label: direction.semanticLabel): () =>
              tap(direction.binding),
      },
      DPadRegion(:final centerAction) => {
        for (final direction in RegionDirection.values)
          CustomSemanticsAction(label: direction.semanticLabel): () =>
              tap(direction.binding),
        if (centerAction != null)
          CustomSemanticsAction(label: centerAction.defaultSemanticLabel): () =>
              tap(KeyBinding(action: centerAction)),
      },
    };
  }

  @override
  Widget build(BuildContext context) {
    final scope = LayeredKeyboardScope.of(context);
    final regionTheme = scope.theme.effectiveRegion;
    final isPressed = _session?.isHeld ?? false;
    final visuals = _session?.visuals ?? const RegionPressVisuals();
    final label =
        widget.region.semanticLabel ?? widget.region.defaultSemanticLabel;
    final actions = _customActions();

    return Semantics(
      container: true,
      label: label,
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
              region: widget.region,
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
    return switch (region) {
      TrackpadRegion() => const SizedBox.expand(),
      JoystickRegion() => TweenAnimationBuilder<Offset>(
        tween: Tween<Offset>(
          begin: Offset.zero,
          end: isPressed ? visuals.vector : Offset.zero,
        ),
        // The knob follows the finger directly and springs back after release.
        // A reduced-motion setting gets the spring without animation.
        duration: isPressed || MediaQuery.disableAnimationsOf(context)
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
          direction: isPressed ? visuals.direction : null,
          isCenterPressed: isPressed && visuals.isCenterPressed,
          hasCenter: centerAction != null,
          centerRadius: centerRadius,
          activeColor: active,
          idleColor: idle,
        ),
      ),
    };
  }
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
    required this.direction,
    required this.isCenterPressed,
    required this.hasCenter,
    required this.centerRadius,
    required this.activeColor,
    required this.idleColor,
  });

  final RegionDirection? direction;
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
      final isActive = arrow == direction;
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
      oldDelegate.direction != direction ||
      oldDelegate.isCenterPressed != isCenterPressed ||
      oldDelegate.hasCenter != hasCenter ||
      oldDelegate.centerRadius != centerRadius ||
      oldDelegate.activeColor != activeColor ||
      oldDelegate.idleColor != idleColor;
}

/// Paints the arrow pad shown around a held pointing stick.
class _StickPadPainter extends CustomPainter {
  const _StickPadPainter({
    required this.direction,
    required this.surfaceColor,
    required this.activeColor,
    required this.idleColor,
  });

  final RegionDirection? direction;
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
        Paint()..color = arrow == direction ? activeColor : idleColor,
      );
    }
  }

  @override
  bool shouldRepaint(_StickPadPainter oldDelegate) =>
      oldDelegate.direction != direction ||
      oldDelegate.surfaceColor != surfaceColor ||
      oldDelegate.activeColor != activeColor ||
      oldDelegate.idleColor != idleColor;
}
