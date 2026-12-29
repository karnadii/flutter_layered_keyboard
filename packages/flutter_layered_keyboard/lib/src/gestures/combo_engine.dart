import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart' show PointerEvent;
import 'package:flutter/scheduler.dart' show SchedulerBinding;

import '../controller/keyboard_runtime.dart';
import '../models/key_combo.dart';
import '../models/key_names.dart';
import '../models/keyboard_layer.dart';
import 'key_press_session.dart';

/// Resolves key combos before the individual presses of their keys.
///
/// The keyboard runtime owns one. A key press that could be part of a combo
/// is held here for at most the combo's timeout instead of starting its own
/// timers, behaviours or hold-taps; when the combo is not completed, the
/// presses are replayed in order as if nothing had held them. A press that
/// fits no combo goes through untouched, so ordinary typing adds no delay.
///
/// The presses of the keys of an activated combo are owned by it: their
/// releases are swallowed, and the combo's binding is pressed and released
/// once through [KeyboardRuntime].
@internal
class ComboEngine {
  /// Creates the engine of one keyboard runtime.
  ComboEngine(this._runtime);

  final KeyboardRuntime _runtime;

  /// The presses waiting for their combo, oldest first.
  final List<_BufferedPress> _buffer = [];

  /// One timeout timer for each combo that can still complete.
  final Map<KeyCombo, Timer> _timers = {};

  /// The combo that activated, until all of its keys are released.
  _ActiveCombo? _active;

  /// The idle time before the first buffered key, for
  /// [KeyCombo.requirePriorIdle].
  Duration? _firstPriorIdle;

  bool _isPendingResolveScheduled = false;
  bool _isFlushing = false;
  bool _isDisposed = false;

  /// Holds [session] if its key may start or extend a combo.
  ///
  /// Returns false when the press goes through normally: no combo contains
  /// it, it is not eligible now, or another combo is active.
  bool tryBuffer(KeyPressSession session) {
    if (_isDisposed || _isFlushing) return false;
    final combos = _runtime.keymap.combos;
    if (combos.isEmpty) return false;
    if (_active != null) return false;
    final slotId = session.slotId;
    if (slotId == null) return false;

    // An earlier key's lift waits for its tap recognizer; decide it first so
    // a released key never extends the buffer.
    if (_buffer.any((press) => press.release != null)) {
      _resolvePendingReleases();
      if (_isDisposed || _active != null) return false;
    }

    if (_buffer.isEmpty) {
      if (!_canStart(slotId, session.priorIdle)) return false;
      _firstPriorIdle = session.priorIdle;
      _buffer.add(_BufferedPress(session, slotId));
      _armTimers(slotId);
      session.markBufferedByCombo();
      return true;
    }

    final ids = _bufferedIds();
    if (!ids.contains(slotId) && _hasUsableComboContaining({...ids, slotId})) {
      _buffer.add(_BufferedPress(session, slotId));
      session.markBufferedByCombo();
      _pruneTimers();
      final matched = _matchedCombo();
      if (matched != null && !_hasSuperset()) _activate(matched);
      return true;
    }

    // The key does not extend the buffer. A combo the buffer already forms
    // activates now; otherwise every held key is replayed in order.
    final matched = _matchedCombo();
    if (matched != null) {
      _activate(matched);
      return false;
    }
    _flushNormally();
    if (_active != null) return false;
    return tryBuffer(session);
  }

  /// Handles the lift of a buffered pointer, after the tap recognizer had
  /// its chance to call [bufferedTap].
  void bufferedPointerUp(KeyPressSession session, PointerEvent event) {
    final press = _pressFor(session);
    if (press == null) return;
    press.release = () => session.handlePointerUp(event);
    _schedulePendingResolve();
  }

  /// Handles the tap recognizer resolving a buffered press.
  void bufferedTap(KeyPressSession session) {
    final press = _pressFor(session);
    if (press == null) return;
    press.release = session.handleTap;
    _resolvePendingReleases();
  }

  /// Handles the cancel of a buffered pointer.
  void bufferedPointerCancel(KeyPressSession session, PointerEvent event) {
    final press = _pressFor(session);
    if (press == null) return;
    press.release = () => session.handlePointerCancel(event);
    _resolvePendingReleases();
  }

  /// Handles a code release of a buffered press.
  void bufferedCodeRelease(KeyPressSession session) {
    final press = _pressFor(session);
    if (press == null) return;
    press.release = session.releaseFromCode;
    _resolvePendingReleases();
  }

  /// Handles a group coordinator ending a buffered press.
  void bufferedGroupRelease(
    KeyPressSession session, {
    required bool isNormalRelease,
    required bool isCancel,
  }) {
    final press = _pressFor(session);
    if (press == null) return;
    press.release = () => session.endGroupPress(
      isNormalRelease: isNormalRelease,
      isCancel: isCancel,
    );
    _resolvePendingReleases();
  }

  /// Handles a scroll taking over a buffered press.
  void bufferedScrollCancel(KeyPressSession session) {
    final press = _pressFor(session);
    if (press == null) return;
    press.release = session.cancelForScroll;
    _resolvePendingReleases();
  }

  /// Handles the release of a key owned by the active combo.
  void ownedKeyReleased(KeyPressSession session) {
    final active = _active;
    session.finishFromCombo();
    if (active == null) return;
    active.sessions.remove(session);
    active.heldSlots.remove(session.slotId);
    final shouldRelease = !active.combo.slowRelease || active.heldSlots.isEmpty;
    if (active.isBindingDown && shouldRelease) {
      active.isBindingDown = false;
      _runtime.releaseComboBinding();
    }
    if (active.heldSlots.isEmpty) _active = null;
  }

  /// Ends a press that its owner is disposing, without emitting anything.
  ///
  /// The combo's own binding is released after the frame, when listeners may
  /// be called again.
  void releaseForOwnerDispose(KeyPressSession session) {
    _buffer.removeWhere((press) => identical(press.session, session));
    final active = _active;
    if (active != null) {
      active.sessions.remove(session);
      active.heldSlots.remove(session.slotId);
      if (active.isBindingDown &&
          (!active.combo.slowRelease || active.heldSlots.isEmpty)) {
        active.isBindingDown = false;
        final runtime = _runtime;
        SchedulerBinding.instance.addPostFrameCallback((_) {
          runtime.releaseComboBinding();
        });
      }
      if (active.heldSlots.isEmpty) _active = null;
    }
    session.finishFromCombo();
  }

  /// Cancels pending timers and ends every press the engine holds.
  ///
  /// Buffered keys are dropped without a press or release, as nothing was
  /// emitted for them; the active combo's binding gets its one release.
  /// Called on a keymap change and before the runtime is disposed.
  void reset() {
    _cancelTimers();
    _firstPriorIdle = null;
    final buffered = List<_BufferedPress>.of(_buffer);
    _buffer.clear();
    for (final press in buffered) {
      press.session.finishFromCombo();
    }
    final active = _active;
    _active = null;
    if (active == null) return;
    if (active.isBindingDown) {
      active.isBindingDown = false;
      _runtime.releaseComboBinding();
    }
    for (final session in active.sessions) {
      session.finishFromCombo();
    }
  }

  /// Ends everything the engine holds, and stops taking presses.
  void dispose() {
    if (_isDisposed) return;
    reset();
    _isDisposed = true;
  }

  // The rules.

  /// The slots of each combo's keys on [_slotsLayer], or null for a combo that
  /// names a key that layer doesn't have.
  final Map<KeyCombo, Set<String>?> _slots = Map.identity();
  KeyboardLayer? _slotsLayer;

  /// The slots of the keys of [combo] on the layer that is shown.
  Set<String>? _slotsOf(KeyCombo combo) {
    final layer = _runtime.currentLayer;
    if (!identical(layer, _slotsLayer)) {
      _slotsLayer = layer;
      _slots.clear();
    }
    return _slots.putIfAbsent(combo, () {
      final slots = <String>{};
      for (final name in combo.keyIds) {
        final slot = slotOfKeyNamed(name, layer.bindings);
        // Two names of one key are no combo.
        if (slot == null || !slots.add(slot)) return null;
      }
      return slots;
    });
  }

  bool _hasSlots(KeyCombo combo, Set<String> ids) =>
      _slotsOf(combo)?.containsAll(ids) ?? false;

  Set<String> _bufferedIds() => {for (final press in _buffer) press.slotId};

  bool _isEligible(KeyCombo combo) {
    final layerNames = combo.layerNames;
    if (layerNames == null) return true;
    for (final layerName in layerNames) {
      if (_runtime.isLayerActive(layerName)) return true;
    }
    return false;
  }

  bool _priorIdleAllows(KeyCombo combo, Duration? priorIdle) {
    final required = combo.requirePriorIdle;
    if (required == null || priorIdle == null) return true;
    return priorIdle >= required;
  }

  bool _isUsable(KeyCombo combo) =>
      _isEligible(combo) && _priorIdleAllows(combo, _firstPriorIdle);

  bool _canStart(String slotId, Duration? priorIdle) {
    for (final combo in _runtime.keymap.combos) {
      if (!_hasSlots(combo, {slotId})) continue;
      if (!_isEligible(combo)) continue;
      if (!_priorIdleAllows(combo, priorIdle)) continue;
      return true;
    }
    return false;
  }

  bool _hasUsableComboContaining(Set<String> ids) {
    for (final combo in _timers.keys) {
      if (!_hasSlots(combo, ids)) continue;
      if (_isUsable(combo)) return true;
    }
    return false;
  }

  KeyCombo? _matchedCombo() {
    final ids = _bufferedIds();
    for (final combo in _runtime.keymap.combos) {
      if (combo.keyIds.length != ids.length) continue;
      if (!_hasSlots(combo, ids)) continue;
      if (_isUsable(combo)) return combo;
    }
    return null;
  }

  bool _hasSuperset() {
    final ids = _bufferedIds();
    for (final combo in _timers.keys) {
      if (combo.keyIds.length <= ids.length) continue;
      if (!_hasSlots(combo, ids)) continue;
      if (_isUsable(combo)) return true;
    }
    return false;
  }

  // The timers.

  void _armTimers(String slotId) {
    for (final combo in _runtime.keymap.combos) {
      if (!_hasSlots(combo, {slotId})) continue;
      if (!_isUsable(combo)) continue;
      _timers[combo] = Timer(combo.timeout, () => _onTimeout(combo));
    }
  }

  void _pruneTimers() {
    final ids = _bufferedIds();
    _timers.removeWhere((combo, timer) {
      if (_hasSlots(combo, ids) && _isUsable(combo)) return false;
      timer.cancel();
      return true;
    });
  }

  void _cancelTimers() {
    for (final timer in _timers.values) {
      timer.cancel();
    }
    _timers.clear();
  }

  void _onTimeout(KeyCombo combo) {
    _timers.remove(combo)?.cancel();
    if (_isDisposed || _buffer.isEmpty) return;
    final matched = _matchedCombo();
    if (matched != null && !_hasSuperset()) {
      _activate(matched);
    } else if (_timers.isEmpty) {
      _flushNormally();
    }
  }

  // Resolution.

  void _activate(KeyCombo combo) {
    _cancelTimers();
    _firstPriorIdle = null;
    final presses = List<_BufferedPress>.of(_buffer);
    _buffer.clear();
    final active = _ActiveCombo(combo);
    for (final press in presses) {
      press.session.markOwnedByCombo();
      active.sessions.add(press.session);
      if (press.release == null) active.heldSlots.add(press.slotId);
    }
    _active = active;
    _runtime.pressComboBinding(combo.binding);
  }

  /// Replays every buffered press in order, with the releases that already
  /// happened, as if no combo had held them.
  void _flushNormally() {
    _cancelTimers();
    _firstPriorIdle = null;
    if (_buffer.isEmpty) return;
    final presses = List<_BufferedPress>.of(_buffer);
    _buffer.clear();
    _isFlushing = true;
    try {
      for (final press in presses) {
        final release = press.release;
        press.release = null;
        press.session.replayFromCombo();
        release?.call();
      }
    } finally {
      _isFlushing = false;
    }
  }

  void _resolvePendingReleases() {
    if (_isDisposed) return;
    final released = [
      for (final press in _buffer)
        if (press.release != null) press,
    ];
    if (released.isEmpty) return;
    final matched = _matchedCombo();
    if (matched != null) {
      _activate(matched);
      for (final press in released) {
        ownedKeyReleased(press.session);
      }
      return;
    }
    _flushNormally();
  }

  void _schedulePendingResolve() {
    if (_isPendingResolveScheduled) return;
    _isPendingResolveScheduled = true;
    scheduleMicrotask(() {
      _isPendingResolveScheduled = false;
      _resolvePendingReleases();
    });
  }

  _BufferedPress? _pressFor(KeyPressSession session) {
    for (final press in _buffer) {
      if (identical(press.session, session)) return press;
    }
    return null;
  }
}

/// One key press held while its combo may still complete.
class _BufferedPress {
  _BufferedPress(this.session, this.slotId);

  final KeyPressSession session;
  final String slotId;

  /// What ends the press if it is replayed, or null while it is still held.
  void Function()? release;
}

/// The combo that activated, and the presses it owns.
class _ActiveCombo {
  _ActiveCombo(this.combo);

  final KeyCombo combo;

  /// The presses of the keys, until each is released.
  final Set<KeyPressSession> sessions = {};

  /// The slots whose keys are still held.
  final Set<String> heldSlots = {};

  /// Whether the combo's own binding is still pressed.
  bool isBindingDown = true;
}
