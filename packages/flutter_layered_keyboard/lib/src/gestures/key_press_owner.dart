import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';

import '../controller/keyboard_runtime.dart';
import '../controller/layered_keyboard_controller.dart';
import '../layout/key_group.dart';
import '../layout/layout_node.dart' show KeyGroupTouch;
import '../models/keyboard_action.dart';
import 'key_press_session.dart';

/// Starts one key group's member press for [pointer] at [position], in
/// global coordinates.
///
/// Internal: a key widget registers its own starter with the owner, so
/// the group's touch coordinator can press a member the pointer reached
/// by rolling or chording, without a pointer-down of its own.
typedef GroupKeyStarter =
    KeyPressSession? Function(int pointer, Offset position);

/// The keyboard-level owner of pointer bindings.
///
/// It owns one [KeyPressSession] per pointer, so a press still has an owner
/// when its key widget is removed by a layer change, a keymap swap or a
/// relayout. `LayeredKeyboard` creates one and shares it through
/// `LayeredKeyboardScope`; a key outside a keyboard creates its own.
///
/// A pointer may hold several sessions at once only inside a key group:
/// a chord presses two neighbours with one touch, and a member held by
/// another touch keeps its press until its last touch leaves. The owner
/// coordinates those touches (`roll` and `chord`) from the groups the
/// keyboard body registers with it, moving presses between members as a
/// held touch crosses them, and ends each press exactly once as its lift
/// or its cancel would.
@internal
class KeyPressOwner {
  final Map<int, Set<KeyPressSession>> _sessionsByPointer = {};
  final Map<String, KeyPressSession> _groupSessions = {};
  final Map<String, GroupKeyStarter> _groupStarters = {};
  final Map<String, _GroupSnapshot> _groupSnapshots = {};
  final Map<int, _GroupTouch> _groupTouches = {};

  /// The session bound to [pointer], if any.
  ///
  /// Inside a chord several sessions share a pointer; the first bound is
  /// the one this returns.
  KeyPressSession? sessionFor(int pointer) {
    final sessions = _sessionsByPointer[pointer];
    if (sessions == null) return null;
    for (final session in sessions) {
      if (!session.isReleased) return session;
    }
    return sessions.isEmpty ? null : sessions.first;
  }

  /// Every held session, once per press.
  Iterable<KeyPressSession> get sessions =>
      _sessionsByPointer.values.expand((sessions) => sessions).toSet();

  List<KeyPressSession> _sessionsForPointer(int pointer) =>
      _sessionsByPointer[pointer]?.toList() ?? const [];

  /// Binds the first pointer of [session].
  ///
  /// Before the press starts, another key going down decides any
  /// undecided hold-tap whose flavor is [HoldTapFlavor.holdPreferred]
  /// in its favour, and the new press is measured against the previous
  /// one for require-prior-idle. When a hold activated, the new press
  /// re-resolves its binding by slot under the layer it just raised,
  /// so a fast two-finger chord lands on the held side.
  ///
  /// With [allowSharedPointer] the press joins the sessions [session]'s
  /// pointer already holds instead of returning the first of them: a
  /// key group starting a second member under a touch that already
  /// holds its neighbour.
  KeyPressSession bind(
    KeyPressSession session, {
    bool allowSharedPointer = false,
  }) {
    if (!allowSharedPointer) {
      final existing = sessionFor(session.pointer);
      if (existing != null && !existing.isReleased) return existing;
    }
    (_sessionsByPointer[session.pointer] ??= {}).add(session);
    session.onRemove = _remove;
    if (session.groupId != null &&
        session.isGroupTouchManaged &&
        session.slotId != null) {
      _groupSessions[session.slotId!] = session;
    }

    final runtime = KeyboardRuntime.of(session.controller);
    session.priorIdle = runtime.markKeyPressIdle();
    // A combo resolves before the press does: while it may still complete,
    // the press starts nothing, and the keys it holds never interrupt a
    // behaviour or decide a hold-tap.
    if (runtime.comboEngine.tryBuffer(session)) {
      return session;
    }

    // Unfinished behaviours hear of the new key before it resolves, as
    // hold-preferred hold-taps do below; one that defers holds this press
    // until it finishes.
    final interrupt = runtime.interruptBehaviors(
      other: session.binding,
      slotId: session.slotId,
    );
    session.markBehaviorsNotified();

    var activated = false;
    for (final held in sessions) {
      if (!identical(held, session) &&
          identical(held.controller, session.controller) &&
          held.tryActivateHoldTapOnInterrupt()) {
        activated = true;
      }
    }
    runtime.activatePendingSensorHoldTaps();
    if (runtime.applyHeldShift(session.binding)) {
      session.alternates = session.binding.resolveAlternates(
        isShifted: session.controller.isShifted,
        isShiftAutomatic: session.controller.isShiftAutomatic,
      );
    }
    if (interrupt.deferred.isNotEmpty) {
      session.deferForBehaviors(interrupt.deferred);
    }
    // A hold-tap activated above, or a behaviour that finished resolving its
    // interruption, may have changed the layers under this press, so it
    // re-resolves by slot. Re-resolving unconditionally would map a stale
    // slot from a transitioning layout onto the wrong key.
    if ((activated || interrupt.resolvedAny) && session.slotId != null) {
      final resolved = session.controller.currentLayer.bindings[session.slotId];
      if (resolved != null && !identical(resolved, session.binding)) {
        session.binding = resolved;
        session.alternates = resolved.resolveAlternates(
          isShifted: session.controller.isShifted,
          isShiftAutomatic: session.controller.isShiftAutomatic,
        );
      }
    }
    return session;
  }

  /// Binds another pointer that holds [session].
  void addPointer(int pointer, KeyPressSession session) {
    if (session.isReleased) return;
    (_sessionsByPointer[pointer] ??= {}).add(session);
    session.addPointer(pointer);
    if (session.groupId != null &&
        session.isGroupTouchManaged &&
        session.slotId != null) {
      _groupSessions[session.slotId!] = session;
    }
  }

  /// Registers [starter] as the way to press the member [slotId].
  ///
  /// Internal: a key widget registers while it is built and unregisters
  /// when it goes away.
  @internal
  void registerGroupStarter(String slotId, GroupKeyStarter starter) {
    _groupStarters[slotId] = starter;
  }

  /// Forgets the starter of [slotId] if it is still [starter].
  ///
  /// Internal: a key widget unregisters on dispose.
  @internal
  void unregisterGroupStarter(String slotId, GroupKeyStarter starter) {
    if (identical(_groupStarters[slotId], starter)) {
      _groupStarters.remove(slotId);
    }
  }

  /// Whether [groupId]'s touch rules own the presses of its members.
  ///
  /// Internal: a key widget asks when it starts a member's press.
  @internal
  bool isManagingGroup(String groupId) {
    final snapshot = _groupSnapshots[groupId];
    return snapshot != null &&
        snapshot.geometry.touch != KeyGroupTouch.independent;
  }

  /// Registers where one keyboard body's [groups] are, replacing the
  /// groups it registered before ([previousIds]), with [toLocal] mapping
  /// a global touch position into the body coordinates their geometry
  /// uses.
  ///
  /// A group whose geometry changed is no longer coordinated: its held
  /// presses go back to ending as ordinary presses on their lift, so a
  /// layer or keymap change under a held touch still gives every press
  /// exactly one release.
  ///
  /// Internal: a keyboard body registers after each layout.
  @internal
  void updateGroupGeometries(
    List<String> previousIds,
    List<KeyGroupGeometry> groups,
    Offset Function(Offset globalPosition) toLocal,
  ) {
    final live = {for (final group in groups) group.id};
    for (final groupId in previousIds) {
      if (live.contains(groupId)) continue;
      _detachGroup(groupId);
      _groupSnapshots.remove(groupId);
    }
    for (final group in groups) {
      final previous = _groupSnapshots[group.id];
      if (previous != null && previous.geometry != group) {
        _detachGroup(group.id);
      }
      _groupSnapshots[group.id] = _GroupSnapshot(group, toLocal);
    }
  }

  /// Forgets the groups [groupIds], detaching their held touches.
  ///
  /// Internal: a keyboard body unregisters when it goes away.
  @internal
  void removeGroupGeometries(Iterable<String> groupIds) {
    for (final groupId in groupIds) {
      _detachGroup(groupId);
      _groupSnapshots.remove(groupId);
    }
  }

  void _detachGroup(String groupId) {
    final snapshot = _groupSnapshots[groupId];
    final memberIds = snapshot?.geometry.memberIds ?? const <String>[];
    for (final slotId in memberIds) {
      _groupSessions.remove(slotId)?.detachFromGroupManagement();
    }
    _groupTouches.removeWhere((_, touch) => touch.groupId == groupId);
  }

  /// Registers a touch that went down on the member [routedSlotId].
  ///
  /// Called by the member's key widget after its press started. A chord
  /// band presses the neighbour too; a second finger on a member another
  /// touch holds joins that press instead of starting one.
  ///
  /// Internal: a key widget reports its pointer-downs here.
  @internal
  void groupPointerDown(PointerEvent event, String routedSlotId) {
    final routed = _groupSessions[routedSlotId];
    final groupId = routed?.groupId;
    if (routed == null || groupId == null || !isManagingGroup(groupId)) {
      return;
    }
    final snapshot = _groupSnapshots[groupId]!;
    final bodyPoint = snapshot.toLocal(event.position);
    if (!snapshot.geometry.containsGroupArea(bodyPoint)) return;
    final targets = snapshot.geometry.resolveGroupMembers(bodyPoint).toSet();
    // The hit test already chose the member for the down itself; trust
    // it when angle resolution would name another one.
    targets.add(routedSlotId);
    final touch = _GroupTouch(event.pointer, groupId, targets);
    _groupTouches[event.pointer] = touch;
    addPointer(event.pointer, routed);
    for (final slotId in targets) {
      if (slotId == routedSlotId) continue;
      _startMember(slotId, event.pointer, event.position);
    }
    // A member that could not start is not part of this touch.
    touch.memberIds.removeWhere(
      (slotId) =>
          slotId != routedSlotId &&
          (_groupSessions[slotId] == null ||
              _groupSessions[slotId]!.isReleased),
    );
  }

  KeyPressSession? _startMember(String slotId, int pointer, Offset position) {
    final held = _groupSessions[slotId];
    if (held != null && !held.isReleased) {
      addPointer(pointer, held);
      return held;
    }
    final starter = _groupStarters[slotId];
    if (starter == null) return null;
    final started = starter(pointer, position);
    if (started == null) return null;
    final bound = _groupSessions[slotId];
    if (bound != null && !bound.isReleased) {
      if (!identical(bound, started)) addPointer(pointer, bound);
      return bound;
    }
    return started;
  }

  void _handleGroupMove(
    PointerEvent event,
    _GroupTouch touch,
    _GroupSnapshot snapshot,
  ) {
    final bodyPoint = snapshot.toLocal(event.position);
    if (!snapshot.geometry.containsGroupArea(bodyPoint)) {
      // Outside the plate the last member stays pressed until the lift.
      _forwardGroupMove(event, touch);
      return;
    }
    final targets = snapshot.geometry.resolveGroupMembers(bodyPoint);
    final targetSet = targets.toSet();
    // The press that is left ends first, as a normal release, then the
    // press that is entered starts.
    for (final slotId in touch.memberIds.toList()) {
      if (!targetSet.contains(slotId)) {
        _leaveMember(touch, slotId, isCancel: false);
      }
    }
    final entered = [
      for (final slotId in targets)
        if (!touch.memberIds.contains(slotId)) slotId,
    ];
    for (final slotId in entered) {
      _startMember(slotId, touch.pointer, event.position);
    }
    touch.memberIds = {
      for (final slotId in targets)
        if (_groupSessions[slotId] != null &&
            !_groupSessions[slotId]!.isReleased)
          slotId,
    };
    _forwardGroupMove(event, touch);
  }

  void _forwardGroupMove(PointerEvent event, _GroupTouch touch) {
    for (final slotId in touch.memberIds) {
      _groupSessions[slotId]?.handlePointerMove(event);
    }
  }

  void _leaveMember(
    _GroupTouch touch,
    String slotId, {
    required bool isCancel,
  }) {
    touch.memberIds.remove(slotId);
    final session = _groupSessions[slotId];
    if (session == null) return;
    _detachPointerFromSession(touch.pointer, session);
    if (!session.removePointer(touch.pointer)) {
      // Another touch still holds this member.
      return;
    }
    session.endGroupPress(isNormalRelease: !isCancel, isCancel: isCancel);
  }

  void _detachPointerFromSession(int pointer, KeyPressSession session) {
    final held = _sessionsByPointer[pointer];
    if (held == null) return;
    held.remove(session);
    if (held.isEmpty) _sessionsByPointer.remove(pointer);
  }

  void _endGroupTouch(_GroupTouch touch, {required bool isCancel}) {
    _groupTouches.remove(touch.pointer);
    for (final slotId in touch.memberIds.toList()) {
      _leaveMember(touch, slotId, isCancel: isCancel);
    }
  }

  /// Feeds a pointer move to its session.
  void handlePointerMove(PointerEvent event) {
    final touch = _groupTouches[event.pointer];
    if (touch != null) {
      final snapshot = _groupSnapshots[touch.groupId];
      if (snapshot != null) {
        _handleGroupMove(event, touch, snapshot);
        return;
      }
      _groupTouches.remove(event.pointer);
    }
    for (final session in _sessionsForPointer(event.pointer)) {
      session.handlePointerMove(event);
    }
  }

  /// Feeds a pointer lift to its session.
  void handlePointerUp(PointerEvent event) {
    final touch = _groupTouches[event.pointer];
    if (touch != null && _groupSnapshots.containsKey(touch.groupId)) {
      _endGroupTouch(touch, isCancel: false);
      return;
    }
    if (touch != null) _groupTouches.remove(event.pointer);
    for (final session in _sessionsForPointer(event.pointer)) {
      session.handlePointerUp(event);
    }
  }

  /// Feeds a pointer cancel to its session.
  void handlePointerCancel(PointerEvent event) {
    final touch = _groupTouches[event.pointer];
    if (touch != null && _groupSnapshots.containsKey(touch.groupId)) {
      _endGroupTouch(touch, isCancel: true);
      return;
    }
    if (touch != null) _groupTouches.remove(event.pointer);
    for (final session in _sessionsForPointer(event.pointer)) {
      session.handlePointerCancel(event);
    }
  }

  /// Stops what the press of [pointer] would type because it started a scroll.
  ///
  /// Only the pointer that scrolls gives up its press. A key held by another
  /// pointer, in a pinned row or under a second finger, keeps repeating,
  /// tracking and tapping; its session is not touched. The scrolling pointer's
  /// press is released once, now, so its key and layer do not wait for the lift.
  void cancelForScroll(int pointer) {
    final touch = _groupTouches.remove(pointer);
    final handled = <KeyPressSession>{};
    if (touch != null) {
      for (final slotId in touch.memberIds) {
        final session = _groupSessions[slotId];
        if (session == null) continue;
        handled.add(session);
        _detachPointerFromSession(pointer, session);
        if (session.removePointer(pointer)) {
          session.cancelForScroll();
        }
      }
    }
    for (final session in _sessionsForPointer(pointer)) {
      if (!handled.contains(session)) session.cancelForScroll();
    }
  }

  void _remove(KeyPressSession session) {
    _sessionsByPointer.removeWhere((_, held) {
      held.remove(session);
      return held.isEmpty;
    });
    final slotId = session.slotId;
    if (slotId != null && identical(_groupSessions[slotId], session)) {
      _groupSessions.remove(slotId);
    }
    for (final touch in _groupTouches.values) {
      if (slotId != null) touch.memberIds.remove(slotId);
    }
  }

  /// Releases the presses that were bound to [controller].
  ///
  /// A keyboard that swaps controllers no longer owns them; the old
  /// controller gets its releases after the frame.
  void releaseForController(LayeredKeyboardController controller) {
    final matching = sessions
        .where((session) => identical(session.controller, controller))
        .toList();
    final pointers = {for (final session in matching) session.pointer};
    for (final session in matching) {
      _remove(session);
      session.releaseForOwnerDispose();
    }
    _groupTouches.removeWhere((pointer, _) => pointers.contains(pointer));
  }

  /// Releases everything still held, after the current frame.
  void dispose() {
    final outstanding = sessions.toList();
    _sessionsByPointer.clear();
    _groupTouches.clear();
    _groupSessions.clear();
    _groupStarters.clear();
    _groupSnapshots.clear();
    for (final session in outstanding) {
      session.onRemove = null;
      session.releaseForOwnerDispose();
    }
  }
}

/// Where one group is for touch coordination: its geometry, and how a
/// global touch position becomes a body position.
class _GroupSnapshot {
  const _GroupSnapshot(this.geometry, this.toLocal);

  final KeyGroupGeometry geometry;
  final Offset Function(Offset globalPosition) toLocal;
}

/// One held touch and the members it currently presses.
class _GroupTouch {
  _GroupTouch(this.pointer, this.groupId, this.memberIds);

  final int pointer;
  final String groupId;
  Set<String> memberIds;
}
