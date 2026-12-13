import 'dart:math' show max;

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

import '../controller/keyboard_runtime.dart';
import '../controller/layered_keyboard_controller.dart';
import '../feedback/keyboard_feedback.dart';
import '../gestures/key_press_owner.dart';
import '../gestures/key_press_session.dart';
import '../models/key_alternate.dart';
import '../models/key_binding.dart';
import '../models/keyboard_action.dart';
import '../popup/popup_geometry.dart';
import '../popup/popup_host_space.dart';
import '../popup/popup_overlay_manager.dart';
import '../models/keyboard_panel.dart';
import '../theme/keyboard_theme.dart';
import 'keyboard_options.dart';
import 'keyboard_press_owners_scope.dart';
import 'layered_keyboard_scope.dart';

/// Callback for building the visual representation of a key based on gesture
/// state.
typedef KeyGestureBuilder =
    Widget Function(
      BuildContext context,
      bool isPressed,
      bool isLongPressing,
      int highlightedAlternateIndex,
      bool isHovered,
      bool isSpacebarTrackpad,
      double slideProgress,
    );

/// Test-only view of [KeyGestureHandler]'s internal state.
@visibleForTesting
abstract class KeyGestureHandlerInspector {
  /// The geometry cached when the alternate popup was shown, if any.
  PopupGeometry? get cachedPopupGeometry;

  /// Whether the lazy repeat scheduler has been allocated yet.
  bool get hasRepeatScheduler;
}

/// Handles raw touch for a single key cell and renders its pressed state.
///
/// The press itself lives in a [KeyPressSession] owned by the keyboard's
/// [KeyPressOwner], so it survives this widget. This widget reports
/// pointer-down, forwards moves and lifts when it owns the session privately
/// (a standalone key), and supplies the visuals and popups.
class KeyGestureHandler extends StatefulWidget {
  /// Creates a [KeyGestureHandler].
  const KeyGestureHandler({
    super.key,
    required this.binding,
    required this.controller,
    required this.theme,
    required this.scaleFactor,
    this.onPressPopupShow,
    this.onPressPopupRemove,
    required this.builder,
    this.isPressedOverride,
    this.keycapMargin = EdgeInsets.zero,
    this.anchorRect,
    this.canSlideToAlternate = true,
    this.slotId,
    this.rotation = 0,
  });

  /// The key binding describing action, label, and alternates.
  final KeyBinding binding;

  /// The controller managing keyboard state.
  final LayeredKeyboardController controller;

  /// The theme used to style this key.
  final KeyboardTheme theme;

  /// Scale factor from the keyboard for responsive sizing.
  final double scaleFactor;

  /// Called when the press popup should be shown, with the alternate to
  /// preview or null for the key itself.
  final ValueChanged<KeyAlternate?>? onPressPopupShow;

  /// Called when the press popup should be removed.
  final VoidCallback? onPressPopupRemove;

  /// Builder for the visual representation of the key based on gesture state.
  final KeyGestureBuilder builder;

  /// Optional override for the pressed state, used for global sync.
  final bool? isPressedOverride;

  /// Visual margin separating the painted keycap from this handler's cell
  /// bounds so popups anchor to the visible keycap while keeping edge-to-edge
  /// hit-testing across the whole cell.
  final EdgeInsets keycapMargin;

  /// The part of the cell that popups anchor to, in this handler's coordinates.
  ///
  /// Null anchors to the keycap inset by [keycapMargin]. A shaped key passes
  /// the bounds of its outline, so a popup does not float over empty space.
  final Rect? anchorRect;

  /// Whether sliding down may type the first alternate.
  final bool canSlideToAlternate;

  /// The slot this key was built from, when the layout named it.
  final String? slotId;

  /// How far the key turns, in radians clockwise about its centre.
  ///
  /// Presses measure their slides and swipes in this frame, so they run
  /// along the key as it lies. Zero for an upright key.
  final double rotation;

  @override
  State<KeyGestureHandler> createState() => _KeyGestureHandlerState();
}

class _KeyGestureHandlerState extends State<KeyGestureHandler>
    implements KeyGestureHandlerInspector, KeyPressHost {
  bool _isHovered = false;

  /// A key outside a keyboard still gets an owner, through the same path.
  final KeyPressOwner _localOwner = KeyPressOwner();
  KeyPressOwner? _sharedOwner;
  KeyPressSession? _session;

  KeyPressOwner get _owner => _sharedOwner ?? _localOwner;

  LayeredKeyboardScope? get _scope => LayeredKeyboardScope.maybeOf(context);

  @override
  PopupGeometry? get cachedPopupGeometry => _session?.activePopupGeometry;

  @override
  bool get hasRepeatScheduler => _session?.hasRepeatScheduler ?? false;

  @override
  void didUpdateWidget(covariant KeyGestureHandler oldWidget) {
    super.didUpdateWidget(oldWidget);
    final session = _session;
    if (session == null) return;
    if (!identical(oldWidget.binding, widget.binding)) {
      session.updateDefinition(widget.binding);
    }
    if (!identical(oldWidget.controller, widget.controller)) {
      session.updateController(widget.controller);
    } else if (oldWidget.controller.repeatConfig !=
        widget.controller.repeatConfig) {
      session.updateRepeatConfig(widget.controller.repeatConfig);
    }
  }

  @override
  void dispose() {
    final session = _session;
    _session = null;
    try {
      session?.detach();
    } catch (_) {}
    _localOwner.dispose();
    super.dispose();
  }

  void _onSessionFinished(KeyPressSession session) {
    if (!identical(_session, session)) return;
    _session = null;
    if (mounted) setState(() {});
  }

  void _handlePointerDown(PointerDownEvent event) {
    final current = _session;
    if (current != null && current.isHeld) {
      // A second finger only joins a press that holds a layer. Other keys
      // ignore it, as one press per key: its release is the first finger's.
      if (current.holdsMomentaryLayer && !current.isInvalidated) {
        _owner.addPointer(event.pointer, current);
      }
      final action = widget.binding.action;
      final trackpad = _scope?.enableSpacebarTrackpad ?? true;
      if ((action is SpaceAction && trackpad) ||
          action is LayerMomentaryAction) {
        current.suppressTap();
      }
      return;
    }

    current?.flushPendingRelease();
    if (_session != null && _session!.isReleased) _session = null;

    final renderObject = context.findRenderObject();
    final bounds = renderObject is RenderBox && renderObject.hasSize
        ? renderObject.localToGlobal(Offset.zero) & renderObject.size
        : null;
    final session = KeyPressSession(
      pointer: event.pointer,
      binding: widget.binding,
      controller: widget.controller,
      host: this,
      bounds: bounds,
      slotId: widget.slotId,
      rotation: widget.rotation,
      onSpacebarLongPress: () {
        if (!KeyboardRuntime.of(
          widget.controller,
        ).hasRegisteredPanel(KeyboardPanelIds.language)) {
          return false;
        }
        widget.controller.panels.open(KeyboardPanelIds.language);
        return true;
      },
    );
    _owner.bind(session);
    _session = session;
    session.onFinished = _onSessionFinished;
    session.start(event.position);
  }

  @override
  bool get isAttached => mounted;

  @override
  KeyboardTheme get theme => widget.theme;

  @override
  double get scaleFactor => widget.scaleFactor;

  @override
  Rect? get keycapGlobalRect {
    final renderObject = context.findRenderObject();
    if (renderObject is! RenderBox || !renderObject.hasSize) return null;
    final anchor = widget.anchorRect;
    if (anchor != null) {
      return renderObject.localToGlobal(anchor.topLeft) & anchor.size;
    }
    final margin = widget.keycapMargin;
    final topLeft = renderObject.localToGlobal(Offset(margin.left, margin.top));
    return topLeft &
        Size(
          max(0, renderObject.size.width - margin.horizontal),
          max(0, renderObject.size.height - margin.vertical),
        );
  }

  @override
  Offset? keycapLocalPosition(Offset globalPosition) {
    final renderObject = context.findRenderObject();
    if (renderObject is! RenderBox) return null;
    final anchor = widget.anchorRect;
    if (anchor != null) {
      return renderObject.globalToLocal(globalPosition) - anchor.topLeft;
    }
    final margin = widget.keycapMargin;
    return renderObject.globalToLocal(globalPosition) -
        Offset(margin.left, margin.top);
  }

  @override
  ({Offset origin, Size size, double topInset}) get popupHostSpace =>
      resolvePopupHost(context);

  @override
  bool get enableSpacebarTrackpad => _scope?.enableSpacebarTrackpad ?? true;

  @override
  bool get enableAlternateSlide =>
      widget.canSlideToAlternate && (_scope?.enableAlternateSlide ?? true);

  @override
  double get alternateSlideThreshold =>
      _scope?.alternateSlideThreshold ??
      KeyPressSession.alternateSlideThreshold;

  @override
  KeyboardFeedback get feedback => _scope?.feedback ?? KeyboardFeedback.none;

  @override
  bool get isUpperCase => widget.controller.isUpperCase;

  @override
  bool get enableFocusNavigation => _scope?.enableFocusNavigation ?? false;

  @override
  AlternatePopupOrientation get alternatePopupOrientation =>
      _scope?.alternatePopupOrientation ?? AlternatePopupOrientation.horizontal;

  @override
  void showPressPopup({KeyAlternate? alternate}) =>
      widget.onPressPopupShow?.call(alternate);

  @override
  void removePressPopup() => widget.onPressPopupRemove?.call();

  @override
  void showAlternatePopup({
    required KeyBinding owner,
    required List<KeyAlternate> alternates,
    required int highlightedIndex,
    required KeyboardTheme theme,
    required Offset offset,
    required Size size,
    required double scaleFactor,
    required bool isUpperCase,
    required bool enableFocusNavigation,
    required AlternatePopupOrientation orientation,
  }) {
    PopupOverlayController.maybeOf(context)?.showAlternatePopup(
      owner: owner,
      alternates: alternates,
      highlightedIndex: highlightedIndex,
      theme: theme,
      offset: offset,
      size: size,
      scaleFactor: scaleFactor,
      isUpperCase: isUpperCase,
      enableFocusNavigation: enableFocusNavigation,
      orientation: orientation,
    );
  }

  @override
  bool hasAlternatePopup(KeyBinding owner) =>
      PopupOverlayController.maybeOf(
        context,
      )?.hasAlternatePopup(owner: owner) ??
      false;

  @override
  void updateAlternateHighlight(KeyBinding owner, int highlightedIndex) {
    try {
      PopupOverlayController.maybeOf(context)?.updateAlternateHighlight(
        owner: owner,
        highlightedIndex: highlightedIndex,
      );
    } catch (_) {}
  }

  @override
  void hideAlternatePopup(KeyBinding owner) {
    try {
      PopupOverlayController.maybeOf(context)?.hideAlternatePopup(owner: owner);
    } catch (_) {}
  }

  @override
  void updateVisuals() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final scope = _scope;
    _sharedOwner = KeyboardPressOwnersScope.maybeOf(context)?.keyPressOwner;
    final session = _session;
    final isPressed = widget.isPressedOverride ?? session?.isPressed ?? false;
    final longPressDuration =
        scope?.longPressDuration ?? KeyboardBehavior.defaultLongPressDuration;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: _handlePointerDown,
        onPointerMove: _sharedOwner == null
            ? _localOwner.handlePointerMove
            : null,
        onPointerUp: _sharedOwner == null ? _localOwner.handlePointerUp : null,
        onPointerCancel: _sharedOwner == null
            ? _localOwner.handlePointerCancel
            : null,
        child: RawGestureDetector(
          behavior: HitTestBehavior.opaque,
          gestures: {
            TapGestureRecognizer:
                GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(
                  () => TapGestureRecognizer(),
                  (TapGestureRecognizer instance) {
                    instance.onTap = () => _session?.handleTap();
                  },
                ),
            LongPressGestureRecognizer:
                GestureRecognizerFactoryWithHandlers<
                  LongPressGestureRecognizer
                >(
                  () => LongPressGestureRecognizer(
                    duration: longPressDuration,
                    postAcceptSlopTolerance: 1000.0,
                  ),
                  (LongPressGestureRecognizer instance) {
                    instance.onLongPressStart = (_) {
                      _session?.handleLongPressStart();
                    };
                    instance.onLongPressMoveUpdate = (details) {
                      _session?.handleLongPressMoveUpdate(
                        details.globalPosition,
                      );
                    };
                    instance.onLongPressEnd = (_) {
                      _session?.handleLongPressEnd();
                    };
                  },
                ),
          },
          child: widget.builder(
            context,
            isPressed,
            session?.isLongPressing ?? false,
            session?.highlightedAlternateIndex ?? -1,
            _isHovered,
            session?.isSpacebarTrackpad ?? false,
            session?.slideProgress ?? 0,
          ),
        ),
      ),
    );
  }
}
