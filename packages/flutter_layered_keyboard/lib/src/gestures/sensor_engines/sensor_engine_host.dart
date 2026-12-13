import 'package:collection/collection.dart';
import 'package:flutter/foundation.dart';

import '../../controller/keyboard_runtime.dart';
import '../../controller/layered_keyboard_controller.dart';
import '../../models/keyboard_action.dart';
import '../../models/keyboard_sensor.dart';
import 'dpad_engine.dart';
import 'joystick_engine.dart';
import 'pointing_stick_engine.dart';
import 'radial_menu_engine.dart';
import 'rotary_encoder_engine.dart';
import 'sensor_engine.dart';
import 'touchpad_engine.dart';
import 'trigger_engine.dart';
import 'value_engine.dart';
import 'wheel_engine.dart';

/// The engine of one sensor, as a listenable that survives replacement.
///
/// A widget listens to the slot, not to an engine: when a new keymap gives the
/// id to another sensor, the slot keeps its identity and forwards the new
/// engine's notifications.
@internal
class SensorEngineSlot extends ChangeNotifier {
  /// Creates a slot around [engine].
  SensorEngineSlot(this._engine) {
    _bind(_engine);
  }

  /// Called when the engine's last contact left.
  void Function(SensorEngineSlot slot)? onSequenceEnded;

  SensorEngine? _engine;

  /// The engine bound now, or null once it is disposed.
  SensorEngine? get engine => _engine;

  /// Replaces the engine, forwarding the new one's notifications.
  set engine(SensorEngine? value) {
    if (identical(_engine, value)) return;
    _unbind(_engine);
    _engine = value;
    _bind(value);
    notifyListeners();
  }

  void _bind(SensorEngine? engine) {
    if (engine == null) return;
    engine.onSequenceEnded = _handleSequenceEnded;
    engine.addListener(_handleEngineChanged);
  }

  void _unbind(SensorEngine? engine) {
    if (engine == null) return;
    engine.onSequenceEnded = null;
    engine.removeListener(_handleEngineChanged);
  }

  void _handleEngineChanged() => notifyListeners();

  void _handleSequenceEnded() => onSequenceEnded?.call(this);

  /// Drops the engine and disposes it.
  void disposeEngine() {
    final engine = _engine;
    _engine = null;
    _unbind(engine);
    engine?.dispose();
  }

  @override
  void dispose() {
    _unbind(_engine);
    _engine = null;
    super.dispose();
  }
}

/// The sensor engines of one controller, by sensor id.
///
/// Every sensor of the keymap has an engine, also while the shown layout has no
/// place for it, as a sensor on a real keyboard does not go away either. A
/// throttle therefore stays where it was left.
@internal
class SensorEngineHost {
  /// Creates the host of a controller with the engines of its keymap.
  SensorEngineHost(this._controller, this._runtime) {
    _controller.addListener(sync);
    sync();
  }

  final LayeredKeyboardController _controller;
  final KeyboardRuntime _runtime;
  final Map<String, SensorEngineSlot> _slots = {};
  bool _isSyncing = false;
  bool _needsSync = false;
  bool _isDisposed = false;

  /// The slot of [sensorId], if the keymap has it or a finger holds it.
  SensorEngineSlot? slotFor(String sensorId) => _slots[sensorId];

  /// The engine that takes a new touch on [sensorId], if any.
  SensorEngine? engineFor(String sensorId) => _slots[sensorId]?.engine;

  /// Matches the engines to the sensors of the keymap.
  ///
  /// It runs after every controller change, so a new keymap has its engines
  /// before the next touch. An engine that a finger holds stays until the
  /// finger lifts.
  void sync() {
    if (_isDisposed) return;
    if (_isSyncing) {
      _needsSync = true;
      return;
    }
    _isSyncing = true;
    try {
      do {
        _needsSync = false;
        _syncOnce();
      } while (_needsSync);
      for (final slot in _slots.values.toList()) {
        slot.engine?.syncLayers();
      }
    } finally {
      _isSyncing = false;
    }
  }

  void _syncOnce() {
    final sensors = _controller.keymap.sensors;
    for (final id in {..._slots.keys, ...sensors.keys}) {
      final slot = _slots[id];
      final sensor = sensors[id];
      final engine = slot?.engine;
      if (slot == null || engine == null) {
        if (sensor == null) continue;
        final created = SensorEngineSlot(_create(id, sensor))
          ..onSequenceEnded = _handleSequenceEnded;
        _slots[id] = created;
        final createdEngine = created.engine;
        if (createdEngine != null) _wireEngine(createdEngine);
        continue;
      }
      // An ending sequence has no contacts left but still runs its end
      // handler, which may change the keymap. It calls back when it is done.
      if (engine.sensor == sensor || engine.isSequenceActive) continue;
      if (sensor == null) {
        _removeSlot(id);
      } else {
        slot.engine = _create(id, sensor);
        final replacement = slot.engine;
        if (replacement != null) _wireEngine(replacement);
        engine.dispose();
      }
    }
  }

  // The keymap may have changed under the touch.
  void _handleSequenceEnded(SensorEngineSlot slot) => sync();

  void _removeSlot(String id) {
    final slot = _slots.remove(id);
    if (slot == null) return;
    slot.onSequenceEnded = null;
    slot.disposeEngine();
    slot.dispose();
  }

  /// The engines of the sensors that the current layout shows.
  Iterable<SensorEngine> get _shownEngines sync* {
    final layout = _controller.keymap.layoutFor(
      _controller.currentLayer.layoutId,
    );
    if (layout == null) return;
    for (final id in layout.sensorIds) {
      final engine = _slots[id]?.engine;
      if (engine != null) yield engine;
    }
  }

  /// The engine of the first touchpad shown now.
  ///
  /// A touchpad click asks it which button to press, so the click follows the
  /// touchpad even before it is touched.
  TouchpadEngine? get touchpadEngine =>
      _shownEngines.whereType<TouchpadEngine>().firstOrNull;

  /// The engine of the first pointing stick shown now that scrolls with the
  /// middle button on the device.
  ///
  /// A middle-button press asks it to take the press. A stick that runs
  /// directions or leaves scrolling to the host is skipped, so it cannot hide
  /// one that scrolls.
  PointingStickEngine? get pointingStickEngine => _shownEngines
      .whereType<PointingStickEngine>()
      .where((engine) => engine.handlesMiddleButton)
      .firstOrNull;

  /// Activates every undecided sensor hold-tap whose flavor is
  /// [HoldTapFlavor.holdPreferred], except [except]'s own press.
  void activatePendingHoldTaps({SensorEngine? except}) {
    for (final slot in _slots.values) {
      final engine = slot.engine;
      if (engine != null && !identical(engine, except)) {
        engine.tryActivatePressHoldTap();
      }
    }
  }

  /// Wires [engine]'s switch so its press interrupts the other engines'
  /// undecided hold-taps, as a key press does.
  void _wireEngine(SensorEngine engine) {
    engine.wirePressInterrupts(() => activatePendingHoldTaps(except: engine));
  }

  /// Releases every device output the engines hold, as an app pause does.
  void releaseAll() {
    for (final slot in _slots.values) {
      slot.engine?.releaseAll();
    }
  }

  SensorEngine _create(String id, KeyboardSensor sensor) => switch (sensor) {
    TouchpadSensor() => TouchpadEngine(
      sensorId: id,
      controller: _controller,
      runtime: _runtime,
      sensor: sensor,
    ),
    JoystickSensor() => JoystickEngine(
      sensorId: id,
      controller: _controller,
      runtime: _runtime,
      sensor: sensor,
    ),
    PointingStickSensor() => PointingStickEngine(
      sensorId: id,
      controller: _controller,
      runtime: _runtime,
      sensor: sensor,
    ),
    DPadSensor() => DPadEngine(
      sensorId: id,
      controller: _controller,
      runtime: _runtime,
      sensor: sensor,
    ),
    RadialMenuSensor() => RadialMenuEngine(
      sensorId: id,
      controller: _controller,
      runtime: _runtime,
      sensor: sensor,
    ),
    TriggerSensor() => TriggerEngine(
      sensorId: id,
      controller: _controller,
      runtime: _runtime,
      sensor: sensor,
    ),
    WheelSensor() => WheelEngine(
      sensorId: id,
      controller: _controller,
      runtime: _runtime,
      sensor: sensor,
    ),
    RotaryEncoderSensor() => RotaryEncoderEngine(
      sensorId: id,
      controller: _controller,
      runtime: _runtime,
      sensor: sensor,
    ),
    ValueSensor() => ValueEngine(
      sensorId: id,
      controller: _controller,
      runtime: _runtime,
      sensor: sensor,
    ),
  };

  /// Stops every engine and drops the slots.
  void dispose() {
    if (_isDisposed) return;
    _isDisposed = true;
    _controller.removeListener(sync);
    for (final slot in _slots.values) {
      slot.onSequenceEnded = null;
      slot.disposeEngine();
      slot.dispose();
    }
    _slots.clear();
  }
}
