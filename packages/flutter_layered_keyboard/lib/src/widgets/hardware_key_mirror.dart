import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../controller/layered_keyboard_controller.dart';
import '../models/keymap.dart';

/// Mirrors physical key events onto a keyboard.
///
/// It registers a handler with `HardwareKeyboard.instance` while
/// mounted, so it needs no focus, and uses no plugin. Which key a
/// physical key belongs to is [keyIdFor] when given, else
/// `Keymap.keyIdForPhysical` on the controller's current layer.
///
/// ```dart
/// HardwareKeyMirror(
///   controller: controller,
///   onKey: (keyId, isDown: down) { /* record the press */ },
///   child: keyboard,
/// )
/// ```
///
/// On a key down it calls `controller.showPressed`, or
/// `controller.pressKey` when [runActions] is true. A key up does
/// the matching release. Repeat events only call [onKey] with
/// `isDown: true` again. On unmount, and when the app loses focus,
/// it releases everything it pressed, so no key stays lit.
///
/// The handler returns [consumeEvents] for the keys it mirrors, so
/// by default the app still receives the key events.
class HardwareKeyMirror extends StatefulWidget {
  /// Creates a mirror around [child] for [controller].
  const HardwareKeyMirror({
    super.key,
    required this.controller,
    this.keyIdFor,
    this.runActions = false,
    this.consumeEvents = false,
    this.onKey,
    required this.child,
  });

  /// The controller whose keys are lit or pressed.
  final LayeredKeyboardController controller;

  /// Which slot a key event belongs to, or null for the default
  /// mapping: `Keymap.keyIdForPhysical` on the current layer.
  final String? Function(KeyEvent event, Keymap keymap)? keyIdFor;

  /// Whether a mirrored press runs the key's action, through
  /// `pressKey`; false only shows the key pressed.
  final bool runActions;

  /// Whether a mirrored key event is consumed, so the app does
  /// not also receive it. False by default.
  final bool consumeEvents;

  /// Called for every mirrored press and release, repeats
  /// included as presses. Releases made by clean-up on unmount
  /// do not call it; losing focus does.
  final void Function(String keyId, {required bool isDown})? onKey;

  /// The keyboard this mirrors onto.
  final Widget child;

  @override
  State<HardwareKeyMirror> createState() => _HardwareKeyMirrorState();
}

class _HardwareKeyMirrorState extends State<HardwareKeyMirror>
    with WidgetsBindingObserver {
  /// The slot each physical key went down on, and how it was
  /// pressed, so its release uses the press even if the layer or
  /// [HardwareKeyMirror.runActions] changed in between.
  final Map<PhysicalKeyboardKey, ({String keyId, bool runActions})>
  _downByPhysical = {};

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
      _releaseAll(controller: oldWidget.controller);
    }
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_handleKeyEvent);
    WidgetsBinding.instance.removeObserver(this);
    _releaseAll();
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
    final custom = widget.keyIdFor;
    if (custom != null) return custom(event, widget.controller.keymap);
    return widget.controller.keymap.keyIdForPhysical(
      event.physicalKey,
      layerName: widget.controller.currentLayerName,
    );
  }

  void _releaseAll({
    LayeredKeyboardController? controller,
    bool notify = false,
  }) {
    if (_downByPhysical.isEmpty) return;
    final released = _downByPhysical.values.toList();
    _downByPhysical.clear();
    final target = controller ?? widget.controller;
    for (final releasedKey in released) {
      if (releasedKey.runActions) {
        target.releaseKey(releasedKey.keyId);
      } else {
        target.showPressed(releasedKey.keyId, isPressed: false);
      }
      if (notify) widget.onKey?.call(releasedKey.keyId, isDown: false);
    }
  }

  bool _handleKeyEvent(KeyEvent event) {
    if (event is KeyRepeatEvent) {
      final keyId =
          _downByPhysical[event.physicalKey]?.keyId ?? _keyIdFor(event);
      if (keyId == null) return false;
      widget.onKey?.call(keyId, isDown: true);
      return widget.consumeEvents;
    }
    if (event is KeyUpEvent) {
      final down = _downByPhysical.remove(event.physicalKey);
      final keyId = down?.keyId ?? _keyIdFor(event);
      if (keyId == null) return false;
      if (down?.runActions ?? widget.runActions) {
        widget.controller.releaseKey(keyId);
      } else {
        widget.controller.showPressed(keyId, isPressed: false);
      }
      widget.onKey?.call(keyId, isDown: false);
      return widget.consumeEvents;
    }
    if (event is! KeyDownEvent) return false;

    final keyId = _keyIdFor(event);
    if (keyId == null) return false;
    if (widget.runActions) {
      try {
        widget.controller.pressKey(keyId);
      } on ArgumentError {
        // A custom mapping named a key the layer does not have:
        // there is nothing to press, but the press still counts
        // for the host's own record below.
      }
    } else {
      widget.controller.showPressed(keyId, isPressed: true);
    }
    _downByPhysical[event.physicalKey] = (
      keyId: keyId,
      runActions: widget.runActions,
    );
    widget.onKey?.call(keyId, isDown: true);
    return widget.consumeEvents;
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
