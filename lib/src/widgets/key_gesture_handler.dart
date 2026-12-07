import 'dart:async';
import 'dart:math' show max;

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

import '../controller/layered_keyboard_controller.dart';
import '../feedback/keyboard_feedback.dart';
import '../gestures/backspace_swipe_tracker.dart';
import '../gestures/key_repeat_scheduler.dart';
import '../gestures/spacebar_trackpad_tracker.dart';
import '../models/key_definition.dart';
import '../models/keyboard_action.dart';
import '../popup/popup_geometry.dart';
import '../popup/popup_host_space.dart';
import '../popup/popup_overlay_manager.dart';
import '../theme/keyboard_theme.dart';
import 'layered_keyboard_scope.dart';

/// Callback for building the visual representation of a key based on gesture
/// state.
typedef KeyGestureBuilder = Widget Function(
  BuildContext context,
  bool isPressed,
  bool isLongPressing,
  int highlightedAlternateIndex,
  bool isHovered,
  bool isSpacebarTrackpad,
);

/// Whether a press that started on [first] still means the same on [second].
///
/// Rebuilt keymaps create new but equivalent definitions, especially with
/// builder closures, so identity would drop presses that are still valid.
bool _isSamePress(KeyDefinition first, KeyDefinition second) {
  if (identical(first, second)) return true;
  if (first.action != second.action ||
      first.shiftedAction != second.shiftedAction ||
      first.releaseWithoutMovingTypesKey !=
          second.releaseWithoutMovingTypesKey ||
      first.enableBackspaceWordSwipe != second.enableBackspaceWordSwipe ||
      first.alternates.length != second.alternates.length) {
    return false;
  }
  for (var i = 0; i < first.alternates.length; i++) {
    if (first.alternates[i].action != second.alternates[i].action) return false;
  }
  return true;
}

/// Test-only view of [KeyGestureHandler]'s internal state.
@visibleForTesting
abstract class KeyGestureHandlerInspector {
  /// The geometry cached when the alternate popup was shown, if any.
  PopupGeometry? get cachedPopupGeometry;

  /// Whether the lazy repeat scheduler has been allocated yet.
  bool get hasRepeatScheduler;
}

/// Handles raw touch, gesture tracking, hold-tap timers, spacebar trackpad
/// tracking, and key auto-repeat timers for a single key cell.
class KeyGestureHandler extends StatefulWidget {
  /// Creates a [KeyGestureHandler].
  const KeyGestureHandler({
    super.key,
    required this.definition,
    required this.controller,
    required this.theme,
    required this.scaleFactor,
    this.onPressPopupShow,
    this.onPressPopupRemove,
    required this.builder,
    this.isPressedOverride,
    this.keycapMargin = EdgeInsets.zero,
  });

  /// The key definition describing action, label, and alternates.
  final KeyDefinition definition;

  /// The controller managing keyboard state.
  final LayeredKeyboardController controller;

  /// The theme used to style this key.
  final KeyboardTheme theme;

  /// Scale factor from the keyboard for responsive sizing.
  final double scaleFactor;

  /// Called when the press popup should be shown.
  final VoidCallback? onPressPopupShow;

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

  @override
  State<KeyGestureHandler> createState() => _KeyGestureHandlerState();
}

class _KeyGestureHandlerState extends State<KeyGestureHandler>
    implements KeyGestureHandlerInspector {
  bool _isPressed = false;
  bool _isLongPressing = false;
  bool _isHovered = false;
  bool _isSpacebarTrackpad = false;
  int _highlightedAlternateIndex = -1;

  int? _activePointer;
  bool _suppressNextTap = false;
  Duration? _lastMoveTimestamp;

  KeyDefinition? _pressedDefinition;
  LayeredKeyboardController? _pressedController;
  bool _pressInvalidated = false;

  bool get _pressedDefinitionIsStale =>
      _pressedDefinition != null &&
      !_isSamePress(_pressedDefinition!, widget.definition);

  /// Whether late callbacks must stop rather than retarget the current press.
  bool get _pressIsInvalid => _pressInvalidated || _pressedDefinitionIsStale;

  Offset? _pressStartPosition;
  bool _movedBeyondSlop = false;

  bool _keyUpEmitted = false;
  bool _deferredReleasePending = false;
  bool _momentaryReleasedByAncestor = false;

  Timer? _holdTapTimer;
  bool _holdTapActivated = false;

  final SpacebarTrackpadTracker _spacebarTracker = SpacebarTrackpadTracker();
  final BackspaceWordSwipeTracker _backspaceTracker =
      BackspaceWordSwipeTracker();

  late KeyRepeatScheduler _repeatScheduler = _createRepeatScheduler();
  bool _repeatSchedulerCreated = false;

  KeyRepeatScheduler _createRepeatScheduler() {
    _repeatSchedulerCreated = true;
    return KeyRepeatScheduler(widget.controller.repeatConfig, _onRepeatTick);
  }

  PopupOverlayController? _activeOverlay;
  KeyboardFeedback? _feedback;
  PopupGeometry? _activePopupGeometry;

  @override
  PopupGeometry? get cachedPopupGeometry => _activePopupGeometry;

  @override
  bool get hasRepeatScheduler => _repeatSchedulerCreated;

  bool get _supportsRepeat {
    final action = widget.definition.action;
    if (action is SpaceAction) {
      final enableTrackpad =
          LayeredKeyboardScope.maybeOf(context)?.enableSpacebarTrackpad ?? true;
      return !enableTrackpad;
    }
    return action is BackspaceAction ||
        action is ArrowLeftAction ||
        action is ArrowRightAction ||
        action is ArrowUpAction ||
        action is ArrowDownAction ||
        action is PageUpAction ||
        action is PageDownAction;
  }

  @override
  void initState() {
    super.initState();
    if (widget.isPressedOverride == true) {
      _isPressed = true;
    }
  }

  @override
  void didUpdateWidget(covariant KeyGestureHandler oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller ||
        oldWidget.controller.repeatConfig != widget.controller.repeatConfig) {
      if (_repeatSchedulerCreated) {
        _repeatScheduler.dispose();
      }
      _repeatScheduler = _createRepeatScheduler();
    }
    if (_isPressed &&
        _pressedDefinition != null &&
        (!_isSamePress(oldWidget.definition, widget.definition) ||
            !identical(oldWidget.controller, widget.controller))) {
      _invalidatePress();
    }

    final override = widget.isPressedOverride;
    if (override == null || _pressInvalidated) return;
    if (override != _isPressed) {
      _isPressed = override;
    }
  }

  /// Stops everything the current press started, because the key under the
  /// finger now means something else.
  void _invalidatePress() {
    _pressInvalidated = true;
    _cancelHoldTapTimer();
    _stopRepeat();
    _isLongPressing = false;
    _highlightedAlternateIndex = -1;
    // Popups live in an overlay, which cannot be changed during a build.
    final overlay = _activeOverlay;
    final owner = _pressedDefinition;
    final removePressPopup = widget.onPressPopupRemove;
    _activeOverlay = null;
    _activePopupGeometry = null;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      removePressPopup?.call();
      if (owner != null) overlay?.hideAlternatePopup(owner: owner);
    });
  }

  void _perform(KeyboardFeedbackType type, [KeyDefinition? definition]) {
    if (!mounted) return;
    LayeredKeyboardScope.maybeOf(context)?.feedback
        .perform(type, definition ?? _pressedDefinition ?? widget.definition);
  }

  void _syncState(void Function() fn) {
    fn();
    if (mounted) setState(() {});
  }

  void _cancelHoldTapTimer() {
    _holdTapTimer?.cancel();
    _holdTapTimer = null;
  }

  void _releasePressedKey() {
    final pressed = _pressedDefinition;
    if (pressed == null) return;
    _perform(KeyboardFeedbackType.release, pressed);
    final isAncestorMomentary =
        _momentaryReleasedByAncestor &&
        (pressed.action is LayerMomentaryAction ||
            (pressed.action is HoldTapAction &&
                (pressed.action as HoldTapAction).hold
                    is LayerMomentaryAction &&
                _holdTapActivated));
    if (isAncestorMomentary) return;
    (_pressedController ?? widget.controller).releaseKey(pressed);
  }

  void _releaseOnce() {
    _deferredReleasePending = false;
    if (_keyUpEmitted) return;
    _keyUpEmitted = true;
    _releasePressedKey();
  }

  void _deferKeyUpFromPointerUp() {
    _cancelHoldTapTimer();
    _stopRepeat();
    widget.onPressPopupRemove?.call();
    _syncState(() => _isPressed = false);
    if (_keyUpEmitted || _deferredReleasePending) return;
    _deferredReleasePending = true;
    scheduleMicrotask(() {
      if (!_deferredReleasePending) return;
      _releaseOnce();
    });
  }

  void _onHoldTapTimeout() {
    _holdTapTimer = null;
    if (!mounted ||
        !_isPressed ||
        _suppressNextTap ||
        _pressInvalidated ||
        _pressedDefinition == null) {
      return;
    }
    final pressed = _pressedDefinition!;
    final action = pressed.action;
    if (action is! HoldTapAction) return;

    _holdTapActivated = true;
    _suppressNextTap = true;
    _stopRepeat();
    widget.onPressPopupRemove?.call();

    final scope = LayeredKeyboardScope.maybeOf(context);
    _perform(KeyboardFeedbackType.longPress);

    if (action.hold is LayerMomentaryAction &&
        _momentaryReleasedByAncestor &&
        _activePointer != null) {
      scope?.onMomentaryPointerDown?.call(_activePointer!, pressed);
    }

    (_pressedController ?? widget.controller).activateHold(
      pressed,
      action.hold,
    );
  }

  void _handleTapDown() {
    if (_deferredReleasePending) {
      _releaseOnce();
    }
    _cancelHoldTapTimer();
    _holdTapActivated = false;
    _pressInvalidated = false;
    _keyUpEmitted = false;
    _deferredReleasePending = false;
    _pressedDefinition = widget.definition;
    _pressedController = widget.controller;
    _syncState(() => _isPressed = true);

    final action = widget.definition.action;
    _perform(KeyboardFeedbackType.press);
    widget.controller.pressKey(widget.definition);

    final typesCharacter =
        action is CharacterAction ||
        (action is HoldTapAction && action.tap is CharacterAction);
    if (widget.definition.showPressPopup ?? typesCharacter) {
      widget.onPressPopupShow?.call();
    }

    if (action is HoldTapAction) {
      final term = action.tappingTerm ?? widget.controller.tappingTerm;
      _holdTapTimer = Timer(term, _onHoldTapTimeout);
    }

    _startRepeat();
  }

  void _handleTapCancel() {
    if (!_isPressed) return;
    _suppressNextTap = true;
    _cancelHoldTapTimer();
    _syncState(() {
      _isPressed = false;
      _isLongPressing = false;
      _highlightedAlternateIndex = -1;
    });
    _cleanup();
    if (_holdTapActivated && _pressedDefinition != null) {
      final pressed = _pressedDefinition!;
      final action = pressed.action;
      if (action is HoldTapAction) {
        final ancestorOwnsMomentary =
            _momentaryReleasedByAncestor && action.hold is LayerMomentaryAction;
        if (!ancestorOwnsMomentary) {
          (_pressedController ?? widget.controller).releaseHold(
            pressed,
            action.hold,
          );
        }
      }
      _holdTapActivated = false;
    }
    _releaseOnce();
  }

  void _handleTap() {
    if (_isSpacebarTrackpad) return;
    if (_isLongPressing) return;
    if (_holdTapActivated) return;
    if (_suppressNextTap) return;
    final pressed = _pressedDefinition;
    if (pressed == null || _pressIsInvalid) return;
    _cancelHoldTapTimer();
    (_pressedController ?? widget.controller).tapKey(pressed);
    _releaseOnce();
  }

  void _handleLongPressStart(LongPressStartDetails details) {
    if (!mounted) return;
    final pressed = _pressedDefinition;
    if (_suppressNextTap || pressed == null || _pressIsInvalid) return;
    final action = pressed.action;
    if (action is SpaceAction || action is HoldTapAction) {
      return;
    }

    _perform(KeyboardFeedbackType.longPress);

    if (action is BackspaceAction) {
      widget.onPressPopupRemove?.call();
      return;
    }

    if (pressed.alternates.isEmpty) return;

    _stopRepeat();
    widget.onPressPopupRemove?.call();

    _syncState(() {
      _isLongPressing = true;
      _highlightedAlternateIndex = 0;
    });

    _showAlternatePopup();
  }

  void _handleLongPressMoveUpdate(LongPressMoveUpdateDetails details) {
    if (!mounted) return;
    if (_suppressNextTap || _pressedDefinition == null) return;
    if (_isSpacebarTrackpad || _holdTapActivated) return;
    if (!_isLongPressing) return;

    if (_activeOverlay != null &&
        _pressedDefinition != null &&
        !_activeOverlay!.hasAlternatePopup(owner: _pressedDefinition!)) {
      _syncState(() {
        _isLongPressing = false;
        _highlightedAlternateIndex = -1;
      });
      _pressInvalidated = true;
      _activeOverlay = null;
      _activePopupGeometry = null;
      return;
    }

    final renderObject = context.findRenderObject();
    if (renderObject is! RenderBox) return;
    final margin = widget.keycapMargin;
    final localPosition =
        renderObject.globalToLocal(details.globalPosition) -
        Offset(margin.left, margin.top);

    final geometry = _activePopupGeometry;
    if (geometry == null) return;

    final index = geometry.computeHighlightedIndex(localPosition);

    if (index != _highlightedAlternateIndex) {
      _syncState(() => _highlightedAlternateIndex = index);
      try {
        _activeOverlay?.updateAlternateHighlight(
          owner: _pressedDefinition!,
          highlightedIndex: index,
        );
      } catch (_) {}
      _perform(KeyboardFeedbackType.alternateHover);
    }
  }

  void _handleLongPressEnd(LongPressEndDetails details) {
    if (_pressedDefinition?.action is HoldTapAction || _holdTapActivated) {
      return;
    }
    if (_suppressNextTap || _pressedDefinition == null) {
      _syncState(() {
        _isPressed = false;
        _isLongPressing = false;
        _highlightedAlternateIndex = -1;
      });
      _removeAlternatePopup();
      _releaseOnce();
      return;
    }
    final pressed = _pressedDefinition!;
    if (!_isLongPressing) {
      final action = pressed.action;
      if (action is ModifierAction) {
        // A generic modifier has no long-press behaviour of its own, so a
        // slow press is still a tap.
        _handleTap();
        _releaseOnce();
        return;
      }
      if (action is SpaceAction ||
          action is BackspaceAction ||
          action is ShiftAction ||
          action is CapsLockAction ||
          action is LayerToAction ||
          action is LayerMomentaryAction ||
          action is LayerToggleAction ||
          action is LayerStickyAction ||
          action is TransparentAction ||
          action is SpacerAction ||
          action is NoopAction) {
        _releaseOnce();
        return;
      }
      if (_suppressNextTap || _pressIsInvalid) {
        _releaseOnce();
        return;
      }
      (_pressedController ?? widget.controller).longPressKey(pressed);
      _releaseOnce();
      return;
    }

    final alternates = pressed.alternates;
    final selectedAlternate =
        _highlightedAlternateIndex >= 0 &&
            _highlightedAlternateIndex < alternates.length
        ? alternates[_highlightedAlternateIndex]
        : null;

    final popupStolen =
        _isLongPressing &&
        _activeOverlay != null &&
        !_activeOverlay!.hasAlternatePopup(owner: pressed);

    // A release that never moved can opt into the key itself.
    final activatePrimary =
        pressed.releaseWithoutMovingTypesKey &&
        !_movedBeyondSlop &&
        _highlightedAlternateIndex == 0;

    if (selectedAlternate != null &&
        !popupStolen &&
        !_suppressNextTap &&
        !_pressIsInvalid) {
      (_pressedController ?? widget.controller).tapKey(
        pressed,
        alternate: activatePrimary ? null : selectedAlternate,
      );
    }
    _releaseOnce();

    _syncState(() {
      _isPressed = false;
      _isLongPressing = false;
      _highlightedAlternateIndex = -1;
    });

    _removeAlternatePopup();
  }

  void _showAlternatePopup() {
    if (!mounted) return;
    final manager = PopupOverlayController.maybeOf(context);
    if (manager == null) return;
    final renderObject = context.findRenderObject();
    if (renderObject is! RenderBox) return;

    final margin = widget.keycapMargin;
    final keycapOffset = renderObject.localToGlobal(
      Offset(margin.left, margin.top),
    );
    final keycapSize = Size(
      max(0.0, renderObject.size.width - margin.horizontal),
      max(0.0, renderObject.size.height - margin.vertical),
    );

    _activeOverlay = manager;
    final pressed = _pressedDefinition ?? widget.definition;

    final host = resolvePopupHost(context);
    _activePopupGeometry = PopupGeometry(
      keySize: keycapSize,
      keyGlobalOffset: keycapOffset - host.origin,
      screenWidth: host.size.width,
      screenHeight: host.size.height,
      itemCount: pressed.alternates.length,
      scaleFactor: widget.scaleFactor,
      topInset: host.topInset,
      gapAboveKey:
          (pressed.themeOverride ?? widget.theme).popup?.gapAboveKey ??
          PopupGeometry.defaultGap,
    );

    manager.showAlternatePopup(
      owner: pressed,
      alternates: pressed.alternates,
      highlightedIndex: _highlightedAlternateIndex,
      theme: pressed.themeOverride ?? widget.theme,
      offset: keycapOffset,
      size: keycapSize,
      scaleFactor: widget.scaleFactor,
      isUpperCase: widget.controller.isUpperCase,
      enableFocusNavigation:
          LayeredKeyboardScope.maybeOf(context)?.enableFocusNavigation ?? false,
    );
  }

  void _removeAlternatePopup() {
    final active = _activeOverlay;
    _activeOverlay = null;
    _activePopupGeometry = null;
    if (active == null) return;
    try {
      active.hideAlternatePopup(owner: _pressedDefinition ?? widget.definition);
    } catch (_) {}
  }

  void _startRepeat() {
    if (!_supportsRepeat) return;
    _repeatScheduler.start();
  }

  void _onRepeatTick() {
    if (!mounted) return;
    final pressed = _pressedDefinition;
    if (pressed == null || _pressIsInvalid) {
      _stopRepeat();
      return;
    }
    (_pressedController ?? widget.controller).repeatKey(pressed);

    if (_repeatScheduler.tickCount % 3 == 0) {
      _perform(KeyboardFeedbackType.repeat);
    }
  }

  void _stopRepeat() {
    if (!_repeatSchedulerCreated) return;
    _repeatScheduler.stop();
  }

  double _normalizedDelta(PointerEvent event) {
    final previous = _lastMoveTimestamp;
    _lastMoveTimestamp = event.timeStamp;
    return normalizeTrackpadDeltaTo60Hz(
      deltaX: event.delta.dx.abs(),
      sinceLastMove: previous == null ? null : event.timeStamp - previous,
    );
  }

  bool _isPointerOutsideKey(PointerEvent event) {
    final renderObject = context.findRenderObject();
    if (renderObject is! RenderBox) return false;
    final local = renderObject.globalToLocal(event.position);
    final margin = 8.0 * widget.scaleFactor;
    return !Rect.fromLTWH(
      -margin,
      -margin,
      renderObject.size.width + 2 * margin,
      renderObject.size.height + 2 * margin,
    ).contains(local);
  }

  void _cancelPressFromDragOff() {
    _suppressNextTap = true;
    _cancelHoldTapTimer();
    _stopRepeat();
    widget.onPressPopupRemove?.call();
    _syncState(() => _isPressed = false);
    _releaseOnce();
  }

  void _cleanup() {
    _cancelHoldTapTimer();
    _stopRepeat();
    _removeAlternatePopup();
    _activePopupGeometry = null;
    widget.onPressPopupRemove?.call();
  }

  /// Releases a key whose widget is removed while a finger is on it.
  ///
  /// Listeners cannot be notified while the tree is locked, so this waits for
  /// the frame to end.
  void _releaseOnDispose() {
    final pressed = _pressedDefinition;
    final controller = _pressedController;
    if (pressed == null || controller == null || _keyUpEmitted) return;
    _keyUpEmitted = true;
    _deferredReleasePending = false;
    final action = pressed.action;
    final hold = _holdTapActivated && action is HoldTapAction
        ? action.hold
        : null;
    // The owning keyboard releases momentary layers when the pointer lifts.
    final ownedByKeyboard =
        _momentaryReleasedByAncestor &&
        (action is LayerMomentaryAction || hold is LayerMomentaryAction);
    if (ownedByKeyboard) return;
    final feedback = _feedback;
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        feedback?.perform(KeyboardFeedbackType.release, pressed);
        if (hold != null) controller.releaseHold(pressed, hold);
        controller.releaseKey(pressed);
      })
      ..ensureVisualUpdate();
  }

  @override
  void dispose() {
    _releaseOnDispose();
    try {
      _cleanup();
      if (_repeatSchedulerCreated) {
        _repeatScheduler.dispose();
      }
    } catch (_) {}
    _activePointer = null;
    super.dispose();
  }

  void _finishHoldTapRelease() {
    final pressed = _pressedDefinition;
    _cleanup();
    _syncState(() => _isPressed = false);
    _holdTapActivated = false;
    if (pressed != null) {
      final action = pressed.action;
      if (action is HoldTapAction) {
        final ancestorOwnsMomentary =
            _momentaryReleasedByAncestor && action.hold is LayerMomentaryAction;
        if (!ancestorOwnsMomentary) {
          (_pressedController ?? widget.controller).releaseHold(
            pressed,
            action.hold,
          );
        }
      }
    }
    _releaseOnce();
  }

  @override
  Widget build(BuildContext context) {
    final scope = LayeredKeyboardScope.maybeOf(context);
    _feedback = scope?.feedback;
    _momentaryReleasedByAncestor = scope?.onMomentaryPointerDown != null;
    final longPressDuration =
        scope?.longPressDuration ?? const Duration(milliseconds: 300);

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => _syncState(() => _isHovered = true),
      onExit: (_) => _syncState(() => _isHovered = false),
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: (event) {
          final hasActivePress = _activePointer != null && _isPressed;
          final momentary = hasActivePress
              ? (!_pressedDefinitionIsStale &&
                        _pressedDefinition?.action is LayerMomentaryAction
                    ? _pressedDefinition
                    : null)
              : (widget.definition.action is LayerMomentaryAction
                    ? widget.definition
                    : null);
          if (momentary != null) {
            LayeredKeyboardScope.maybeOf(context)?.onMomentaryPointerDown
                ?.call(event.pointer, momentary);
          }

          if (_activePointer != null && _isPressed) {
            final action = widget.definition.action;
            final trackpadEnabled =
                LayeredKeyboardScope.maybeOf(context)?.enableSpacebarTrackpad ??
                true;
            if ((action is SpaceAction && trackpadEnabled) ||
                action is LayerMomentaryAction) {
              _suppressNextTap = true;
            }
            return;
          }
          if (_activePointer != null && !_isPressed) {
            _activePointer = null;
          }
          _activePointer = event.pointer;
          _suppressNextTap = false;
          _pressStartPosition = event.position;
          _movedBeyondSlop = false;

          if (widget.definition.action is SpaceAction) {
            _spacebarTracker.start(event.position.dx);
          } else if (widget.definition.action is BackspaceAction) {
            if (!widget.definition.enableBackspaceWordSwipe) {
              _backspaceTracker.reset();
            } else {
              _backspaceTracker.start(event.position.dx);
            }
          }
          _lastMoveTimestamp = null;
          _handleTapDown();
        },
        onPointerMove: (event) {
          if (event.pointer != _activePointer) return;
          if (!_isPressed) return;

          final start = _pressStartPosition;
          if (start != null && (event.position - start).distance > kTouchSlop) {
            _movedBeyondSlop = true;
          }

          final normalizedDelta = _normalizedDelta(event);
          final action = widget.definition.action;

          if (action is BackspaceAction &&
              widget.definition.enableBackspaceWordSwipe) {
            if (_pressIsInvalid) return;
            final wasActivated = _backspaceTracker.isActivated;
            if (_backspaceTracker.consumeDeleteWord(event.position.dx)) {
              if (!wasActivated) {
                _stopRepeat();
                widget.onPressPopupRemove?.call();
              }
              _suppressNextTap = true;

              widget.controller.tapKey(
                const KeyDefinition(action: KeyboardAction.deleteWord()),
              );
              _perform(KeyboardFeedbackType.deleteWord);
            }
            if (!_backspaceTracker.isActivated &&
                !_isLongPressing &&
                _isPointerOutsideKey(event)) {
              _cancelPressFromDragOff();
            }
            return;
          }

          if (action is SpaceAction) {
            final enableTrackpad =
                LayeredKeyboardScope.maybeOf(context)?.enableSpacebarTrackpad ??
                true;
            if (enableTrackpad) {
              if (!_spacebarTracker.isActivated) {
                if (_spacebarTracker.shouldActivate(event.position.dx)) {
                  _stopRepeat();
                  _spacebarTracker.activate();
                  _spacebarTracker.resetAnchor(event.position.dx);
                  _suppressNextTap = true;
                  widget.onPressPopupRemove?.call();
                  _syncState(() => _isSpacebarTrackpad = true);
                  return;
                }
              } else {
                final decision = _spacebarTracker.decideMove(
                  x: event.position.dx,
                  velocityX: normalizedDelta,
                );
                if (decision.shouldEmit) {
                  for (var i = 0; i < decision.jumpCount; i++) {
                    if (decision.direction > 0) {
                      widget.controller.tapKey(
                        const KeyDefinition(
                          action: KeyboardAction.arrowRight(),
                        ),
                      );
                    } else {
                      widget.controller.tapKey(
                        const KeyDefinition(action: KeyboardAction.arrowLeft()),
                      );
                    }
                  }
                  _spacebarTracker.resetAnchor(event.position.dx);
                  _perform(KeyboardFeedbackType.cursorMove);
                }
                return;
              }
            }
          }

          if (_isLongPressing || _isSpacebarTrackpad || _holdTapActivated) {
            return;
          }
          if (_isPointerOutsideKey(event)) {
            _cancelPressFromDragOff();
          }
        },
        onPointerUp: (event) {
          if (event.pointer != _activePointer) return;
          _activePointer = null;
          if (_holdTapActivated) {
            _finishHoldTapRelease();
            return;
          }
          if (_isSpacebarTrackpad) {
            _cleanup();
            _syncState(() {
              _isPressed = false;
              _isSpacebarTrackpad = false;
            });
            _spacebarTracker.reset();
            _lastMoveTimestamp = null;
            _releaseOnce();
            return;
          }
          if (_backspaceTracker.isActivated) {
            _cleanup();
            _syncState(() {
              _isPressed = false;
            });
            _backspaceTracker.reset();
            _releaseOnce();
            return;
          }
          if (_isLongPressing) return;
          if (_isPressed) {
            _deferKeyUpFromPointerUp();
          }
        },
        onPointerCancel: (event) {
          if (event.pointer != _activePointer) return;
          _activePointer = null;
          if (_holdTapActivated) {
            _finishHoldTapRelease();
            return;
          }
          if (_isSpacebarTrackpad) {
            _cleanup();
            _syncState(() {
              _isPressed = false;
              _isSpacebarTrackpad = false;
            });
            _spacebarTracker.reset();
            _lastMoveTimestamp = null;
            _releaseOnce();
            return;
          }
          if (_backspaceTracker.isActivated) {
            _cleanup();
            _syncState(() {
              _isPressed = false;
            });
            _backspaceTracker.reset();
            _releaseOnce();
            return;
          }
          if (_isPressed) {
            _handleTapCancel();
          }
        },
        child: RawGestureDetector(
          behavior: HitTestBehavior.opaque,
          gestures: {
            TapGestureRecognizer:
                GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(
                  () => TapGestureRecognizer(),
                  (TapGestureRecognizer instance) {
                    instance.onTap = _handleTap;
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
                    instance
                      ..onLongPressStart = _handleLongPressStart
                      ..onLongPressMoveUpdate = _handleLongPressMoveUpdate
                      ..onLongPressEnd = _handleLongPressEnd;
                  },
                ),
          },
          child: widget.builder(
            context,
            _isPressed,
            _isLongPressing,
            _highlightedAlternateIndex,
            _isHovered,
            _isSpacebarTrackpad,
          ),
        ),
      ),
    );
  }
}
