import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show Offset, Rect, Size;

import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';

import '../controller/keyboard_runtime.dart';
import '../controller/layered_keyboard_controller.dart';
import '../feedback/keyboard_feedback.dart';
import '../models/key_alternate.dart';
import '../models/key_binding.dart';
import '../models/keyboard_action.dart';
import '../models/keyboard_output.dart';
import '../models/keyboard_repeat_config.dart';
import '../popup/popup_geometry.dart';
import '../theme/keyboard_theme.dart';
import 'backspace_swipe_tracker.dart';
import 'key_repeat_scheduler.dart';
import 'spacebar_trackpad_tracker.dart';

/// What a [KeyPressSession] may ask of the key widget that started it.
///
/// The widget answers while it is mounted. A session that outlives its widget
/// keeps working without one: it only needs the callbacks that have already
/// been captured.
abstract interface class KeyPressHost {
  /// Whether the key widget is still in the tree.
  bool get isAttached;

  /// The key's theme.
  KeyboardTheme get theme;

  /// How much the keyboard is scaled.
  double get scaleFactor;

  /// The keycap in global coordinates, or null before layout.
  Rect? get keycapGlobalRect;

  /// [globalPosition] in keycap coordinates, or null before layout.
  Offset? keycapLocalPosition(Offset globalPosition);

  /// The overlay space that popups are placed in.
  ({Offset origin, Size size, double topInset}) get popupHostSpace;

  /// Whether sliding along the spacebar moves the cursor.
  bool get enableSpacebarTrackpad;

  /// Whether sliding down on a key with alternates types its first alternate.
  bool get enableAlternateSlide;

  /// How far a finger must slide down, before scaling, before the
  /// default alternate is shown.
  double get alternateSlideThreshold;

  /// What responds to touches.
  KeyboardFeedback get feedback;

  /// Whether characters are typed in capitals.
  bool get isUpperCase;

  /// Whether keys can take focus, for remotes and D-pads.
  bool get enableFocusNavigation;

  /// How alternates popups arrange their options by default.
  AlternatePopupOrientation get alternatePopupOrientation;

  /// Shows the preview above the key, for [alternate] when given.
  void showPressPopup({KeyAlternate? alternate});

  /// Removes the preview.
  void removePressPopup();

  /// Shows the alternates popup.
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
  });

  /// Whether the alternates popup is still owned by [owner].
  bool hasAlternatePopup(KeyBinding owner);

  /// Highlights another alternate.
  void updateAlternateHighlight(KeyBinding owner, int highlightedIndex);

  /// Hides the alternates popup if [owner] owns it.
  void hideAlternatePopup(KeyBinding owner);

  /// Rebuilds the key for the session's visual state.
  void updateVisuals();
}

/// Everything about one press, owned by the keyboard instead of a key.
///
/// It is plain Dart: it holds the binding and controller captured at
/// pointer-down, the key's bounds then, its timers, trackers, popup state and
/// the single release. A key widget only renders it and reports input. When
/// that widget goes away the session stays with the owner, so the pointer
/// still gets its release when it lifts.
class KeyPressSession {
  /// Creates the press of [pointer] on [binding].
  KeyPressSession({
    required this.pointer,
    required this.binding,
    required this.controller,
    required KeyPressHost host,
    Rect? bounds,
    this.slotId,
    this.onSpacebarLongPress,
    this.rotation = 0,
    this.groupId,
    this.isGroupTouchManaged = false,
  }) : _host = host,
       alternates = binding.resolveAlternates(
         isShifted: controller.isShifted,
         isShiftAutomatic: controller.isShiftAutomatic,
       ),
       _boundsAtDown = bounds,
       _feedback = host.feedback,
       _enableSpacebarTrackpad = host.enableSpacebarTrackpad,
       _alternateSlideThreshold = host.alternateSlideThreshold > _slideSlack
           ? host.alternateSlideThreshold
           : _slideSlack + 1,
       _enableAlternateSlide = host.enableAlternateSlide {
    _pointers.add(pointer);
  }

  /// How far a finger must slide down before the default alternate is shown.
  ///
  /// The distance is multiplied by the keyboard's scale factor. It stays
  /// below Flutter's touch slop, so a slide is decided before the tap
  /// recognizer gives up on the press.
  static const double alternateSlideThreshold = 16.0;

  /// How far a finger may drift down before the label starts to move, so that
  /// an unsteady tap does not stir it.
  static const double _slideSlack = 4.0;

  /// The pointer that started the press.
  final int pointer;

  /// The slot [binding] came from, when the layout named it.
  ///
  /// The owner re-resolves the binding by slot at press start when an
  /// interrupted hold-tap changed the active layers first.
  final String? slotId;

  /// How far the key turns, in radians clockwise about its centre.
  ///
  /// Gestures are measured in the key's own frame, so a slide "down" on
  /// a key turned a quarter turn is a slide to the screen's left. Zero,
  /// for an upright key, measures everything as before.
  final double rotation;

  /// The id of the key group this press belongs to, or null for a key in
  /// no group.
  final String? groupId;

  /// Whether a key group's touch rules own this press.
  ///
  /// While they do, slides mean "move to the next member": the alternates
  /// popup, the slide down to an alternate, the spacebar trackpad and the
  /// Backspace word swipe are off, drag-off does not cancel, and the
  /// group's coordinator ends the press (a normal release, or a cancel)
  /// when its last touch leaves the member, instead of the recognizers.
  bool isGroupTouchManaged;

  /// Stops the group's touch rules from owning this press.
  ///
  /// The group went away or changed under it, so the press ends as an
  /// ordinary one on its lift again.
  void detachFromGroupManagement() {
    isGroupTouchManaged = false;
  }

  /// How long before this press another key went down, when the owner
  /// measured it. Null before any press, which counts as idle.
  Duration? priorIdle;

  /// Whether a combo is holding this press, undecided.
  bool _isBufferedByCombo = false;

  /// Whether an activated combo owns this press, so its release is swallowed.
  bool _isComboOwned = false;

  /// Where this press went down, replayed when its combo does not complete.
  Offset? _comboPressPosition;

  /// Whether a combo is holding this press, undecided.
  bool get isBufferedByCombo => _isBufferedByCombo;

  /// Whether an activated combo owns this press.
  bool get isOwnedByCombo => _isComboOwned;

  /// Takes this press into a combo's buffer, before it starts.
  void markBufferedByCombo() {
    _isBufferedByCombo = true;
  }

  /// Makes the activated combo the owner of this press.
  void markOwnedByCombo() {
    _isBufferedByCombo = false;
    _isComboOwned = true;
  }

  /// Starts this press as if no combo had held it.
  void replayFromCombo() {
    if (!_isBufferedByCombo) return;
    _isBufferedByCombo = false;
    _startNow(_comboPressPosition ?? Offset.zero);
  }

  /// Ends this press without pressing or releasing its key.
  ///
  /// The combo emitted its own binding instead, so the key has nothing left
  /// to do: no tap, no device press and no second release.
  void finishFromCombo() {
    _isBufferedByCombo = false;
    _isComboOwned = false;
    _suppressNextTap = true;
    _isPressed = false;
    _host?.updateVisuals();
    if (_keyUpEmitted) return;
    _keyUpEmitted = true;
    _finishSession();
  }

  /// Whether require-prior-idle already decided this press taps.
  bool _holdTapForcedTap = false;

  /// The key under the pointer at pointer-down.
  ///
  /// Replaced by the owner before [start] when an interrupted
  /// hold-tap changed the layers under this press.
  KeyBinding binding;

  /// The long-press choices of [binding] in the Shift state at
  /// pointer-down.
  /// Re-resolved with [binding] when the owner replaces it.
  List<KeyAlternate> alternates;

  /// The controller that key reported to at pointer-down.
  final LayeredKeyboardController controller;

  /// The runtime presses go through.
  KeyboardRuntime get runtime => KeyboardRuntime.of(controller);

  /// Tells the key widget about the single release.
  void Function(KeyPressSession session)? onFinished;

  /// Lets the owner forget the session after its release.
  void Function(KeyPressSession session)? onRemove;

  KeyPressHost? _host;

  /// Called when a spacebar is long-pressed in place, before the press
  /// is given up. True when the press was taken over (a panel opened)
  /// and the spacebar must not type; null or false leaves the tap —
  /// and the slide-to-cursor trackpad — exactly as they were.
  final bool Function()? onSpacebarLongPress;
  final Rect? _boundsAtDown;
  final KeyboardFeedback _feedback;
  final bool _enableSpacebarTrackpad;
  final bool _enableAlternateSlide;
  final double _alternateSlideThreshold;

  final Set<int> _pointers = {};
  bool _releaseRequested = false;

  bool _isPressed = false;
  bool _isLongPressing = false;
  bool _isSpacebarTrackpad = false;
  bool _defaultAlternateActive = false;
  bool _slideAlternateEngaged = false;
  double _slideProgress = 0;
  bool _pressPopupShown = false;
  int _highlightedAlternateIndex = -1;

  bool _suppressNextTap = false;
  Duration? _lastMoveTimestamp;

  /// When the last touch event of this press happened, for the recognizers,
  /// whose callbacks carry no time.
  Duration? _touchTimeStamp;

  /// Whether the held key repeated, so its lift types nothing more.
  bool _hasRepeated = false;

  /// Runs [body] at the time of the touch that caused it.
  void _atTouch(void Function() body) => runtime.runAt(_touchTimeStamp, body);

  bool _pressInvalidated = false;
  bool _suppressedByScroll = false;
  Offset? _pressStartPosition;
  bool _movedBeyondSlop = false;

  bool _keyUpEmitted = false;
  bool _deferredReleasePending = false;

  Timer? _holdTapTimer;
  bool _holdTapActivated = false;

  /// Whether this press runs a behaviour, and the presses deferring it.
  bool _behaviorStarted = false;
  bool _behaviorsNotified = false;
  List<BehaviorPressRecord> _behaviorDeferrals = [];
  Offset? _deferredStartPosition;
  bool _pointerUpWhileDeferred = false;
  bool _tapWhileDeferred = false;

  /// Whether the press drives the emulated devices.
  bool _isDevicePress = false;

  /// Whether the press types text on a host.
  bool _isTextDevicePress = false;

  /// Whether the press skips the tap and long-press recognizer behavior.
  bool _bypassesRecognizers = false;

  final SpacebarTrackpadTracker _spacebarTracker = SpacebarTrackpadTracker();
  final BackspaceWordSwipeTracker _backspaceTracker =
      BackspaceWordSwipeTracker();

  KeyRepeatScheduler? _repeatScheduler;

  PopupGeometry? _activePopupGeometry;

  /// Whether the press still holds its pointers.
  bool get isHeld => _pointers.isNotEmpty && !_keyUpEmitted;

  /// Whether the key that started this press holds a momentary layer.
  bool get holdsMomentaryLayer {
    final action = binding.action;
    return action is LayerMomentaryAction ||
        (action is HoldTapAction && action.hold is LayerMomentaryAction);
  }

  /// Whether the key now means something else.
  bool get isInvalidated => _pressInvalidated;

  /// Whether the key is drawn pressed.
  bool get isPressed => _isPressed;

  /// Whether a long press has opened alternates.
  bool get isLongPressing => _isLongPressing;

  /// Whether the spacebar is acting as a trackpad.
  bool get isSpacebarTrackpad => _isSpacebarTrackpad;

  /// The alternate under the finger, or -1.
  int get highlightedAlternateIndex => _highlightedAlternateIndex;

  /// How far the finger has slid toward the default alternate, from 0 to 1.
  ///
  /// It is 1 exactly while lifting would type the alternate.
  double get slideProgress =>
      _isPressed && !_isLongPressing && !_pressInvalidated ? _slideProgress : 0;

  /// Whether a downward slide selected the default alternate.
  bool get isDefaultAlternateActive => _defaultAlternateActive;

  /// The alternate a downward slide types, or null when there is none.
  KeyAlternate? get defaultAlternate =>
      alternates.isEmpty ? null : alternates.first;

  /// The geometry cached when the alternate popup was shown.
  PopupGeometry? get activePopupGeometry => _activePopupGeometry;

  /// Whether a repeat scheduler has been allocated.
  bool get hasRepeatScheduler => _repeatScheduler != null;

  /// Whether the session has produced its release.
  bool get isReleased => _keyUpEmitted;

  /// Adds a second pointer that holds the same binding.
  void addPointer(int pointer) {
    if (_keyUpEmitted) return;
    _pointers.add(pointer);
  }

  /// Tells the session not to tap when the current pointer lifts.
  void suppressTap() {
    _suppressNextTap = true;
  }

  /// Drops a pointer, returning whether none are left.
  bool removePointer(int pointer) {
    _pointers.remove(pointer);
    return _pointers.isEmpty;
  }

  /// Runs a deferred release before a new press takes over the widget.
  void flushPendingRelease() {
    if (_deferredReleasePending) _releaseOnce();
  }

  /// Marks that the owner already told behaviours about this press.
  void markBehaviorsNotified() {
    _behaviorsNotified = true;
  }

  /// Holds this press until every behaviour in [records] finishes.
  ///
  /// The owner calls it before [start], for a press whose resolution a
  /// behaviour deferred; [start] then only remembers its position.
  void deferForBehaviors(List<BehaviorPressRecord> records) {
    _behaviorDeferrals = records;
    for (final record in records) {
      record.finishCallbacks.add(_onBehaviorDeferralFinished);
    }
  }

  bool get _isDeferralPending =>
      _behaviorDeferrals.any((record) => !record.isFinished);

  void _onBehaviorDeferralFinished() {
    if (_isDeferralPending || _host == null) return;
    final position = _deferredStartPosition;
    _behaviorDeferrals = [];
    _deferredStartPosition = null;
    if (position == null) return;
    _startNow(position);
    if (_tapWhileDeferred) {
      _tapWhileDeferred = false;
      _pointerUpWhileDeferred = false;
      // A managed press is ended by its group coordinator, which already
      // asked for this release through releaseFromCode.
      if (isGroupTouchManaged) {
        _releaseOnce();
      } else {
        handleTap();
      }
    } else if (_pointerUpWhileDeferred) {
      _pointerUpWhileDeferred = false;
      _deferKeyUpFromPointerUp();
    }
  }

  void _cancelDeferredStart() {
    for (final record in _behaviorDeferrals) {
      record.finishCallbacks.remove(_onBehaviorDeferralFinished);
    }
    _behaviorDeferrals = [];
    _deferredStartPosition = null;
    _tapWhileDeferred = false;
    _pointerUpWhileDeferred = false;
    _keyUpEmitted = true;
    _finishSession();
  }

  /// Starts the press: reports it, previews it and arms its timers.
  ///
  /// A press a combo holds starts nothing yet: it only remembers where it
  /// went down, for a replay or an activation.
  void start(Offset position, {Duration? timeStamp}) {
    _touchTimeStamp = timeStamp;
    if (_isBufferedByCombo || _isComboOwned) {
      _comboPressPosition = position;
      return;
    }
    if (_isDeferralPending) {
      _deferredStartPosition = position;
      return;
    }
    _startNow(position);
  }

  /// [global] in this key's own frame: turned back by [rotation] about
  /// the key's centre, so directions read as the key's own.
  ///
  /// The centre is the centre of the key's bounds captured at
  /// pointer-down. Without bounds there is nothing to turn about, and
  /// the point is already in the frame.
  Offset _toFrame(Offset global) {
    if (rotation == 0) return global;
    final bounds = _boundsAtDown;
    if (bounds == null) return global;
    final center = bounds.center;
    return center + _counterTurn(global - center);
  }

  /// [vector] counter-turned by [rotation], as a movement in the key's
  /// own frame.
  Offset _counterTurn(Offset vector) {
    if (rotation == 0) return vector;
    final cos = math.cos(rotation);
    final sin = math.sin(rotation);
    return Offset(
      vector.dx * cos + vector.dy * sin,
      -vector.dx * sin + vector.dy * cos,
    );
  }

  void _startNow(Offset position) {
    _cancelHoldTapTimer();
    _holdTapActivated = false;
    _holdTapForcedTap = false;
    _pressInvalidated = false;
    _suppressedByScroll = false;
    _keyUpEmitted = false;
    _deferredReleasePending = false;
    final framePosition = _toFrame(position);
    _pressStartPosition = framePosition;
    _movedBeyondSlop = false;
    _lastMoveTimestamp = null;
    _defaultAlternateActive = false;
    _slideAlternateEngaged = false;
    _slideProgress = 0;
    _pressPopupShown = false;
    _hasRepeated = false;
    _isPressed = true;
    _host?.updateVisuals();

    final action = binding.action;
    _isDevicePress = runtime.isDeviceKey(binding);
    // A character key types text, so it keeps the gestures of one; only the
    // place the text goes differs.
    _isTextDevicePress = _isDevicePress && runtime.typesOnTarget(action);
    _bypassesRecognizers =
        _isDevicePress &&
        !_isTextDevicePress &&
        (controller.output == KeyboardOutput.emulatedDevices ||
            runtime.isExplicitDeviceAction(action) ||
            action is HoldTapAction);

    if (!_bypassesRecognizers) {
      if (action is SpaceAction) {
        _spacebarTracker.start(framePosition.dx);
      } else if (action is BackspaceAction) {
        if (binding.enableBackspaceWordSwipe) {
          _backspaceTracker.start(framePosition.dx);
        } else {
          _backspaceTracker.reset();
        }
      }
    }

    _perform(KeyboardFeedbackType.press);
    runtime.pressBinding(
      binding,
      behaviorSlotId: slotId,
      behaviorsNotified: _behaviorsNotified,
    );
    _behaviorStarted = binding.action is BehaviorAction;
    if (_behaviorStarted) _attachBehaviorRecord();

    if (!_bypassesRecognizers) {
      final typesCharacter =
          action is CharacterAction ||
          action is MultiTapAction ||
          (action is HoldTapAction &&
              (action.tap is CharacterAction || action.tap is MultiTapAction));
      _pressPopupShown = binding.showPressPopup ?? typesCharacter;
      if (_pressPopupShown) {
        _host?.showPressPopup();
      }
    }

    if (action is HoldTapAction) {
      // Require-prior-idle: a press that follows another key too closely
      // always taps, so rolling typing cannot strand its hold side.
      final requiredIdle = action.requirePriorIdle;
      final tooSoon =
          requiredIdle != null &&
          priorIdle != null &&
          priorIdle! < requiredIdle;
      if (tooSoon) {
        _holdTapForcedTap = true;
      } else {
        final term = action.tappingTerm ?? controller.tappingTerm;
        _holdTapTimer = Timer(term, _onHoldTapTimeout);
      }
    }

    _startRepeat();
  }

  /// Feeds a move of one of this press's pointers.
  void handlePointerMove(PointerEvent event) {
    _touchTimeStamp = event.timeStamp;
    _atTouch(() => _handlePointerMove(event));
  }

  void _handlePointerMove(PointerEvent event) {
    // Only the pointer that started the press drives its gestures.
    if (event.pointer != pointer || _keyUpEmitted) return;
    if (_isDeferralPending) return;
    // Without a key there is nothing to drag off or slide along: the press
    // only waits for its lift.
    if (!_isPressed || _host == null) return;
    // A scroll owns this drag now: no swiping, trackpad or drag-off.
    if (_suppressedByScroll) return;
    // A group touch rule owns this press: a slide means "move to the
    // next member", so no swipe, trackpad, slide or drag-off runs here.
    // Only the travel past the slop is still recorded.
    if (isGroupTouchManaged) {
      final start = _pressStartPosition;
      if (start != null &&
          (_toFrame(event.position) - start).distance > kTouchSlop) {
        _movedBeyondSlop = true;
      }
      return;
    }
    // Device keys press and release raw: no drag-off, repeat or sliding. A
    // character key keeps them, since it types text.
    if (_isDevicePress && !_isTextDevicePress) return;

    // Every direction below is the key's own: the pointer is mapped
    // into the key's frame first, so a turned key's slide, swipe and
    // trackpad run along the key as it lies.
    final framePosition = _toFrame(event.position);
    final frameDelta = _counterTurn(event.delta);

    final start = _pressStartPosition;
    if (start != null && (framePosition - start).distance > kTouchSlop) {
      _movedBeyondSlop = true;
    }

    final normalizedDelta = _normalizedDelta(frameDelta.dx.abs(), event);
    final action = binding.action;

    if (action is BackspaceAction && binding.enableBackspaceWordSwipe) {
      if (_pressInvalidated) return;
      final wasActivated = _backspaceTracker.isActivated;
      if (_backspaceTracker.consumeDeleteWord(framePosition.dx)) {
        if (!wasActivated) {
          _stopRepeat();
          _host?.removePressPopup();
        }
        _suppressNextTap = true;
        runtime.tapBinding(
          const KeyBinding(action: KeyboardAction.deleteWord()),
        );
        _perform(KeyboardFeedbackType.deleteWord);
      }
      if (!_backspaceTracker.isActivated &&
          !_isLongPressing &&
          _isPointerOutsideKey(framePosition, event.position)) {
        _cancelPressFromDragOff();
      }
      return;
    }

    if (action is SpaceAction && _enableSpacebarTrackpad) {
      if (!_spacebarTracker.isActivated) {
        if (_spacebarTracker.shouldActivate(framePosition.dx)) {
          _stopRepeat();
          _spacebarTracker.activate();
          _spacebarTracker.resetAnchor(framePosition.dx);
          _suppressNextTap = true;
          _host?.removePressPopup();
          _isSpacebarTrackpad = true;
          _host?.updateVisuals();
          return;
        }
      } else {
        final decision = _spacebarTracker.decideMove(
          x: framePosition.dx,
          velocityX: normalizedDelta,
        );
        if (decision.shouldEmit) {
          for (var i = 0; i < decision.jumpCount; i++) {
            runtime.tapBinding(
              decision.direction > 0
                  ? const KeyBinding(action: KeyboardAction.arrowRight())
                  : const KeyBinding(action: KeyboardAction.arrowLeft()),
            );
          }
          _spacebarTracker.resetAnchor(framePosition.dx);
          _perform(KeyboardFeedbackType.cursorMove);
        }
        return;
      }
    }

    if (_isLongPressing || _isSpacebarTrackpad || _holdTapActivated) return;
    _updateDefaultAlternate(framePosition);
    if (!_defaultAlternateActive &&
        _isPointerOutsideKey(framePosition, event.position)) {
      _cancelPressFromDragOff();
    }
  }

  /// Feeds a lift of one of this press's pointers.
  void handlePointerUp(PointerEvent event) {
    _touchTimeStamp = event.timeStamp;
    _atTouch(() => _handlePointerUp(event));
  }

  void _handlePointerUp(PointerEvent event) {
    if (_isBufferedByCombo) {
      if (!removePointer(event.pointer)) return;
      runtime.comboEngine.bufferedPointerUp(this, event);
      return;
    }
    if (_isComboOwned) {
      if (!removePointer(event.pointer)) return;
      runtime.comboEngine.ownedKeyReleased(this);
      return;
    }
    final wasLast = removePointer(event.pointer);
    if (!wasLast) return;
    if (_isDeferralPending) {
      _pointerUpWhileDeferred = true;
      return;
    }
    if (_isDevicePress) {
      _handleDevicePointerUp();
      return;
    }
    if (_releaseRequested) {
      _cleanup();
      _releaseOnce();
      return;
    }
    if (_behaviorStarted) {
      _finishBehaviorRelease();
      return;
    }
    if (_holdTapActivated) {
      _finishHoldTapRelease();
      return;
    }
    if (_holdTapForcedTap) {
      // Require-prior-idle decided this press taps, however long it was
      // held: the long-press recognizer may have won the arena by now,
      // so the tap is emitted here instead of through handleTap.
      _isPressed = false;
      _host?.updateVisuals();
      runtime.tapBinding(binding);
      _releaseOnce();
      return;
    }
    if (_isSpacebarTrackpad) {
      _cleanup();
      _isPressed = false;
      _isSpacebarTrackpad = false;
      _spacebarTracker.reset();
      _lastMoveTimestamp = null;
      _host?.updateVisuals();
      _releaseOnce();
      return;
    }
    if (_backspaceTracker.isActivated) {
      _cleanup();
      _isPressed = false;
      _backspaceTracker.reset();
      _host?.updateVisuals();
      _releaseOnce();
      return;
    }
    if (_isLongPressing) return;
    if (_isPressed && (_defaultAlternateActive || _slideAlternateEngaged)) {
      // A slide far enough to pick an alternate also leaves the tap
      // recognizer's slop, so the lift may never reach handleTap. Sliding back
      // up first still types the key, as the gesture started on it.
      _suppressNextTap = true;
      _cancelHoldTapTimer();
      _stopRepeat();
      _host?.removePressPopup();
      _isPressed = false;
      _host?.updateVisuals();
      final alternate = _defaultAlternateActive ? defaultAlternate : null;
      if (alternate != null) {
        runtime.tapBinding(binding, alternate: alternate);
      } else {
        runtime.tapBinding(binding);
      }
      _releaseOnce();
      return;
    }
    if (_isPressed) _deferKeyUpFromPointerUp();
  }

  /// Feeds a cancel of one of this press's pointers.
  void handlePointerCancel(PointerEvent event) {
    _touchTimeStamp = event.timeStamp;
    _atTouch(() => _handlePointerCancel(event));
  }

  void _handlePointerCancel(PointerEvent event) {
    if (_isBufferedByCombo) {
      if (!removePointer(event.pointer)) return;
      runtime.comboEngine.bufferedPointerCancel(this, event);
      return;
    }
    if (_isComboOwned) {
      if (!removePointer(event.pointer)) return;
      runtime.comboEngine.ownedKeyReleased(this);
      return;
    }
    final wasLast = removePointer(event.pointer);
    if (!wasLast) return;
    if (_isDeferralPending) {
      _cancelDeferredStart();
      return;
    }
    if (_isDevicePress) {
      _cleanup();
      _isPressed = false;
      _host?.updateVisuals();
      _releaseOnce(force: true);
      return;
    }
    if (_releaseRequested) {
      _cleanup();
      _releaseOnce();
      return;
    }
    if (_behaviorStarted) {
      runtime.cancelBehaviorPress(binding);
      _cleanup();
      _isPressed = false;
      _host?.updateVisuals();
      _releaseOnce();
      return;
    }
    if (_holdTapActivated) {
      _finishHoldTapRelease();
      return;
    }
    if (_isSpacebarTrackpad) {
      _cleanup();
      _isPressed = false;
      _isSpacebarTrackpad = false;
      _spacebarTracker.reset();
      _lastMoveTimestamp = null;
      _host?.updateVisuals();
      _releaseOnce();
      return;
    }
    if (_backspaceTracker.isActivated) {
      _cleanup();
      _isPressed = false;
      _backspaceTracker.reset();
      _host?.updateVisuals();
      _releaseOnce();
      return;
    }
    if (_isPressed) _handleTapCancel();
  }

  /// The key widget's binding changed under the held pointer.
  void updateDefinition(KeyBinding next) {
    if (_keyUpEmitted) return;
    if (_isSamePress(binding, next)) return;
    invalidate();
  }

  /// The key widget's controller changed under the held pointer.
  void updateController(LayeredKeyboardController next) {
    if (_keyUpEmitted || identical(next, controller)) return;
    invalidate();
  }

  /// The repeat cadence changed under the held pointer.
  void updateRepeatConfig(KeyboardRepeatConfig config) {
    final scheduler = _repeatScheduler;
    if (scheduler == null) return;
    final wasRunning = scheduler.isRunning;
    scheduler.dispose();
    _repeatScheduler = KeyRepeatScheduler(config, _onRepeatTick);
    if (wasRunning) _repeatScheduler!.start();
  }

  /// Stops what the press started because its key now means something else.
  void invalidate() {
    if (_behaviorStarted) runtime.cancelBehaviorPress(binding);
    _pressInvalidated = true;
    _cancelHoldTapTimer();
    _stopRepeat();
    _isLongPressing = false;
    _defaultAlternateActive = false;
    _slideAlternateEngaged = false;
    _highlightedAlternateIndex = -1;
    final host = _host;
    final owner = binding;
    _activePopupGeometry = null;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      host?.removePressPopup();
      host?.hideAlternatePopup(owner);
    });
    _host?.updateVisuals();
  }

  /// A scroll took over the pointer: stop what this press would type.
  ///
  /// The press is released now, so its key leaves `pressedBindings`, stops
  /// looking pressed and gives back a held layer or modifier without waiting
  /// for the finger. The session is finished, so the lift does not release it
  /// again:
  /// one `keyDown` still gets exactly one `keyUp`.
  void cancelForScroll() {
    if (_isBufferedByCombo) {
      runtime.comboEngine.bufferedScrollCancel(this);
      return;
    }
    if (_isComboOwned) {
      runtime.comboEngine.ownedKeyReleased(this);
      return;
    }
    if (_isDevicePress && !_isTextDevicePress) return;
    if (_keyUpEmitted || _suppressedByScroll) return;
    _suppressedByScroll = true;
    _suppressNextTap = true;
    if (_isDeferralPending) {
      _cancelDeferredStart();
      return;
    }
    _cancelHoldTapTimer();
    _stopRepeat();
    _removeAlternatePopup();
    _host?.removePressPopup();
    _isLongPressing = false;
    _defaultAlternateActive = false;
    _slideAlternateEngaged = false;
    _highlightedAlternateIndex = -1;
    if (_isSpacebarTrackpad) {
      _isSpacebarTrackpad = false;
      _spacebarTracker.reset();
      _lastMoveTimestamp = null;
    }
    if (_backspaceTracker.isActivated) _backspaceTracker.reset();
    if (_holdTapActivated) {
      _holdTapActivated = false;
      final action = binding.action;
      if (action is HoldTapAction) {
        runtime.releaseHold(binding, action.hold, slotId: slotId);
      }
    }
    if (_behaviorStarted) runtime.cancelBehaviorPress(binding);
    _isPressed = false;
    _host?.updateVisuals();
    _releaseOnce(force: true);
  }

  /// The key widget is gone. Stop its timers and popup, keep the release.
  void detach() {
    if (_isDeferralPending) {
      _host = null;
      _pressInvalidated = true;
      _suppressNextTap = true;
      _cancelDeferredStart();
      return;
    }
    if (_behaviorStarted) runtime.cancelBehaviorPress(binding);
    _cancelHoldTapTimer();
    _stopRepeat();
    final host = _host;
    _activePopupGeometry = null;
    host?.removePressPopup();
    host?.hideAlternatePopup(binding);
    _host = null;
    _pressInvalidated = true;
    _suppressNextTap = true;
    _isLongPressing = false;
    _highlightedAlternateIndex = -1;
  }

  /// The whole keyboard is going away: release after the frame.
  ///
  /// Listeners cannot be notified while the tree is locked.
  void releaseForOwnerDispose() {
    if (_isBufferedByCombo || _isComboOwned) {
      runtime.comboEngine.releaseForOwnerDispose(this);
      return;
    }
    if (_isDeferralPending) {
      _cancelDeferredStart();
      return;
    }
    _cancelHoldTapTimer();
    _stopRepeat();
    _host?.removePressPopup();
    _host?.hideAlternatePopup(binding);
    _host = null;
    _suppressNextTap = true;
    if (_keyUpEmitted) {
      _finishSession();
      return;
    }
    SchedulerBinding.instance
      ..addPostFrameCallback((_) => _forceRelease())
      ..ensureVisualUpdate();
  }

  void _forceRelease() {
    if (_keyUpEmitted) return;
    _keyUpEmitted = true;
    final action = binding.action;
    if (_holdTapActivated && action is HoldTapAction) {
      runtime.releaseHold(binding, action.hold, slotId: slotId);
    }
    if (_behaviorStarted) runtime.cancelBehaviorPress(binding);
    _perform(KeyboardFeedbackType.release);
    runtime.releaseBinding(binding, slotId: slotId);
    _finishSession();
  }

  void _perform(KeyboardFeedbackType type) {
    _feedback.perform(KeyboardFeedbackEvent(type, key: binding));
  }

  void _cancelHoldTapTimer() {
    _holdTapTimer?.cancel();
    _holdTapTimer = null;
  }

  void _releasePressedKey() {
    _perform(KeyboardFeedbackType.release);
    runtime.releaseBinding(binding, slotId: slotId);
  }

  void _releaseOnce({bool force = false}) {
    if (!force && _pointers.isNotEmpty) {
      _releaseRequested = true;
      return;
    }
    _deferredReleasePending = false;
    if (_keyUpEmitted) return;
    _keyUpEmitted = true;
    _releasePressedKey();
    _finishSession();
  }

  void _finishSession() {
    _activePopupGeometry = null;
    _defaultAlternateActive = false;
    _slideAlternateEngaged = false;
    _pressPopupShown = false;
    onRemove?.call(this);
    onFinished?.call(this);
  }

  void _deferKeyUpFromPointerUp() {
    _cancelHoldTapTimer();
    _stopRepeat();
    _host?.removePressPopup();
    _isPressed = false;
    _host?.updateVisuals();
    if (_keyUpEmitted || _deferredReleasePending) return;
    _deferredReleasePending = true;
    scheduleMicrotask(() {
      if (!_deferredReleasePending) return;
      _atTouch(_releaseOnce);
    });
  }

  void _onHoldTapTimeout() {
    _holdTapTimer = null;
    _activateHoldTapNow();
  }

  /// Activates this press's hold side now, by timer or by interruption.
  ///
  /// Returns whether the hold activated.
  bool _activateHoldTapNow() {
    if (!_isPressed || _suppressNextTap || _pressInvalidated || _keyUpEmitted) {
      return false;
    }
    final action = binding.action;
    if (action is! HoldTapAction || _holdTapActivated) return false;

    _cancelHoldTapTimer();
    _holdTapActivated = true;
    _suppressNextTap = true;
    _stopRepeat();
    _host?.removePressPopup();
    if (!_isDevicePress) _perform(KeyboardFeedbackType.longPress);
    runtime.activateHold(binding, action.hold, slotId: slotId);
    return true;
  }

  /// Activates the hold side because another key was pressed first.
  ///
  /// Only [HoldTapFlavor.holdPreferred] keys decide this way; the owner
  /// calls it before the interrupting press starts, so the new press
  /// resolves under the held layer or modifier.
  bool tryActivateHoldTapOnInterrupt() {
    final action = binding.action;
    if (action is! HoldTapAction ||
        action.flavor != HoldTapFlavor.holdPreferred) {
      return false;
    }
    return _activateHoldTapNow();
  }

  void _attachBehaviorRecord() {
    final record = runtime.behaviorRecordForBinding(binding);
    if (record == null) return;
    record.feedback ??= _feedback;
    record.onPreviewChanged = _onBehaviorPreviewChanged;
  }

  void _onBehaviorPreviewChanged() {
    _host?.updateVisuals();
    final preview = runtime.behaviorPreviewForBinding(binding);
    if (preview != null) {
      _host?.showPressPopup(alternate: preview);
    } else if (_pressPopupShown) {
      _host?.showPressPopup();
    } else {
      _host?.removePressPopup();
    }
  }

  /// Delivers this press's release to its behaviour through the release
  /// below, which reports the physical key-up after it.
  void _finishBehaviorRelease() {
    _suppressNextTap = true;
    _stopRepeat();
    _host?.removePressPopup();
    _isPressed = false;
    _host?.updateVisuals();
    _releaseOnce();
  }

  void _handleTapCancel() {
    if (!_isPressed) return;
    _suppressNextTap = true;
    _cancelHoldTapTimer();
    _isPressed = false;
    _isLongPressing = false;
    _defaultAlternateActive = false;
    _slideAlternateEngaged = false;
    _highlightedAlternateIndex = -1;
    _host?.updateVisuals();
    _cleanup();
    if (_holdTapActivated) {
      final action = binding.action;
      if (action is HoldTapAction) {
        runtime.releaseHold(binding, action.hold, slotId: slotId);
      }
      _holdTapActivated = false;
    }
    _releaseOnce();
  }

  /// Whether a downward slide may pick [defaultAlternate] on this press.
  ///
  /// Keys that already own the downward drag keep it: Backspace word swipe,
  /// the spacebar trackpad, hold-taps, momentary layers and repeating keys.
  bool get _canSlideToDefaultAlternate {
    if (_isDevicePress && !_isTextDevicePress) return false;
    if (!_enableAlternateSlide || _pressInvalidated) return false;
    if (alternates.isEmpty) return false;
    final action = binding.action;
    if (action is SpaceAction ||
        action is BackspaceAction ||
        action is HoldTapAction ||
        action is BehaviorAction ||
        action is LayerMomentaryAction) {
      return false;
    }
    return !_supportsRepeat;
  }

  /// Shows or hides the default alternate as the finger crosses the
  /// threshold, measured downwards in the key's own frame.
  void _updateDefaultAlternate(Offset framePosition) {
    if (!_canSlideToDefaultAlternate) {
      _slideProgress = 0;
      if (_defaultAlternateActive) _setDefaultAlternateActive(false);
      return;
    }
    final start = _pressStartPosition;
    if (start == null) return;
    final distance = (framePosition.dy - start.dy) / (_host?.scaleFactor ?? 1);
    final active = distance > _alternateSlideThreshold;
    final progress = active
        ? 1.0
        : ((distance - _slideSlack) / (_alternateSlideThreshold - _slideSlack))
              .clamp(0.0, 0.99);
    final hasMoved = progress != _slideProgress;
    _slideProgress = progress;
    if (active != _defaultAlternateActive) {
      _setDefaultAlternateActive(active);
    } else if (hasMoved) {
      _host?.updateVisuals();
    }
  }

  void _setDefaultAlternateActive(bool active) {
    _defaultAlternateActive = active;
    if (active) _slideAlternateEngaged = true;
    _highlightedAlternateIndex = active ? 0 : -1;
    _host?.updateVisuals();
    if (_pressPopupShown) {
      _host?.showPressPopup(alternate: active ? defaultAlternate : null);
    }
    if (active) _perform(KeyboardFeedbackType.alternateHover);
  }

  /// Releases a press that code started, as its lift would.
  ///
  /// The press taps on release, through the same paths a pointer lift
  /// takes: a behaviour hears its release, a typed hold-tap taps, a
  /// hold whose term passed releases its hold, and a device key
  /// completes its press. A press still deferred by a behaviour taps
  /// when the deferring behaviour finishes. There is no pointer, so
  /// no slide, swipe or trackpad is in play, and the repeat timer
  /// stops here rather than at its next tick.
  void releaseFromCode() {
    if (_isBufferedByCombo) {
      runtime.comboEngine.bufferedCodeRelease(this);
      return;
    }
    if (_isComboOwned) {
      runtime.comboEngine.ownedKeyReleased(this);
      return;
    }
    if (_keyUpEmitted) return;
    _stopRepeat();
    if (_isDeferralPending) {
      _tapWhileDeferred = true;
      _pointerUpWhileDeferred = false;
      removePointer(pointer);
      return;
    }
    removePointer(pointer);
    if (_isDevicePress) {
      if (_holdTapActivated) {
        _finishHoldTapRelease();
        return;
      }
      final action = binding.action;
      if (action is HoldTapAction) {
        _cancelHoldTapTimer();
        _cleanup();
        _isPressed = false;
        runtime.tapBindingForOutput(binding);
        _releaseOnce();
        return;
      }
      _cleanup();
      _isPressed = false;
      _host?.updateVisuals();
      if (!_bypassesRecognizers) {
        runtime.tapBinding(binding);
      } else {
        runtime.completeDevicePress(binding);
      }
      _releaseOnce();
      return;
    }
    if (_behaviorStarted) {
      _finishBehaviorRelease();
      return;
    }
    if (_holdTapActivated) {
      _finishHoldTapRelease();
      return;
    }
    _cancelHoldTapTimer();
    _host?.removePressPopup();
    _isPressed = false;
    _host?.updateVisuals();
    runtime.tapBinding(binding);
    _releaseOnce();
  }

  /// Ends a group-managed press whose last touch left its member.
  ///
  /// A normal end is the release its lift would give, through
  /// [releaseFromCode]: a tap, a completed device press, a behaviour's
  /// release or a hold-tap's tap or hold release. A press its key no
  /// longer means (invalidated by a layer or keymap change) or one ended
  /// by a pointer cancel gets no tap, exactly as its lift or cancel
  /// would leave it, but still exactly one release.
  void endGroupPress({required bool isNormalRelease, bool isCancel = false}) {
    if (_isBufferedByCombo) {
      runtime.comboEngine.bufferedGroupRelease(
        this,
        isNormalRelease: isNormalRelease,
        isCancel: isCancel,
      );
      return;
    }
    if (_isComboOwned) {
      runtime.comboEngine.ownedKeyReleased(this);
      return;
    }
    if (_keyUpEmitted) return;
    if (isNormalRelease && !_pressInvalidated && !_suppressedByScroll) {
      releaseFromCode();
      return;
    }
    if (_isDeferralPending) {
      _cancelDeferredStart();
      return;
    }
    _suppressNextTap = true;
    _cancelHoldTapTimer();
    _stopRepeat();
    _removeAlternatePopup();
    _host?.removePressPopup();
    _isLongPressing = false;
    _defaultAlternateActive = false;
    _slideAlternateEngaged = false;
    _highlightedAlternateIndex = -1;
    if (_isSpacebarTrackpad) {
      _isSpacebarTrackpad = false;
      _spacebarTracker.reset();
      _lastMoveTimestamp = null;
    }
    if (_backspaceTracker.isActivated) _backspaceTracker.reset();
    _isPressed = false;
    _host?.updateVisuals();
    if (_behaviorStarted && isCancel) {
      runtime.cancelBehaviorPress(binding);
    }
    if (_holdTapActivated) {
      _holdTapActivated = false;
      final action = binding.action;
      if (action is HoldTapAction) {
        runtime.releaseHold(binding, action.hold, slotId: slotId);
      }
    } else if (_isDevicePress && !isCancel && _bypassesRecognizers) {
      runtime.completeDevicePress(binding);
    }
    _releaseOnce(force: true);
  }

  /// The tap recognizer resolved this press.
  void handleTap() => _atTouch(_handleTap);

  void _handleTap() {
    if (_isBufferedByCombo) {
      runtime.comboEngine.bufferedTap(this);
      return;
    }
    // An activated combo owns this press: it runs its own binding.
    if (_isComboOwned) return;
    // A press already ended, by a replay or a release, gets no second tap.
    if (_keyUpEmitted) return;
    // A group coordinator ends a managed press on the lift or the roll
    // away, through releaseFromCode; the recognizer must not also tap.
    if (isGroupTouchManaged) return;
    if (_isSpacebarTrackpad) return;
    if (_isLongPressing) return;
    if (_holdTapActivated) return;
    if (_suppressNextTap) return;
    if (_pressInvalidated) return;
    if (_behaviorStarted) {
      if (_isDeferralPending) {
        _tapWhileDeferred = true;
      } else {
        _releaseOnce();
      }
      return;
    }
    _cancelHoldTapTimer();
    final alternate = _defaultAlternateActive ? defaultAlternate : null;
    if (alternate != null) {
      runtime.tapBinding(binding, alternate: alternate);
    } else {
      runtime.tapBinding(binding);
    }
    _releaseOnce();
  }

  /// The long-press recognizer started.
  void handleLongPressStart() {
    // A combo owns this key, or still waits on it: its own long press is not
    // the key's to run.
    if (_isBufferedByCombo || _isComboOwned) return;
    if (_isDevicePress && !_isTextDevicePress) return;
    final action = binding.action;
    if (_suppressNextTap || _pressInvalidated || _keyUpEmitted) return;
    if (action is HoldTapAction) return;
    if (_behaviorStarted || _isDeferralPending) return;
    if (action is SpaceAction) {
      if (onSpacebarLongPress?.call() ?? false) {
        _perform(KeyboardFeedbackType.longPress);
        invalidate();
      }
      return;
    }
    _defaultAlternateActive = false;
    _slideAlternateEngaged = false;

    _perform(KeyboardFeedbackType.longPress);

    if (action is BackspaceAction) {
      _host?.removePressPopup();
      return;
    }

    // No alternates popup inside a roll or chord group: the finger
    // staying still is a hold, and the repeat scheduler still runs.
    if (isGroupTouchManaged || alternates.isEmpty) return;

    _stopRepeat();
    _host?.removePressPopup();

    _isLongPressing = true;
    _highlightedAlternateIndex = 0;
    _host?.updateVisuals();

    _showAlternatePopup();
  }

  /// The finger moved during a long press.
  void handleLongPressMoveUpdate(Offset globalPosition) {
    if (_isBufferedByCombo || _isComboOwned) return;
    final host = _host;
    if (host == null) return;
    if (_suppressNextTap) return;
    if (_isSpacebarTrackpad || _holdTapActivated) return;
    if (!_isLongPressing) return;

    if (!host.hasAlternatePopup(binding)) {
      _isLongPressing = false;
      _highlightedAlternateIndex = -1;
      _host?.updateVisuals();
      _pressInvalidated = true;
      _activePopupGeometry = null;
      return;
    }

    final localPosition = host.keycapLocalPosition(globalPosition);
    if (localPosition == null) return;

    final geometry = _activePopupGeometry;
    if (geometry == null) return;

    final index = geometry.computeHighlightedIndex(
      localPosition,
      current: _highlightedAlternateIndex,
    );
    if (index != _highlightedAlternateIndex) {
      _highlightedAlternateIndex = index;
      _host?.updateVisuals();
      _host?.updateAlternateHighlight(binding, index);
      _perform(KeyboardFeedbackType.alternateHover);
    }
  }

  /// The long-press recognizer ended.
  void handleLongPressEnd() => _atTouch(_handleLongPressEnd);

  void _handleLongPressEnd() {
    if (_isBufferedByCombo || _isComboOwned) return;
    if (_bypassesRecognizers) return;
    // The group coordinator ends a managed press on the lift.
    if (isGroupTouchManaged) return;
    if (_behaviorStarted) {
      _releaseOnce();
      return;
    }
    _defaultAlternateActive = false;
    _slideAlternateEngaged = false;
    if (_suppressNextTap || _keyUpEmitted) {
      _isPressed = false;
      _isLongPressing = false;
      _highlightedAlternateIndex = -1;
      _host?.updateVisuals();
      _removeAlternatePopup();
      _releaseOnce();
      return;
    }
    if (!_isLongPressing) {
      if (!_pressInvalidated) _finishSlowPress();
      _releaseOnce();
      return;
    }

    final selectedAlternate =
        _highlightedAlternateIndex >= 0 &&
            _highlightedAlternateIndex < alternates.length
        ? alternates[_highlightedAlternateIndex]
        : null;

    final host = _host;
    final popupStolen =
        _isLongPressing && host != null && !host.hasAlternatePopup(binding);

    final activatePrimary =
        binding.shouldTypeKeyOnReleaseWithoutMoving &&
        !_movedBeyondSlop &&
        _highlightedAlternateIndex == 0;

    if (selectedAlternate != null &&
        !popupStolen &&
        !_suppressNextTap &&
        !_pressInvalidated) {
      runtime.tapBinding(
        binding,
        alternate: activatePrimary ? null : selectedAlternate,
      );
    }
    _releaseOnce();

    _isPressed = false;
    _isLongPressing = false;
    _highlightedAlternateIndex = -1;
    _host?.updateVisuals();
    _removeAlternatePopup();
  }

  /// Ends a press that outlasted the long press without opening alternates.
  ///
  /// However slow, it is still a tap of its key, unless holding the key did
  /// something already.
  void _finishSlowPress() {
    final action = binding.action;
    switch (action) {
      // Its long press is an action of its own, which the host runs.
      case CustomAction():
        if (!_hasRepeated) runtime.longPressBinding(binding);
      // Held, it was a plain modifier.
      case OneShotModifierAction():
        runtime.longPressBinding(binding);
      case LayerMomentaryAction() || TransparentAction() || NoopAction():
        break;
      case ShiftAction() when runtime.isShiftHoldFinished:
        break;
      // Holding it is how the cursor starts to move.
      case SpaceAction() when _enableSpacebarTrackpad:
        break;
      case SpaceAction() ||
          BackspaceAction() ||
          ShiftAction() ||
          CapsLockAction() ||
          ModifierAction() ||
          HoldTapAction() ||
          LayerToAction() ||
          LayerToggleAction() ||
          LayerStickyAction():
        if (!_hasRepeated) runtime.tapBinding(binding);
      case _:
        if (_hasRepeated) break;
        runtime.longPressBinding(binding);
        runtime.tapBinding(binding);
    }
  }

  void _showAlternatePopup() {
    final host = _host;
    if (host == null) return;
    final keycap = host.keycapGlobalRect;
    if (keycap == null) return;
    final popupHost = host.popupHostSpace;
    final theme = host.theme;
    final orientation =
        binding.alternatePopupOrientation ?? host.alternatePopupOrientation;

    _activePopupGeometry = PopupGeometry(
      keySize: keycap.size,
      keyGlobalOffset: keycap.topLeft - popupHost.origin,
      screenWidth: popupHost.size.width,
      screenHeight: popupHost.size.height,
      itemCount: alternates.length,
      scaleFactor: host.scaleFactor,
      topInset: popupHost.topInset,
      gapAboveKey: theme.popup?.gapAboveKey ?? PopupGeometry.defaultGap,
      orientation: orientation,
      itemScale: theme.popup?.itemScale ?? PopupGeometry.defaultItemScale,
      minItemSize: theme.popup?.minItemSize ?? PopupGeometry.defaultMinItemSize,
      padding: theme.popup?.padding ?? PopupGeometry.defaultPadding,
      screenMargin:
          theme.popup?.screenMargin ?? PopupGeometry.defaultScreenMargin,
    );

    host.showAlternatePopup(
      owner: binding,
      alternates: alternates,
      highlightedIndex: _highlightedAlternateIndex,
      theme: theme,
      offset: keycap.topLeft,
      size: keycap.size,
      scaleFactor: host.scaleFactor,
      isUpperCase: host.isUpperCase,
      enableFocusNavigation: host.enableFocusNavigation,
      orientation: orientation,
    );
  }

  void _removeAlternatePopup() {
    _activePopupGeometry = null;
    _host?.hideAlternatePopup(binding);
  }

  void _startRepeat() {
    if (!_supportsRepeat) return;
    _repeatScheduler ??= KeyRepeatScheduler(
      controller.repeatConfig,
      _onRepeatTick,
    );
    _repeatScheduler!.start();
  }

  bool get _supportsRepeat {
    if (_bypassesRecognizers) return false;
    final action = binding.action;
    if (action is SpaceAction) return !_enableSpacebarTrackpad;
    if (action is CustomAction && action.isRepeatable) return true;
    return action is BackspaceAction ||
        action is ArrowLeftAction ||
        action is ArrowRightAction ||
        action is ArrowUpAction ||
        action is ArrowDownAction ||
        action is PageUpAction ||
        action is PageDownAction;
  }

  void _onRepeatTick() {
    final scheduler = _repeatScheduler;
    if (scheduler == null || _pressInvalidated || _keyUpEmitted) {
      _stopRepeat();
      return;
    }
    _hasRepeated = true;
    runtime.repeatBinding(binding);
    if (scheduler.tickCount % 3 == 0) {
      _perform(KeyboardFeedbackType.repeat);
    }
  }

  void _stopRepeat() {
    _repeatScheduler?.stop();
  }

  double _normalizedDelta(double frameDeltaX, PointerEvent event) {
    final previous = _lastMoveTimestamp;
    _lastMoveTimestamp = event.timeStamp;
    return normalizeTrackpadDeltaTo60Hz(
      deltaX: frameDeltaX,
      sinceLastMove: previous == null ? null : event.timeStamp - previous,
    );
  }

  /// Whether [framePosition] has left the key: the bounds captured at
  /// pointer-down, expanded a little, in the key's own frame. Without
  /// captured bounds the host's upright keycap rectangle is used, as
  /// before.
  bool _isPointerOutsideKey(Offset framePosition, Offset globalPosition) {
    final host = _host;
    final margin = 8.0 * (host?.scaleFactor ?? 1);
    final bounds = _boundsAtDown;
    if (bounds != null) {
      return !Rect.fromLTRB(
        bounds.left - margin,
        bounds.top - margin,
        bounds.right + margin,
        bounds.bottom + margin,
      ).contains(framePosition);
    }
    final keycap = host?.keycapGlobalRect;
    if (keycap == null) return false;
    return !Rect.fromLTRB(
      keycap.left - margin,
      keycap.top - margin,
      keycap.right + margin,
      keycap.bottom + margin,
    ).contains(globalPosition);
  }

  void _cancelPressFromDragOff() {
    if (_behaviorStarted) runtime.cancelBehaviorPress(binding);
    _suppressNextTap = true;
    _cancelHoldTapTimer();
    _stopRepeat();
    _host?.removePressPopup();
    _isPressed = false;
    _host?.updateVisuals();
    _releaseOnce(force: true);
  }

  void _cleanup() {
    _cancelHoldTapTimer();
    _stopRepeat();
    _removeAlternatePopup();
    _activePopupGeometry = null;
    _defaultAlternateActive = false;
    _slideAlternateEngaged = false;
    _pressPopupShown = false;
    _host?.removePressPopup();
  }

  void _finishHoldTapRelease() {
    _cleanup();
    _isPressed = false;
    _host?.updateVisuals();
    _holdTapActivated = false;
    final action = binding.action;
    if (action is HoldTapAction) {
      runtime.releaseHold(binding, action.hold, slotId: slotId);
    }
    _releaseOnce();
  }

  void _handleDevicePointerUp() {
    if (_releaseRequested) {
      _cleanup();
      _releaseOnce();
      return;
    }
    if (_holdTapActivated) {
      _finishHoldTapRelease();
      return;
    }
    final action = binding.action;
    if (action is HoldTapAction) {
      _cancelHoldTapTimer();
      _cleanup();
      _isPressed = false;
      _host?.updateVisuals();
      runtime.tapBindingForOutput(binding);
      _releaseOnce();
      return;
    }
    if (!_bypassesRecognizers) {
      // Both output: the text tap still runs on the recognizer, and the
      // deferred key up releases the device.
      _deferKeyUpFromPointerUp();
      return;
    }
    _cleanup();
    _isPressed = false;
    _host?.updateVisuals();
    runtime.completeDevicePress(binding);
    _releaseOnce();
  }
}

/// Whether a press that started on [first] still means the same on [second].
///
/// Rebuilt keymaps create new but equivalent bindings, especially with
/// builder closures, so identity would drop presses that are still valid.
bool _isSamePress(KeyBinding first, KeyBinding second) {
  if (identical(first, second)) return true;
  if (first.action != second.action ||
      first.shiftedAction != second.shiftedAction ||
      first.shouldTypeKeyOnReleaseWithoutMoving !=
          second.shouldTypeKeyOnReleaseWithoutMoving ||
      first.enableBackspaceWordSwipe != second.enableBackspaceWordSwipe ||
      first.alternatePopupOrientation != second.alternatePopupOrientation ||
      first.alternates.length != second.alternates.length) {
    return false;
  }
  for (var i = 0; i < first.alternates.length; i++) {
    if (first.alternates[i].action != second.alternates[i].action) return false;
  }
  return true;
}
