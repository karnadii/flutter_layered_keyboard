import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../controller/keyboard_runtime.dart';
import '../controller/layered_keyboard_controller.dart';
import '../models/keymap.dart';

/// Mirrors physical key events onto a keyboard.
///
/// It registers a handler with `HardwareKeyboard.instance` while
/// mounted, so it needs no focus, and uses no plugin. Which key a
/// physical key belongs to is [keyIdFor] when given, else
/// `Keymap.keyIdForPhysical` on the controller's current layer, with
/// [lookup] deciding whether the layout's physical keys, the binding
/// guesses or both are used.
///
/// ```dart
/// HardwareKeyMirror(
///   controller: controller,
///   onKey: (event) { /* record event.slotId and event.isDown */ },
///   child: keyboard,
/// )
/// ```
///
/// On a key down it calls `controller.showPressed`, or
/// `controller.pressKey` when [runActions] is true. A key up does
/// the matching release, but only for a key this mirror pressed: an
/// unmatched key up is ignored. Physical keys that map to one slot,
/// such as left and right Shift, share it: the slot is pressed on
/// the first of them and released when the last goes up, with one
/// [onKey] release. Repeat events only call [onKey] again, with
/// [HardwareKeyMirrorEvent.isRepeat] true. On unmount, and when the app loses focus,
/// it releases everything it pressed, so no key stays lit.
///
/// The handler returns [consumeEvents] for the keys it mirrors, so
/// by default the app still receives the key events.
final class HardwareKeyMirror extends StatefulWidget {
  /// Creates a mirror around [child] for [controller].
  const HardwareKeyMirror({
    super.key,
    required this.controller,
    this.keyIdFor,
    this.lookup = PhysicalKeyLookup.layoutThenBindings,
    this.runActions = false,
    this.consumeEvents = false,
    this.onKey,
    required this.child,
  });

  /// The controller whose keys are lit or pressed.
  final LayeredKeyboardController controller;

  /// Which slot a key event belongs to, or null for the default
  /// mapping: `Keymap.keyIdForPhysical` on the current layer.
  ///
  /// It returns the slot's id, or null for a key that is not on the keyboard.
  final String? Function(HardwareKeyRequest request)? keyIdFor;

  /// Where the default mapping looks, when [keyIdFor] is null.
  ///
  /// The layout's physical keys come first by default; a tester that knows
  /// the real board passes [PhysicalKeyLookup.layoutOnly].
  final PhysicalKeyLookup lookup;

  /// Whether a mirrored press runs the key's action, through
  /// `pressKey`; false only shows the key pressed.
  final bool runActions;

  /// Whether a mirrored key event is consumed, so the app does
  /// not also receive it. False by default.
  final bool consumeEvents;

  /// Called for every mirrored press and release, repeats
  /// included as presses. Releases made by clean-up on unmount
  /// do not call it; losing focus does.
  final ValueChanged<HardwareKeyMirrorEvent>? onKey;

  /// The keyboard this mirrors onto.
  final Widget child;

  @override
  State<HardwareKeyMirror> createState() => _HardwareKeyMirrorState();
}

/// A physical key that [HardwareKeyMirror.keyIdFor] finds the slot of.
@immutable
final class HardwareKeyRequest {
  /// Creates the request for [event].
  const HardwareKeyRequest({
    required this.event,
    required this.keymap,
    required this.layerName,
  });

  /// The key event.
  final KeyEvent event;

  /// The keymap of the keyboard.
  final Keymap keymap;

  /// The layer the keyboard shows.
  final String layerName;
}

/// A press or release that a [HardwareKeyMirror] mirrored.
@immutable
final class HardwareKeyMirrorEvent {
  /// Creates an event of the slot [slotId].
  const HardwareKeyMirrorEvent({
    required this.slotId,
    required this.layerName,
    required this.isDown,
    this.isRepeat = false,
    this.event,
  });

  /// The slot that was pressed or released.
  final String slotId;

  /// The layer the slot was pressed on.
  final String layerName;

  /// Whether the slot went down, or is held and repeats. False for a release.
  final bool isDown;

  /// Whether the key is held and repeats.
  final bool isRepeat;

  /// The key event behind it, or null for a release because the app lost
  /// focus.
  final KeyEvent? event;
}

class _HardwareKeyMirrorState extends State<HardwareKeyMirror>
    with WidgetsBindingObserver {
  /// The slot each physical key went down on, so its release uses
  /// the press even if the layer changed in between.
  final Map<PhysicalKeyboardKey, String> _keyIdByPhysical = {};

  /// The slots held down, by key id, with every physical key that
  /// owns the slot: left and right Shift can map to one slot, which
  /// is pressed on its first owner and released on its last.
  final Map<String, _MirrorSlot> _slots = {};

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_handleKeyEvent);
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didUpdateWidget(covariant HardwareKeyMirror oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      _releaseAll(controller: oldWidget.controller, defer: true);
    }
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_handleKeyEvent);
    WidgetsBinding.instance.removeObserver(this);
    _releaseAll(defer: true);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.inactive:
      case AppLifecycleState.hidden:
      case AppLifecycleState.paused:
        _releaseAll(notify: true);
      case AppLifecycleState.resumed:
      case AppLifecycleState.detached:
        break;
    }
  }

  String? _keyIdFor(KeyEvent event) {
    final keymap = widget.controller.keymap;
    final layerName = widget.controller.currentLayerName;
    final custom = widget.keyIdFor;
    if (custom != null) {
      return custom(
        HardwareKeyRequest(event: event, keymap: keymap, layerName: layerName),
      );
    }
    return keymap.keyIdForPhysical(
      event.physicalKey,
      layerName: layerName,
      lookup: widget.lookup,
    );
  }

  void _releaseAll({
    LayeredKeyboardController? controller,
    bool notify = false,
    bool defer = false,
  }) {
    if (_slots.isEmpty) return;
    final released = _slots.values.toList();
    _slots.clear();
    _keyIdByPhysical.clear();
    final target = controller ?? widget.controller;
    void release() {
      if (KeyboardRuntime.of(target).isDisposed) return;
      for (final slot in released) {
        if (slot.runActions) {
          target.releaseKey(slot.keyId);
        } else {
          target.showPressed(slot.keyId, isPressed: false);
        }
        if (notify) {
          _tell(slot.keyId, layerName: slot.layerName, isDown: false);
        }
      }
    }

    if (defer) {
      WidgetsBinding.instance
        ..addPostFrameCallback((_) => release())
        ..ensureVisualUpdate();
    } else {
      release();
    }
  }

  /// Calls [HardwareKeyMirror.onKey] for the slot [keyId], on [layerName] or
  /// the current layer.
  void _tell(
    String keyId, {
    String? layerName,
    bool isDown = true,
    bool isRepeat = false,
    KeyEvent? event,
  }) => widget.onKey?.call(
    HardwareKeyMirrorEvent(
      slotId: keyId,
      layerName: layerName ?? widget.controller.currentLayerName,
      isDown: isDown,
      isRepeat: isRepeat,
      event: event,
    ),
  );

  bool _handleKeyEvent(KeyEvent event) {
    if (event is KeyRepeatEvent) {
      final keyId = _keyIdByPhysical[event.physicalKey] ?? _keyIdFor(event);
      if (keyId == null) return false;
      _tell(
        keyId,
        layerName: _slots[keyId]?.layerName,
        isRepeat: true,
        event: event,
      );
      return widget.consumeEvents;
    }
    if (event is KeyUpEvent) {
      final keyId = _keyIdByPhysical.remove(event.physicalKey);
      if (keyId == null) return false;
      final slot = _slots[keyId];
      if (slot == null) return false;
      slot.owners.remove(event.physicalKey);
      if (slot.owners.isNotEmpty) return widget.consumeEvents;
      _slots.remove(keyId);
      if (slot.runActions) {
        widget.controller.releaseKey(keyId);
      } else {
        widget.controller.showPressed(keyId, isPressed: false);
      }
      _tell(keyId, layerName: slot.layerName, isDown: false, event: event);
      return widget.consumeEvents;
    }
    if (event is! KeyDownEvent) return false;

    final keyId = _keyIdFor(event);
    if (keyId == null) return false;
    final physical = event.physicalKey;
    final heldKeyId = _keyIdByPhysical[physical];
    if (heldKeyId != null) {
      _tell(heldKeyId, layerName: _slots[heldKeyId]?.layerName, event: event);
      return widget.consumeEvents;
    }
    final existing = _slots[keyId];
    if (existing != null) {
      existing.owners.add(physical);
      _keyIdByPhysical[physical] = keyId;
      return widget.consumeEvents;
    }
    final slot = _MirrorSlot(
      keyId: keyId,
      layerName: widget.controller.currentLayerName,
      runActions: widget.runActions,
    )..owners.add(physical);
    _slots[keyId] = slot;
    _keyIdByPhysical[physical] = keyId;
    if (widget.runActions) {
      // A custom mapping can name a key the current layer does not
      // have: check first, so skipping it here does not swallow an
      // ArgumentError a host behaviour throws from a real press.
      // The press still counts for the host's own record below.
      if (widget.controller.currentLayer.bindings.containsKey(keyId)) {
        widget.controller.pressKey(keyId);
      }
    } else {
      widget.controller.showPressed(keyId, isPressed: true);
    }
    _tell(keyId, layerName: slot.layerName, event: event);
    return widget.consumeEvents;
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// One slot held by the mirror, and the physical keys holding it.
class _MirrorSlot {
  _MirrorSlot({
    required this.keyId,
    required this.layerName,
    required this.runActions,
  });

  /// The slot's key id.
  final String keyId;

  /// The layer the slot was pressed on.
  final String layerName;

  /// How the first owner pressed it, so its release matches even if
  /// [HardwareKeyMirror.runActions] changed in between.
  final bool runActions;

  /// The physical keys currently holding this slot down.
  final Set<PhysicalKeyboardKey> owners = {};
}
