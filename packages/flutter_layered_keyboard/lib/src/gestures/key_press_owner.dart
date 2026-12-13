import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';

import '../controller/keyboard_runtime.dart';
import '../controller/layered_keyboard_controller.dart';
import '../models/keyboard_action.dart';
import 'key_press_session.dart';

/// The keyboard-level owner of pointer bindings.
///
/// It owns one [KeyPressSession] per pointer, so a press still has an owner
/// when its key widget is removed by a layer change, a keymap swap or a
/// relayout. `LayeredKeyboard` creates one and shares it through
/// `LayeredKeyboardScope`; a key outside a keyboard creates its own.
@internal
class KeyPressOwner {
  final Map<int, KeyPressSession> _sessions = {};

  /// The session bound to [pointer], if any.
  KeyPressSession? sessionFor(int pointer) => _sessions[pointer];

  /// Every held session, once per press.
  Iterable<KeyPressSession> get sessions => _sessions.values.toSet();

  /// Binds the first pointer of [session].
  ///
  /// Before the press starts, another key going down decides any
  /// undecided hold-tap whose flavor is [HoldTapFlavor.holdPreferred]
  /// in its favour, and the new press is measured against the previous
  /// one for require-prior-idle. When a hold activated, the new press
  /// re-resolves its binding by slot under the layer it just raised,
  /// so a fast two-finger chord lands on the held side.
  KeyPressSession bind(KeyPressSession session) {
    final existing = _sessions[session.pointer];
    if (existing != null && !existing.isReleased) return existing;
    _sessions[session.pointer] = session;
    session.onRemove = _remove;

    // Unfinished behaviours hear of the new key before it resolves, as
    // hold-preferred hold-taps do below; one that defers holds this press
    // until it finishes.
    final interrupt = KeyboardRuntime.of(
      session.controller,
    ).interruptBehaviors(other: session.binding, slotId: session.slotId);
    session.markBehaviorsNotified();

    var activated = false;
    for (final held in sessions) {
      if (!identical(held, session) &&
          identical(held.controller, session.controller) &&
          held.tryActivateHoldTapOnInterrupt()) {
        activated = true;
      }
    }
    KeyboardRuntime.of(session.controller).activatePendingSensorHoldTaps();
    session.priorIdle = KeyboardRuntime.of(
      session.controller,
    ).markKeyPressIdle();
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
    if (_sessions.containsKey(pointer)) return;
    _sessions[pointer] = session;
    session.addPointer(pointer);
  }

  /// Feeds a pointer move to its session.
  void handlePointerMove(PointerEvent event) {
    _sessions[event.pointer]?.handlePointerMove(event);
  }

  /// Feeds a pointer lift to its session.
  void handlePointerUp(PointerEvent event) {
    _sessions[event.pointer]?.handlePointerUp(event);
  }

  /// Feeds a pointer cancel to its session.
  void handlePointerCancel(PointerEvent event) {
    _sessions[event.pointer]?.handlePointerCancel(event);
  }

  /// Stops what the press of [pointer] would type because it started a scroll.
  ///
  /// Only the pointer that scrolls gives up its press. A key held by another
  /// pointer, in a pinned row or under a second finger, keeps repeating,
  /// tracking and tapping; its session is not touched. The scrolling pointer's
  /// press is released once, now, so its key and layer do not wait for the lift.
  void cancelForScroll(int pointer) {
    _sessions[pointer]?.cancelForScroll();
  }

  void _remove(KeyPressSession session) {
    _sessions.removeWhere((_, held) => identical(held, session));
  }

  /// Releases the presses that were bound to [controller].
  ///
  /// A keyboard that swaps controllers no longer owns them; the old
  /// controller gets its releases after the frame.
  void releaseForController(LayeredKeyboardController controller) {
    final matching = sessions
        .where((session) => identical(session.controller, controller))
        .toList();
    for (final session in matching) {
      _remove(session);
      session.releaseForOwnerDispose();
    }
  }

  /// Releases everything still held, after the current frame.
  void dispose() {
    final outstanding = sessions.toList();
    _sessions.clear();
    for (final session in outstanding) {
      session.onRemove = null;
      session.releaseForOwnerDispose();
    }
  }
}
