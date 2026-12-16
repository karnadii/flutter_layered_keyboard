import 'package:flutter/gestures.dart';

import '../controller/layered_keyboard_controller.dart';
import 'sensor_press_session.dart';

/// The keyboard-level owner of sensor pointer bindings.
///
/// It owns one [SensorPressSession] per pointer, so a touch sequence still has
/// an owner when its sensor widget is removed by a layer change, a keymap swap
/// or a relayout. `LayeredKeyboard` creates one and shares it through
/// `LayeredKeyboardScope`.
///
/// It is separate from the key owner: a pointer that lands on a sensor is
/// bound here and never types a key, even when it slides over one.
class SensorPressOwner {
  final Map<int, SensorPressSession> _sessions = {};

  /// The session bound to [pointer], if any.
  SensorPressSession? sessionFor(int pointer) => _sessions[pointer];

  /// Every held session, once per sequence.
  Iterable<SensorPressSession> get sessions => _sessions.values.toSet();

  /// Binds the first pointer of [session].
  SensorPressSession bind(SensorPressSession session) {
    final existing = _sessions[session.pointer];
    if (existing != null && !existing.isEnded) return existing;
    _sessions[session.pointer] = session;
    session.onRemove = _remove;
    return session;
  }

  /// Binds another pointer that landed on [session]'s sensor.
  ///
  /// [event] is its pointer-down, so the engine gets its full contact data.
  void addPointer(
    int pointer,
    SensorPressSession session,
    PointerDownEvent event,
  ) {
    if (_sessions.containsKey(pointer)) return;
    _sessions[pointer] = session;
    session.addPointer(pointer, event);
  }

  /// Feeds a pointer move to its session.
  void handlePointerMove(PointerMoveEvent event) {
    _sessions[event.pointer]?.handlePointerMove(event);
  }

  /// Feeds a pointer lift to its session.
  void handlePointerUp(PointerUpEvent event) {
    _sessions[event.pointer]?.handlePointerUp(event);
  }

  /// Feeds a pointer cancel to its session.
  void handlePointerCancel(PointerCancelEvent event) {
    _sessions[event.pointer]?.handlePointerCancel(event);
  }

  void _remove(SensorPressSession session) {
    _sessions.removeWhere((_, held) => identical(held, session));
  }

  /// Ends the sequences that were bound to [controller].
  ///
  /// A keyboard that swaps controllers no longer owns them; the old
  /// controller gets their ends after the frame.
  void releaseForController(LayeredKeyboardController controller) {
    final matching = sessions
        .where((session) => identical(session.controller, controller))
        .toList();
    for (final session in matching) {
      _remove(session);
      session.releaseForOwnerDispose();
    }
  }

  /// Ends everything still held, after the current frame.
  void dispose() {
    final outstanding = sessions.toList();
    _sessions.clear();
    for (final session in outstanding) {
      session.onRemove = null;
      session.releaseForOwnerDispose();
    }
  }
}
