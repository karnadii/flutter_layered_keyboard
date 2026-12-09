import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show Rect;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';

import '../controller/layered_keyboard_controller.dart';
import '../feedback/keyboard_feedback.dart';
import '../models/key_binding.dart';
import '../models/keyboard_action.dart';
import '../models/keyboard_region.dart';
import '../models/keyboard_region_event.dart';
import '../models/radial_menu_item.dart';
import '../popup/radial_menu_geometry.dart';
import 'key_repeat_scheduler.dart';
import 'region_direction.dart';

/// What a [RegionPressSession] may ask of the region widget that started it.
///
/// The widget answers while it is mounted. A session that outlives its widget
/// keeps working without one: it only needs the controller it captured.
abstract interface class RegionPressHost {
  /// Whether the region widget is still in the tree.
  bool get isAttached;

  /// Rebuilds the region for the session's visual state.
  void updateVisuals();
}

/// What a held region shows, for the widget that draws it.
///
/// A session exposes the state of its region kind through
/// [RegionPressSession.visuals]. Fields that a kind does not use keep their
/// defaults.
@immutable
class RegionPressVisuals {
  /// Creates an empty visual state.
  const RegionPressVisuals({
    this.vector = Offset.zero,
    this.direction,
    this.downPosition,
    this.isCenterPressed = false,
    this.isRadialMenuOpen = false,
    this.highlightedRadialItem = -1,
  });

  /// The joystick vector, normalised to the inscribed circle and clamped.
  final Offset vector;

  /// The active direction of a directional region.
  final RegionDirection? direction;

  /// Where the finger went down, in global coordinates.
  final Offset? downPosition;

  /// Whether the centre button of a D-pad is pressed.
  final bool isCenterPressed;

  /// Whether a radial menu is open for this sequence.
  final bool isRadialMenuOpen;

  /// The radial menu item under the finger, or -1.
  final int highlightedRadialItem;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is RegionPressVisuals &&
          other.vector == vector &&
          other.direction == direction &&
          other.downPosition == downPosition &&
          other.isCenterPressed == isCenterPressed &&
          other.isRadialMenuOpen == isRadialMenuOpen &&
          other.highlightedRadialItem == highlightedRadialItem;

  @override
  int get hashCode => Object.hash(
    vector,
    direction,
    downPosition,
    isCenterPressed,
    isRadialMenuOpen,
    highlightedRadialItem,
  );
}

/// The behaviour of one region kind during a touch sequence.
///
/// One instance is chosen from the sealed [KeyboardRegion] at pointer-down.
/// The session owns the pointers and the single end event; a behaviour only
/// reacts to them, so every kind keeps the same ownership guarantees.
abstract class _RegionPressBehaviour {
  const _RegionPressBehaviour();

  /// The behaviour of [region], as one switch over every region kind.
  factory _RegionPressBehaviour.forRegion(KeyboardRegion region) =>
      switch (region) {
        TrackpadRegion() => const _TrackpadBehaviour(),
        JoystickRegion() => _JoystickBehaviour(),
        PointingStickRegion() => _PointingStickBehaviour(),
        DPadRegion() => _DPadBehaviour(),
        RadialMenuRegion() => _RadialMenuBehaviour(),
      };

  void start(RegionPressSession session, Offset position) {}

  void addPointer(RegionPressSession session, int pointer, Offset position) {}

  void move(RegionPressSession session, PointerEvent event) {}

  /// The last pointer lifted.
  ///
  /// [isTap] is true when the fingers stayed within the touch slop and the
  /// region widget was still attached. [maxPointers] is the most fingers the
  /// sequence held at once.
  void lift(
    RegionPressSession session, {
    required bool isTap,
    required int maxPointers,
  }) {}

  void cancel(RegionPressSession session) {}

  /// The region widget is gone.
  void detach(RegionPressSession session) {}

  /// Releases everything the behaviour owns. Called once per sequence, from
  /// the session's end, and safe to call again.
  void finish(RegionPressSession session) {}

  /// What the region widget draws.
  RegionPressVisuals get visuals => const RegionPressVisuals();
}

void _performFeedback(
  RegionPressSession session,
  KeyboardFeedbackType type,
  KeyBinding key,
) {
  session.feedback.perform(type, key: key);
}

/// Movement, taps and two-finger scrolling of a trackpad.
class _TrackpadBehaviour extends _RegionPressBehaviour {
  const _TrackpadBehaviour();

  @override
  void move(RegionPressSession session, PointerEvent event) {
    final count = session.pointerCount;
    if (count >= 2) {
      // Resting fingers jitter by a pixel or two, so only movement past the
      // touch slop turns a two-finger tap into a scroll.
      session.controller.emitRegionEvent(
        TrackpadScrollEvent(
          regionId: session.regionId,
          delta: event.delta / count.toDouble(),
        ),
      );
    } else {
      session.controller.emitRegionEvent(
        TrackpadMoveEvent(regionId: session.regionId, delta: event.delta),
      );
    }
  }

  @override
  void lift(
    RegionPressSession session, {
    required bool isTap,
    required int maxPointers,
  }) {
    if (!isTap) return;
    if (maxPointers == 1) {
      session.controller.emitRegionEvent(
        TrackpadTapEvent(regionId: session.regionId),
      );
    } else if (maxPointers == 2) {
      session.controller.emitRegionEvent(
        TrackpadTwoFingerTapEvent(regionId: session.regionId),
      );
    }
  }
}

/// A vector from the region's centre, reported as joystick events.
class _JoystickBehaviour extends _RegionPressBehaviour {
  _JoystickBehaviour();

  Offset _vector = Offset.zero;

  @override
  void start(RegionPressSession session, Offset position) {
    _report(session, _vectorAt(session, position));
  }

  @override
  void move(RegionPressSession session, PointerEvent event) {
    if (event.pointer != session.pointer) return;
    _report(session, _vectorAt(session, event.position));
  }

  @override
  void finish(RegionPressSession session) {
    _report(session, Offset.zero);
  }

  Offset _vectorAt(RegionPressSession session, Offset position) {
    final bounds = session.regionRect;
    final radius = math.min(bounds.width, bounds.height) / 2;
    if (radius <= 0) return Offset.zero;
    var vector = (position - bounds.center) / radius;
    final length = vector.distance;
    final deadZone = switch (session.region) {
      JoystickRegion(:final deadZone) => deadZone,
      _ => 0.0,
    };
    if (length <= deadZone) return Offset.zero;
    if (length > 1) vector = vector / length;
    return vector;
  }

  void _report(RegionPressSession session, Offset vector) {
    if (vector == _vector) return;
    _vector = vector;
    session.controller.emitRegionEvent(
      JoystickMoveEvent(regionId: session.regionId, vector: vector),
    );
    session.requestVisuals();
  }

  @override
  RegionPressVisuals get visuals => RegionPressVisuals(vector: _vector);
}

/// A small stick that types repeating arrows while held.
class _PointingStickBehaviour extends _RegionPressBehaviour {
  _PointingStickBehaviour();

  Offset? _downPosition;
  Offset? _pointerPosition;
  RegionDirection? _direction;
  Timer? _timer;
  int _repeatCount = 0;
  bool _isDimmed = false;

  PointingStickRegion get _region => _regionOf();

  PointingStickRegion _regionOf() {
    final session = _session;
    final region = session?.region;
    return region is PointingStickRegion ? region : const PointingStickRegion();
  }

  RegionPressSession? _session;

  @override
  void start(RegionPressSession session, Offset position) {
    _session = session;
    _downPosition = position;
    _pointerPosition = position;
    if (!_isDimmed) {
      _isDimmed = true;
      session.controller.incrementDimmedPopupCount();
    }
  }

  @override
  void addPointer(RegionPressSession session, int pointer, Offset position) {
    if (pointer != session.pointer) return;
    _pointerPosition = position;
    session.requestVisuals();
  }

  @override
  void move(RegionPressSession session, PointerEvent event) {
    if (event.pointer != session.pointer) return;
    final down = _downPosition;
    if (down == null) return;
    _pointerPosition = event.position;
    final offset = event.position - down;
    final distance = offset.distance;
    final region = _region;
    final scale = session.scaleFactor;
    final direction = distance <= region.deadZone * scale
        ? null
        : RegionDirection.sectorOf(offset);

    if (direction != _direction) {
      _direction = direction;
      _stopRepeat();
      _repeatCount = 0;
      if (direction != null) {
        session.controller.tapKey(direction.binding);
        _performFeedback(
          session,
          KeyboardFeedbackType.press,
          direction.binding,
        );
        _scheduleRepeat(session, distance);
      }
    }
    session.requestVisuals();
  }

  void _scheduleRepeat(RegionPressSession session, double distance) {
    final interval = _intervalFor(_region, distance, session.scaleFactor);
    _timer = Timer(interval, () => _tick(session));
  }

  void _tick(RegionPressSession session) {
    final direction = _direction;
    if (direction == null || session.isEnded) return;
    session.controller.repeatKey(direction.binding);
    _repeatCount++;
    if (_repeatCount % 3 == 0) {
      _performFeedback(session, KeyboardFeedbackType.repeat, direction.binding);
    }
    final position = _pointerPosition;
    final down = _downPosition;
    final distance = position == null || down == null
        ? 0.0
        : (position - down).distance;
    _scheduleRepeat(session, distance);
  }

  static Duration _intervalFor(
    PointingStickRegion region,
    double distance,
    double scale,
  ) {
    Duration positive(Duration interval) =>
        interval > Duration.zero ? interval : const Duration(microseconds: 1);
    final slow = region.slowDistance * scale;
    final fast = region.fastDistance * scale;
    if (distance <= slow) return positive(region.slowInterval);
    if (distance >= fast) return positive(region.fastInterval);
    // An invalid option pair in a release build would divide by zero.
    if (fast <= slow) return positive(region.fastInterval);
    final t = (distance - slow) / (fast - slow);
    final micros =
        region.slowInterval.inMicroseconds +
        (region.fastInterval.inMicroseconds -
                region.slowInterval.inMicroseconds) *
            t;
    return Duration(microseconds: math.max(1, micros.round()));
  }

  void _stopRepeat() {
    _timer?.cancel();
    _timer = null;
  }

  void _releaseDim() {
    final session = _session;
    if (!_isDimmed) return;
    _isDimmed = false;
    final controller = session?.controller;
    if (controller == null) return;
    // A region can be removed while the tree is locked, so the count is
    // released after the frame, as an alternates popup does.
    SchedulerBinding.instance.addPostFrameCallback(
      (_) => controller.decrementDimmedPopupCount(),
    );
  }

  @override
  void lift(
    RegionPressSession session, {
    required bool isTap,
    required int maxPointers,
  }) {
    _stopRepeat();
    _direction = null;
  }

  @override
  void cancel(RegionPressSession session) {
    _stopRepeat();
    _direction = null;
  }

  @override
  void detach(RegionPressSession session) {
    _stopRepeat();
    _releaseDim();
    _direction = null;
  }

  @override
  void finish(RegionPressSession session) {
    _stopRepeat();
    _releaseDim();
    _direction = null;
    _session = null;
  }

  @override
  RegionPressVisuals get visuals =>
      RegionPressVisuals(direction: _direction, downPosition: _downPosition);
}

/// Four sectors and an optional centre button, typing repeated arrows.
class _DPadBehaviour extends _RegionPressBehaviour {
  _DPadBehaviour();

  RegionDirection? _direction;
  bool _isCenterPressed = false;
  KeyRepeatScheduler? _scheduler;

  DPadRegion get _region {
    final region = _session?.region;
    return region is DPadRegion ? region : const DPadRegion();
  }

  RegionPressSession? _session;

  @override
  void start(RegionPressSession session, Offset position) {
    _session = session;
    _update(session, position);
  }

  @override
  void addPointer(RegionPressSession session, int pointer, Offset position) {
    if (pointer != session.pointer) return;
    _update(session, position);
  }

  @override
  void move(RegionPressSession session, PointerEvent event) {
    if (event.pointer != session.pointer) return;
    _update(session, event.position);
  }

  void _update(RegionPressSession session, Offset position) {
    final region = _region;
    final bounds = session.regionRect;
    final radius = math.min(bounds.width, bounds.height) / 2;
    final offset = position - bounds.center;
    final inCenter =
        region.centerAction != null &&
        radius > 0 &&
        offset.distance <= region.centerRadius * radius;
    final direction = inCenter ? null : RegionDirection.sectorOf(offset);

    if (direction == _direction && inCenter == _isCenterPressed) return;
    _direction = direction;
    _isCenterPressed = inCenter;
    _stopRepeat();

    if (direction != null) {
      session.controller.tapKey(direction.binding);
      _performFeedback(session, KeyboardFeedbackType.press, direction.binding);
      _startRepeat(session, direction);
    }
    session.requestVisuals();
  }

  void _startRepeat(RegionPressSession session, RegionDirection direction) {
    late final KeyRepeatScheduler scheduler;
    scheduler = KeyRepeatScheduler(session.controller.repeatConfig, () {
      if (session.isEnded || _direction != direction) return;
      session.controller.repeatKey(direction.binding);
      if (scheduler.tickCount % 3 == 0) {
        _performFeedback(
          session,
          KeyboardFeedbackType.repeat,
          direction.binding,
        );
      }
    });
    _scheduler = scheduler;
    scheduler.start();
  }

  void _stopRepeat() {
    _scheduler?.stop();
    _scheduler = null;
  }

  @override
  void lift(
    RegionPressSession session, {
    required bool isTap,
    required int maxPointers,
  }) {
    _stopRepeat();
    final action = _region.centerAction;
    if (_isCenterPressed && action != null) {
      final key = KeyBinding(action: action, label: action.defaultLabel);
      session.controller.tapKey(key);
      _performFeedback(session, KeyboardFeedbackType.press, key);
    }
    _direction = null;
    _isCenterPressed = false;
  }

  @override
  void cancel(RegionPressSession session) {
    _stopRepeat();
    _direction = null;
    _isCenterPressed = false;
  }

  @override
  void detach(RegionPressSession session) {
    _stopRepeat();
    _direction = null;
    _isCenterPressed = false;
  }

  @override
  void finish(RegionPressSession session) {
    _stopRepeat();
    _session = null;
  }

  @override
  RegionPressVisuals get visuals => RegionPressVisuals(
    direction: _isCenterPressed ? null : _direction,
    isCenterPressed: _isCenterPressed,
  );
}

/// An arc of actions that a flick, drag or hold opens.
class _RadialMenuBehaviour extends _RegionPressBehaviour {
  _RadialMenuBehaviour();

  RadialMenuRegion? _menu;
  Offset? _downPosition;
  Offset? _pointerPosition;
  Timer? _holdTimer;
  bool _isOpen = false;
  int _highlightedIndex = -1;
  bool _isDimmed = false;

  @override
  void start(RegionPressSession session, Offset position) {
    final region = session.region;
    if (region is! RadialMenuRegion) return;
    _menu = region;
    _downPosition = position;
    _pointerPosition = position;
    _holdTimer = Timer(session.longPressDuration, () {
      _holdTimer = null;
      if (session.isEnded || _isOpen) return;
      _open(session);
      session.requestVisuals();
    });
  }

  @override
  void move(RegionPressSession session, PointerEvent event) {
    if (event.pointer != session.pointer) return;
    final down = _downPosition;
    final menu = _menu;
    if (down == null || menu == null) return;
    _pointerPosition = event.position;
    if (!_isOpen) {
      final threshold = menu.openThreshold * session.scaleFactor;
      if ((event.position - down).distance < threshold) return;
      _open(session);
      // The first item under the finger belongs to opening, not to a move.
      _updateHighlight(session, giveFeedback: false);
    } else {
      _updateHighlight(session);
    }
    session.requestVisuals();
  }

  void _open(RegionPressSession session) {
    _holdTimer?.cancel();
    _holdTimer = null;
    if (_isOpen) return;
    final menu = _menu;
    // An unvalidated empty menu has nothing to choose, so it stays closed.
    if (menu == null || menu.items.isEmpty) return;
    _isOpen = true;
    if (!_isDimmed) {
      _isDimmed = true;
      session.controller.incrementDimmedPopupCount();
    }
    _performFeedback(session, KeyboardFeedbackType.longPress, _menuBinding());
  }

  KeyBinding _menuBinding() {
    final menu = _menu;
    return KeyBinding(
      action: const KeyboardAction.noop(),
      label: menu?.semanticLabel ?? menu?.defaultSemanticLabel,
    );
  }

  KeyBinding _bindingFor(RadialMenuItem item) => KeyBinding(
    action: item.action,
    label: item.label,
    icon: item.icon,
    semanticLabel: item.semanticLabel,
  );

  void _updateHighlight(
    RegionPressSession session, {
    bool giveFeedback = true,
  }) {
    final menu = _menu;
    final position = _pointerPosition;
    final down = _downPosition;
    if (!_isOpen || menu == null || position == null || down == null) return;
    final geometry = RadialMenuGeometry(
      downPosition: down,
      hostRect: session.hostRect,
      topInset: session.hostTopInset,
      itemCount: menu.items.length,
      sweepAngle: menu.sweepAngle,
      radius: menu.radius * session.scaleFactor,
      itemSize: RadialMenuGeometry.itemSizeFor(session.scaleFactor),
    );
    final index = geometry.highlightedIndex(
      position,
      deadZone: menu.deadZone * session.scaleFactor,
    );
    if (index == _highlightedIndex) return;
    _highlightedIndex = index;
    if (giveFeedback && index >= 0) {
      _performFeedback(
        session,
        KeyboardFeedbackType.alternateHover,
        _bindingFor(menu.items[index]),
      );
    }
  }

  @override
  void lift(
    RegionPressSession session, {
    required bool isTap,
    required int maxPointers,
  }) {
    final menu = _menu;
    if (_isOpen &&
        menu != null &&
        _highlightedIndex >= 0 &&
        _highlightedIndex < menu.items.length) {
      final binding = _bindingFor(menu.items[_highlightedIndex]);
      session.controller.tapKey(binding);
      _performFeedback(session, KeyboardFeedbackType.press, binding);
    }
    _close(session);
  }

  @override
  void cancel(RegionPressSession session) => _close(session);

  @override
  void detach(RegionPressSession session) => _close(session);

  @override
  void finish(RegionPressSession session) {
    _close(session);
    _menu = null;
    _downPosition = null;
    _pointerPosition = null;
  }

  void _close(RegionPressSession session) {
    _holdTimer?.cancel();
    _holdTimer = null;
    _isOpen = false;
    _highlightedIndex = -1;
    _releaseDim(session);
  }

  void _releaseDim(RegionPressSession session) {
    if (!_isDimmed) return;
    _isDimmed = false;
    final controller = session.controller;
    // A region can be removed while the tree is locked, so the count is
    // released after the frame, as an alternates popup does.
    SchedulerBinding.instance.addPostFrameCallback(
      (_) => controller.decrementDimmedPopupCount(),
    );
  }

  @override
  RegionPressVisuals get visuals => RegionPressVisuals(
    downPosition: _downPosition,
    isRadialMenuOpen: _isOpen,
    highlightedRadialItem: _highlightedIndex,
  );
}

/// Everything about one touch sequence on a region, owned by the keyboard.
///
/// It is plain Dart: it holds the region id and controller captured at
/// pointer-down, the pointers that joined, and the single end event. A region
/// widget only renders it and reports input. When that widget goes away the
/// session stays with the owner, so the sequence still ends exactly once when
/// the last pointer lifts or the keyboard is disposed.
///
/// The kind-specific part lives in a [_RegionPressBehaviour] chosen once from
/// the sealed [KeyboardRegion].
class RegionPressSession {
  /// Creates the sequence started by [pointer] on [regionId].
  ///
  /// [regionRect] is the region's bounds in global coordinates, for regions
  /// that work from their centre. [scaleFactor] is the keyboard's scale, for
  /// distances that are given in logical pixels.
  RegionPressSession({
    required this.pointer,
    required this.regionId,
    required this.region,
    required this.controller,
    required RegionPressHost host,
    this.regionRect = Rect.zero,
    this.hostRect = Rect.zero,
    this.hostTopInset = 0,
    this.scaleFactor = 1,
    this.longPressDuration = const Duration(milliseconds: 300),
    this.feedback = KeyboardFeedback.none,
  }) : // The named parameter is `host`, the private field is `_host`; an
       // initializing formal would make the parameter private.
       // ignore: prefer_initializing_formals
       _host = host,
       _behaviour = _RegionPressBehaviour.forRegion(region) {
    _pointers.add(pointer);
    _downPositions[pointer] = null;
    _maxPointers = 1;
  }

  /// The pointer that started the sequence.
  final int pointer;

  /// The region the sequence started on.
  final String regionId;

  /// The region behaviour at pointer-down.
  final KeyboardRegion region;

  /// The controller the region reported to at pointer-down.
  final LayeredKeyboardController controller;

  /// The region's bounds in global coordinates at pointer-down.
  final Rect regionRect;

  /// The popup host's bounds in global coordinates at pointer-down.
  ///
  /// Radial menus keep their items inside it.
  final Rect hostRect;

  /// The top safe-area boundary of [hostRect], in global coordinates.
  final double hostTopInset;

  /// The keyboard's scale factor at pointer-down.
  final double scaleFactor;

  /// How long a region must be held to count as a long press.
  final Duration longPressDuration;

  /// What responds to the region's touches.
  final KeyboardFeedback feedback;

  /// Lets the owner forget the session after its end.
  void Function(RegionPressSession session)? onRemove;

  /// Tells the region widget that the session ended.
  void Function(RegionPressSession session)? onFinished;

  RegionPressHost? _host;
  final _RegionPressBehaviour _behaviour;
  final Set<int> _pointers = {};
  final Map<int, Offset?> _downPositions = {};
  int _maxPointers = 0;
  bool _moved = false;
  bool _detached = false;
  bool _ended = false;

  /// Whether the sequence still holds a pointer.
  bool get isHeld => !_ended && _pointers.isNotEmpty;

  /// Whether the end event was reported.
  bool get isEnded => _ended;

  /// The number of pointers held by the sequence, including the first.
  int get pointerCount => _pointers.length;

  /// The pointers held by the sequence, including the first.
  Set<int> get pointers => Set.unmodifiable(_pointers);

  /// What the region widget draws for this sequence.
  RegionPressVisuals get visuals => _behaviour.visuals;

  /// Asks the region widget to rebuild for the current [visuals].
  void requestVisuals() => _updateVisuals();

  /// Reports the beginning of the sequence at [position].
  void start(Offset position) {
    if (_ended) return;
    _downPositions[pointer] = position;
    controller.emitRegionEvent(RegionTouchStartEvent(regionId: regionId));
    _behaviour.start(this, position);
  }

  /// Adds a finger that landed on the same region.
  ///
  /// [position] is where it landed, for the touch slop of the tap.
  void addPointer(int pointer, Offset position) {
    if (_ended || !_pointers.add(pointer)) return;
    _downPositions[pointer] = position;
    _maxPointers = math.max(_maxPointers, _pointers.length);
    _behaviour.addPointer(this, pointer, position);
    _updateVisuals();
  }

  void _updateVisuals() {
    final host = _host;
    if (host != null && host.isAttached) host.updateVisuals();
  }

  /// Feeds a move of one of the sequence's pointers.
  void handlePointerMove(PointerEvent event) {
    if (_ended || !_pointers.contains(event.pointer)) return;
    final down = _downPositions[event.pointer];
    if (down != null && (event.position - down).distance > kTouchSlop) {
      _moved = true;
    }
    _behaviour.move(this, event);
  }

  /// Feeds a lift of one of the sequence's pointers.
  ///
  /// The last lift reports a tap for a region that has one, then ends the
  /// sequence.
  void handlePointerUp(PointerEvent event) {
    if (_ended || !_pointers.remove(event.pointer)) return;
    _downPositions.remove(event.pointer);
    if (_pointers.isNotEmpty) return;
    _behaviour.lift(
      this,
      isTap: !_moved && !_detached,
      maxPointers: _maxPointers,
    );
    _finish();
  }

  /// Feeds a cancel of one of the sequence's pointers.
  ///
  /// A cancelled sequence never reports a tap, but still ends once.
  void handlePointerCancel(PointerEvent event) {
    if (_ended || !_pointers.remove(event.pointer)) return;
    _downPositions.remove(event.pointer);
    if (_pointers.isNotEmpty) return;
    _behaviour.cancel(this);
    _finish();
  }

  /// The region widget is gone. Keep the sequence for its pointers.
  ///
  /// A sequence whose region disappeared reports no tap when it ends, only its
  /// end event, and releases what the region held.
  void detach() {
    _host = null;
    _detached = true;
    _behaviour.detach(this);
  }

  /// The keyboard is going away: end the sequence after the frame.
  ///
  /// Listeners cannot be notified while the tree is locked.
  void releaseForOwnerDispose() {
    _host = null;
    if (_ended) return;
    SchedulerBinding.instance
      ..addPostFrameCallback((_) => _forceEnd())
      ..ensureVisualUpdate();
  }

  void _forceEnd() {
    if (_ended) return;
    _pointers.clear();
    _finish();
  }

  void _finish() {
    if (_ended) return;
    _ended = true;
    _behaviour.finish(this);
    controller.emitRegionEvent(RegionTouchEndEvent(regionId: regionId));
    onRemove?.call(this);
    onFinished?.call(this);
  }
}
