import 'dart:async';
import 'dart:ui' show Offset;

import 'package:flutter/scheduler.dart';

import '../../feedback/keyboard_feedback.dart';
import '../../models/key_binding.dart';
import '../../models/keyboard_action.dart';
import '../../models/keyboard_region.dart';
import '../../models/radial_menu_item.dart';
import '../../popup/radial_menu_geometry.dart';
import 'region_contact.dart';
import 'region_engine.dart';

/// An arc of actions that a flick, drag or hold opens.
final class RadialMenuEngine extends RegionEngine {
  /// Creates a radial menu engine for [region].
  RadialMenuEngine({
    required super.regionId,
    required super.controller,
    required RadialMenuRegion super.region,
  });

  RadialMenuRegion? _menu;
  Offset? _downPosition;
  Offset? _pointerPosition;
  Timer? _holdTimer;
  bool _isOpen = false;
  int _highlightedIndex = -1;
  bool _isDimmed = false;
  int? _primaryPointer;

  @override
  void onSequenceStart(RegionContact contact) {
    final region = this.region;
    if (region is! RadialMenuRegion) return;
    _menu = region;
    _primaryPointer = contact.pointer;
    _downPosition = contact.globalPosition;
    _pointerPosition = contact.globalPosition;
    _holdTimer = Timer(environment.longPressDuration, () {
      _holdTimer = null;
      if (!isSequenceActive || _isOpen) return;
      _open();
      notifyListeners();
    });
  }

  @override
  void onPointerMove(RegionContact contact, RegionContact previous) {
    if (contact.pointer != _primaryPointer) return;
    final down = _downPosition;
    final menu = _menu;
    if (down == null || menu == null) return;
    _pointerPosition = contact.globalPosition;
    if (!_isOpen) {
      final threshold = menu.openThreshold * environment.scaleFactor;
      if ((contact.globalPosition - down).distance < threshold) return;
      _open();
      // The first item under the finger belongs to opening, not to a move.
      _updateHighlight(giveFeedback: false);
    } else {
      _updateHighlight();
    }
  }

  void _open() {
    _holdTimer?.cancel();
    _holdTimer = null;
    if (_isOpen) return;
    final menu = _menu;
    // An unvalidated empty menu has nothing to choose, so it stays closed.
    if (menu == null || menu.items.isEmpty) return;
    _isOpen = true;
    if (!_isDimmed) {
      _isDimmed = true;
      controller.incrementDimmedPopupCount();
    }
    _performFeedback(KeyboardFeedbackType.longPress, _menuBinding());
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

  void _updateHighlight({bool giveFeedback = true}) {
    final menu = _menu;
    final position = _pointerPosition;
    final down = _downPosition;
    if (!_isOpen || menu == null || position == null || down == null) return;
    final scale = environment.scaleFactor;
    final geometry = RadialMenuGeometry(
      downPosition: down,
      hostRect: environment.hostRect,
      topInset: environment.hostTopInset,
      itemCount: menu.items.length,
      sweepAngle: menu.sweepAngle,
      radius: menu.radius * scale,
      itemSize: RadialMenuGeometry.itemSizeFor(scale),
    );
    final index = geometry.highlightedIndex(
      position,
      deadZone: menu.deadZone * scale,
    );
    if (index == _highlightedIndex) return;
    _highlightedIndex = index;
    if (giveFeedback && index >= 0) {
      _performFeedback(
        KeyboardFeedbackType.alternateHover,
        _bindingFor(menu.items[index]),
      );
    }
  }

  void _performFeedback(KeyboardFeedbackType type, KeyBinding key) {
    environment.feedback.perform(type, key: key);
  }

  @override
  void onPointerUp(RegionContact contact, {required bool isLast}) {
    if (!isLast) return;
    final menu = _menu;
    if (_isOpen &&
        menu != null &&
        _highlightedIndex >= 0 &&
        _highlightedIndex < menu.items.length) {
      final binding = _bindingFor(menu.items[_highlightedIndex]);
      controller.tapKeyForOutput(binding);
      _performFeedback(KeyboardFeedbackType.press, binding);
    }
    _close();
  }

  @override
  void onPointerCancel(RegionContact contact, {required bool isLast}) {
    if (!isLast) return;
    _close();
  }

  @override
  void onSequenceEnd() {
    _close();
    _menu = null;
    _downPosition = null;
    _pointerPosition = null;
    _primaryPointer = null;
  }

  @override
  void onDetach() {
    _close();
  }

  @override
  void onDispose() {
    _holdTimer?.cancel();
    _holdTimer = null;
    _releaseDim();
  }

  void _close() {
    _holdTimer?.cancel();
    _holdTimer = null;
    _isOpen = false;
    _highlightedIndex = -1;
    _releaseDim();
  }

  void _releaseDim() {
    if (!_isDimmed) return;
    _isDimmed = false;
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
