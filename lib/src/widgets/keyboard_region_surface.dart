import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

import '../gestures/region_press_owner.dart';
import '../gestures/region_press_session.dart';
import '../layout/key_shape.dart';
import '../layout/region_geometry.dart';
import '../models/keyboard_region.dart';
import 'layered_keyboard_scope.dart';

/// One bound region of a keyboard: its surface, touch handling and semantics.
///
/// The touch sequence itself lives in a [RegionPressSession] owned by the
/// keyboard's [RegionPressOwner], so it survives this widget. The widget only
/// reports pointers and draws the pressed state.
///
/// A region takes no focus. It is skipped by D-pad traversal, because a
/// trackpad or joystick cannot be operated by a D-pad, and it never takes focus
/// from the text field.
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
    final session = _session;
    _session = null;
    session?.detach();
    _localOwner.dispose();
    super.dispose();
  }

  void _onSessionFinished(RegionPressSession session) {
    if (!identical(_session, session)) return;
    _session = null;
    if (mounted) setState(() {});
  }

  void _handlePointerDown(PointerDownEvent event) {
    final current = _session;
    if (current != null && current.isHeld) {
      _owner.addPointer(event.pointer, current, event.position);
      return;
    }

    final controller = LayeredKeyboardScope.maybeOf(context)?.controller;
    if (controller == null) return;
    final session = RegionPressSession(
      pointer: event.pointer,
      regionId: widget.regionId,
      region: widget.region,
      controller: controller,
      host: this,
    );
    final bound = _owner.bind(session);
    _session = bound;
    if (!identical(bound, session)) return;
    bound.onFinished = _onSessionFinished;
    bound.start(event.position);
    if (mounted) setState(() {});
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
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final regionTheme = LayeredKeyboardScope.of(context).theme.effectiveRegion;
    final isPressed = _session?.isHeld ?? false;
    final label =
        widget.region.semanticLabel ?? widget.region.defaultSemanticLabel;

    return Semantics(
      container: true,
      label: label,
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
            child: const SizedBox.expand(),
          ),
        ),
      ),
    );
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
