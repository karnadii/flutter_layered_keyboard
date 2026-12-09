import 'package:flutter/foundation.dart';

import '../../controller/layered_keyboard_controller.dart';
import '../../models/keyboard_region.dart';
import 'dpad_engine.dart';
import 'joystick_engine.dart';
import 'pointing_stick_engine.dart';
import 'radial_menu_engine.dart';
import 'region_engine.dart';
import 'rotary_encoder_engine.dart';
import 'touchpad_engine.dart';
import 'trigger_engine.dart';
import 'value_engine.dart';
import 'wheel_engine.dart';

/// The engine of one region id, as a listenable that survives replacement.
///
/// A widget listens to the slot, not to an engine: when a layer binds the id
/// to another region, the slot keeps its identity and forwards the new
/// engine's notifications.
@internal
class RegionEngineSlot extends ChangeNotifier {
  /// Creates a slot around [engine].
  RegionEngineSlot(this._engine) {
    _bind(_engine);
  }

  /// Called when the engine's last contact left.
  void Function(RegionEngineSlot slot)? onSequenceEnded;

  RegionEngine? _engine;

  /// The engine bound now, or null while it hands over.
  RegionEngine? get engine => _engine;

  /// Replaces the engine, forwarding the new one's notifications.
  set engine(RegionEngine? value) {
    if (identical(_engine, value)) return;
    _unbind(_engine);
    _engine = value;
    _bind(value);
    notifyListeners();
  }

  void _bind(RegionEngine? engine) {
    if (engine == null) return;
    engine.onSequenceEnded = _handleSequenceEnded;
    engine.addListener(_handleEngineChanged);
  }

  void _unbind(RegionEngine? engine) {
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

/// The region engines of one controller, keyed by region id.
///
/// One controller is one input source, so the region id alone names an
/// engine, as `(source, regionId)` does in the device design. Engines are
/// created as soon as an active layer binds their region, survive touch
/// sequences and widget rebuilds, and are disposed when no active layer binds
/// them and no finger holds them.
@internal
class RegionEngineHost {
  /// Creates the host of a controller and binds its first layer.
  RegionEngineHost(this._controller) {
    _controller.addListener(_handleControllerChanged);
    sync();
  }

  final LayeredKeyboardController _controller;
  final Map<String, RegionEngineSlot> _slots = {};
  bool _isSyncing = false;
  bool _needsSync = false;
  bool _isDisposed = false;

  /// The slot of [regionId], if the region is bound or held.
  RegionEngineSlot? slotFor(String regionId) => _slots[regionId];

  /// The engine that takes a new touch on [regionId], if any.
  RegionEngine? engineFor(String regionId) => _slots[regionId]?.engine;

  void _handleControllerChanged() => sync();

  /// Matches the engines to the bindings of the active layer stack.
  ///
  /// It runs after every controller change, so a layer that binds a region
  /// gets its engine before the next touch. A held engine follows its
  /// [RegionLayerChange]: it either keeps the touch until the last lift or
  /// hands the held fingers to the new binding.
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
    } finally {
      _isSyncing = false;
    }
  }

  void _syncOnce() {
    final effective = _controller.currentLayer.regions;
    final ids = <String>{..._slots.keys, ...effective.keys};
    for (final id in ids) {
      final slot = _slots[id];
      final binding = effective[id];
      if (slot == null) {
        if (binding == null) continue;
        final engine = _create(id, binding);
        if (engine == null) continue;
        _slots[id] = RegionEngineSlot(engine)
          ..onSequenceEnded = _handleSequenceEnded;
        continue;
      }
      final engine = slot.engine;
      if (engine == null) {
        if (binding == null) {
          _removeSlot(id);
        } else {
          slot.engine = _create(id, binding);
        }
        continue;
      }
      if (binding == engine.region) continue;
      // An ending sequence has no contacts left but still runs its end
      // handler, which may change layers. It calls back when it is done.
      if (!engine.hasContacts && engine.isSequenceActive) continue;
      if (!engine.hasContacts) {
        if (binding == null) {
          _removeSlot(id);
        } else {
          _replaceEngine(slot, _create(id, binding));
        }
        continue;
      }
      // A touch holds the engine. Its own binding decides what happens.
      switch (engine.region.layerChange) {
        case RegionLayerChange.keepUntilLift:
          break;
        case RegionLayerChange.handOver:
          final contacts = engine.contacts.values.toList();
          final environment = engine.environment;
          engine.finish();
          if (binding == null) {
            _removeSlot(id);
          } else {
            final replacement = _create(id, binding);
            _replaceEngine(slot, replacement);
            if (replacement != null) {
              for (final contact in contacts) {
                replacement.down(contact, environment);
              }
            }
          }
      }
    }
  }

  void _handleSequenceEnded(RegionEngineSlot slot) {
    if (_isDisposed) return;
    // The binding may have changed under a kept touch; match the engines to
    // the current layers now that it holds nothing.
    sync();
  }

  void _replaceEngine(RegionEngineSlot slot, RegionEngine? replacement) {
    final old = slot.engine;
    slot.engine = replacement;
    old?.dispose();
  }

  void _removeSlot(String id) {
    final slot = _slots.remove(id);
    if (slot == null) return;
    slot.onSequenceEnded = null;
    slot.disposeEngine();
    slot.dispose();
  }

  /// The engine of the first touchpad region bound on the current layer.
  ///
  /// A touchpad click asks it which button to press, so the click follows the
  /// active region even before it is touched.
  TouchpadEngine? get touchpadEngine {
    for (final id in _controller.currentLayer.regions.keys) {
      final engine = _slots[id]?.engine;
      if (engine is TouchpadEngine) return engine;
    }
    return null;
  }

  /// The engine of the first pointing stick on the current layer that
  /// scrolls with the middle button on the device.
  ///
  /// A middle-button press asks it to take the press, so the answer follows
  /// the active region even before the stick is touched. A stick with arrows
  /// output or host scrolling is skipped, so it cannot hide one that scrolls.
  PointingStickEngine? get pointingStickEngine {
    for (final id in _controller.currentLayer.regions.keys) {
      final engine = _slots[id]?.engine;
      if (engine is PointingStickEngine && engine.handlesMiddleButton) {
        return engine;
      }
    }
    return null;
  }

  /// Releases every device output the engines hold, as an app pause does.
  void releaseAll() {
    for (final slot in _slots.values) {
      slot.engine?.releaseAll();
    }
  }

  RegionEngine? _create(String id, KeyboardRegion region) => switch (region) {
    TouchpadRegion touchpad => TouchpadEngine(
      regionId: id,
      controller: _controller,
      region: touchpad,
    ),
    JoystickRegion joystick => JoystickEngine(
      regionId: id,
      controller: _controller,
      region: joystick,
    ),
    PointingStickRegion stick => PointingStickEngine(
      regionId: id,
      controller: _controller,
      region: stick,
    ),
    DPadRegion dpad => DPadEngine(
      regionId: id,
      controller: _controller,
      region: dpad,
    ),
    RadialMenuRegion menu => RadialMenuEngine(
      regionId: id,
      controller: _controller,
      region: menu,
    ),
    TriggerRegion trigger => TriggerEngine(
      regionId: id,
      controller: _controller,
      region: trigger,
    ),
    WheelRegion wheel => WheelEngine(
      regionId: id,
      controller: _controller,
      region: wheel,
    ),
    RotaryEncoderRegion encoder => RotaryEncoderEngine(
      regionId: id,
      controller: _controller,
      region: encoder,
    ),
    ValueRegion value => ValueEngine(
      regionId: id,
      controller: _controller,
      region: value,
    ),
    TransparentRegion() => null,
  };

  /// Stops every engine and drops the slots.
  void dispose() {
    if (_isDisposed) return;
    _isDisposed = true;
    _controller.removeListener(_handleControllerChanged);
    for (final slot in _slots.values) {
      slot.onSequenceEnded = null;
      slot.disposeEngine();
      slot.dispose();
    }
    _slots.clear();
  }
}
