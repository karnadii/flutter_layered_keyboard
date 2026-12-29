import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart'
    show KeyDownEvent, KeyEvent, LogicalKeyboardKey;
import 'package:flutter/widgets.dart';

import '../controller/keyboard_runtime.dart';
import '../gestures/sensor_direction.dart';
import '../gestures/sensor_engines/direction_output.dart';
import '../gestures/sensor_engines/sensor_engine.dart';
import '../gestures/sensor_engines/sensor_engine_host.dart';
import '../gestures/sensor_engines/sensor_face_details.dart';
import '../gestures/sensor_engines/radial_menu_engine.dart';
import '../gestures/sensor_engines/touchpad_engine.dart';
import '../gestures/sensor_press_owner.dart';
import '../gestures/sensor_press_session.dart';
import '../layout/sensor_geometry.dart';
import '../models/key_binding.dart';
import '../models/key_mark.dart';
import '../models/key_selection.dart';
import '../models/keyboard_action.dart';
import '../models/keyboard_interaction.dart';
import '../models/keyboard_sensor.dart';
import '../models/sensor_binding.dart';
import '../popup/popup_host_space.dart';
import '../popup/popup_types.dart';
import '../popup/radial_menu.dart';
import '../popup/radial_menu_geometry.dart';
import '../theme/keyboard_theme.dart';
import '../theme/keycap_style.dart';
import 'keyboard_press_owners_scope.dart';
import 'keycap_shadows.dart';
import 'layered_keyboard_scope.dart';
import 'rotated_paint.dart';
import 'sensor_face.dart';
import 'sensor_painters.dart';

/// One sensor of a keyboard with a sensor: its surface, touch handling and semantics.
///
/// The touch sequence itself lives in a [SensorPressSession] owned by the
/// keyboard's [SensorPressOwner], so it survives this widget. The widget only
/// reports pointers and draws the pressed state.
///
/// A built-in sensor takes no focus. It is skipped by D-pad traversal,
/// because the keyboard's own D-pad focus already moves between its keys,
/// and a stick or a pad is a second way to send the same arrows; it never
/// takes focus from the text field either. Screen readers operate it
/// through custom semantics actions instead. A [CustomSensor] that asks
/// for focus with `enableFocus` takes part in traversal instead, and its
/// face is built by its own `buildFace`.
@internal
class KeyboardSensorSurface extends StatefulWidget {
  /// Creates the surface of [sensor] at [geometry].
  const KeyboardSensorSurface({
    super.key,
    required this.sensorId,
    required this.sensor,
    required this.geometry,
  });

  /// The id of the sensor and its sensor.
  final String sensorId;

  /// The control in the sensor.
  final KeyboardSensor sensor;

  /// Where the sensor sits in the keyboard body.
  final SensorGeometry geometry;

  @override
  State<KeyboardSensorSurface> createState() => _KeyboardSensorSurfaceState();
}

class _KeyboardSensorSurfaceState extends State<KeyboardSensorSurface> {
  /// A sensor outside a keyboard still gets an owner, through the same path.
  final SensorPressOwner _localOwner = SensorPressOwner();
  SensorPressOwner? _sharedOwner;
  SensorPressSession? _session;
  SensorEngineSlot? _slot;
  SensorEngine? _attachedEngine;
  OverlayEntry? _gestureOverlay;
  bool _isFocused = false;
  KeyMarks? _marksListenable;
  int? _selectDownPointer;
  Offset? _selectDownPosition;
  bool _selectDown = false;
  KeyboardSensorTheme _overlaySensorTheme = const KeyboardSensorTheme();
  KeyboardPopupTheme _overlayPopupTheme = const KeyboardPopupTheme();
  Color _overlayTextColor = const Color(0xFF000000);
  TextStyle _overlayLabelStyle = const TextStyle();

  SensorPressOwner get _owner => _sharedOwner ?? _localOwner;

  /// The sensor that is driven now, which a held touch may keep from an
  /// earlier keymap.
  KeyboardSensor get _sensor => _slot?.engine?.sensor ?? widget.sensor;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final scope = LayeredKeyboardScope.maybeOf(context);
    final marks = scope?.marks;
    if (!identical(marks, _marksListenable)) {
      _marksListenable?.removeListener(_onMarksChanged);
      _marksListenable = marks;
      marks?.addListener(_onMarksChanged);
    }
    if (scope?.interaction == KeyboardInteraction.typing) {
      _selectDownPointer = null;
      _selectDownPosition = null;
      _selectDown = false;
    }
    _sharedOwner = KeyboardPressOwnersScope.maybeOf(context)?.sensorPressOwner;
    final slot = scope == null
        ? null
        : KeyboardRuntime.of(
            scope.controller,
          ).sensorEngines.slotFor(widget.sensorId);
    if (identical(slot, _slot)) return;
    _slot?.removeListener(_handleSlotChanged);
    _slot = slot;
    _slot?.addListener(_handleSlotChanged);
    _syncAttachment();
  }

  /// The mark that was last drawn, so another one's mark rebuilds nothing.
  KeyMark? _shownMark;

  void _onMarksChanged() {
    if (mounted && _marksListenable?[widget.sensorId] != _shownMark) {
      setState(() {});
    }
  }

  /// Selects this sensor in select mode. No engine runs; the host's
  /// `onKeySelected` hears of the sensor slot instead.
  void _selectThis() {
    final scope = LayeredKeyboardScope.maybeOf(context);
    if (scope == null || scope.interaction != KeyboardInteraction.select) {
      return;
    }
    scope.onKeySelected?.call(
      KeySelection(
        slotId: widget.sensorId,
        layerName: scope.controller.currentLayerName,
        bounds: widget.geometry.rotation == 0
            ? widget.geometry.bounds
            : widget.geometry.rotatedBounds,
        isSensor: true,
        sensorBinding: scope.controller.sensorBinding(widget.sensorId),
      ),
    );
  }

  @override
  void dispose() {
    _marksListenable?.removeListener(_onMarksChanged);
    _removeGestureOverlay();
    _session = null;
    // The listener goes first: detaching notifies the slot, and ancestors are
    // no longer safe to look up from dispose.
    _slot?.removeListener(_handleSlotChanged);
    _slot = null;
    _attachedEngine?.detach();
    _attachedEngine = null;
    _localOwner.dispose();
    super.dispose();
  }

  /// The engine changed or drew something new.
  void _handleSlotChanged() {
    _syncAttachment();
    _syncGestureOverlay();
    if (mounted) setState(() {});
  }

  /// Keeps the surface's presence known to the engine.
  ///
  /// Going away does not end the sequence: the engine keeps its contacts and
  /// binding for a later surface, as a kept touch across layers requires.
  void _syncAttachment() {
    final engine = _slot?.engine;
    if (identical(engine, _attachedEngine)) return;
    _attachedEngine?.detach();
    _attachedEngine = engine;
    engine?.attach();
  }

  void _onSessionFinished(SensorPressSession session) {
    if (!identical(_session, session)) return;
    _session = null;
    _removeGestureOverlay();
    if (mounted) setState(() {});
  }

  /// The style a sensor's labels share, in the keyboard's own font.
  ///
  /// The overlay has no text style of its own to inherit, so the popups take
  /// it from here.
  TextStyle _labelStyle(LayeredKeyboardScope scope) =>
      DefaultTextStyle.of(context).style
          .merge(scope.theme.keyTextStyle)
          .copyWith(
            fontWeight: FontWeight.w600,
            height: 1,
            decoration: TextDecoration.none,
          );

  void _handlePointerDown(PointerDownEvent event) {
    final interaction =
        LayeredKeyboardScope.maybeOf(context)?.interaction ??
        KeyboardInteraction.typing;
    if (interaction == KeyboardInteraction.display) return;
    if (interaction == KeyboardInteraction.select) {
      if (_selectDownPointer != null) return;
      setState(() {
        _selectDownPointer = event.pointer;
        _selectDownPosition = event.position;
        _selectDown = true;
      });
      return;
    }
    final current = _session;
    if (current != null && current.isHeld) {
      _owner.addPointer(event.pointer, current, event);
      _syncGestureOverlay();
      return;
    }

    final scope = LayeredKeyboardScope.maybeOf(context);
    final controller = scope?.controller;
    if (controller == null) return;
    final box = context.findRenderObject();
    final rect = box is RenderBox && box.hasSize
        ? box.localToGlobal(Offset.zero) & box.size
        : Rect.zero;
    // A turned sensor's box is its turned bounds; its contacts are in
    // the unrotated frame about the same centre.
    final frameRect = widget.geometry.rotation == 0
        ? rect
        : Rect.fromCenter(
            center: rect.center,
            width: widget.geometry.bounds.width,
            height: widget.geometry.bounds.height,
          );
    final host = resolvePopupHost(context);
    _overlaySensorTheme = scope!.theme.effectiveSensor;
    _overlayPopupTheme = scope.theme.effectivePopup;
    _overlayTextColor = scope.theme.textColor;
    _overlayLabelStyle = _labelStyle(scope);
    final session = SensorPressSession(
      pointer: event.pointer,
      sensorId: widget.sensorId,
      controller: controller,
      sensorRect: frameRect,
      popupRect: host.origin & host.size,
      popupTopInset: host.origin.dy + host.topInset,
      scaleFactor: scope.scaleFactor,
      longPressDuration: scope.longPressDuration,
      feedback: scope.feedback,
      rotation: widget.geometry.rotation,
    );
    final bound = _owner.bind(session);
    _session = bound;
    if (!identical(bound, session)) return;
    bound.onFinished = _onSessionFinished;
    bound.start(event);
    if (mounted) setState(() {});
    _syncGestureOverlay();
  }

  void _handlePointerMove(PointerMoveEvent event) {
    if (_sharedOwner == null) _localOwner.handlePointerMove(event);
  }

  void _handlePointerUp(PointerUpEvent event) {
    if (_selectDownPointer == event.pointer) {
      final down = _selectDownPosition;
      setState(() {
        _selectDownPointer = null;
        _selectDownPosition = null;
        _selectDown = false;
      });
      if (down != null && (event.position - down).distance <= kTouchSlop) {
        _selectThis();
      }
      return;
    }
    if (_sharedOwner == null) _localOwner.handlePointerUp(event);
  }

  void _handlePointerCancel(PointerCancelEvent event) {
    if (_selectDownPointer == event.pointer) {
      setState(() {
        _selectDownPointer = null;
        _selectDownPosition = null;
        _selectDown = false;
      });
      return;
    }
    if (_sharedOwner == null) _localOwner.handlePointerCancel(event);
  }

  /// Shows what the held sensor draws above the keys: the round arrow pad of
  /// a pointing stick, or the arc of an open radial menu.
  ///
  /// It lives in the app's overlay so it can reach past the sensor's own box,
  /// and it ignores pointers: the finger keeps driving the sensor below.
  void _syncGestureOverlay() {
    final engine = _slot?.engine;
    final showsMenu =
        engine != null && engine.hasContacts && engine.visuals.isRadialMenuOpen;
    final showsStickPad =
        engine != null &&
        engine.hasContacts &&
        engine.sensor is PointingStickSensor &&
        engine.binding is DirectionBinding;
    if ((!showsMenu && !showsStickPad) || !mounted) {
      _removeGestureOverlay();
      return;
    }
    final overlay = Overlay.maybeOf(context);
    if (overlay == null) return;
    final entry = _gestureOverlay;
    if (entry == null) {
      _gestureOverlay = OverlayEntry(builder: _buildGestureOverlay);
      overlay.insert(_gestureOverlay!);
    } else {
      entry.markNeedsBuild();
    }
  }

  void _removeGestureOverlay() {
    final entry = _gestureOverlay;
    _gestureOverlay = null;
    if (entry == null) return;
    try {
      entry.remove();
    } catch (_) {
      // The overlay is already gone, with nothing left to remove.
    }
    entry.dispose();
  }

  Widget _buildGestureOverlay(BuildContext context) {
    final engine = _slot?.engine;
    if (engine == null) return const SizedBox.shrink();
    if (engine is RadialMenuEngine) return _buildRadialMenu(context, engine);
    return _buildStickPad(engine);
  }

  Widget _buildStickPad(SensorEngine engine) {
    final visuals = engine.visuals;
    final down = visuals.downPosition;
    if (down == null) return const SizedBox.shrink();
    final radius = 56.0 * engine.environment.scaleFactor;
    final origin = engine.environment.popupRect.topLeft;
    return IgnorePointer(
      child: ExcludeSemantics(
        child: Stack(
          children: [
            Positioned(
              left: down.dx - origin.dx - radius,
              top: down.dy - origin.dy - radius,
              width: radius * 2,
              height: radius * 2,
              child: PointingStickPad(
                key: const ValueKey('pointing-stick-overlay'),
                visuals: visuals,
                sensorTheme: _overlaySensorTheme,
                surface:
                    _overlayPopupTheme.backgroundColor ??
                    _overlaySensorTheme.backgroundColor ??
                    const Color(0xFF000000),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRadialMenu(BuildContext context, RadialMenuEngine engine) {
    final visuals = engine.visuals;
    final down = visuals.downPosition;
    final sensor = engine.sensor;
    if (!visuals.isRadialMenuOpen ||
        down == null ||
        sensor is! RadialMenuSensor) {
      return const SizedBox.shrink();
    }
    final items = engine.items;
    final environment = engine.environment;
    final scale = environment.scaleFactor;
    final popupRect = environment.popupRect;
    final geometry = RadialMenuGeometry(
      downPosition: down,
      popupRect: popupRect,
      topInset: environment.popupTopInset,
      itemCount: items.length,
      sweepAngle: sensor.sweepAngle * math.pi / 180,
      radius: sensor.radius * scale,
      itemSize: RadialMenuGeometry.itemSizeFor(scale),
    );
    return IgnorePointer(
      child: ExcludeSemantics(
        child: RadialMenuPopup(
          key: LayeredKeyboardWidgetKeys.radialMenu,
          geometry: geometry,
          items: items,
          highlightedIndex: visuals.highlightedRadialItem,
          sensorTheme: _overlaySensorTheme,
          popupTheme: _overlayPopupTheme,
          textColor: _overlayTextColor,
          labelStyle: _overlayLabelStyle,
          scaleFactor: scale,
          origin: popupRect.topLeft,
        ),
      ),
    );
  }

  bool get _isKeySized => widget.geometry.isKeySized;

  /// The size of the face, inside the slot's own inset.
  Size get _faceSize {
    final bounds = widget.geometry.bounds.size;
    final inset = widget.geometry.faceInset;
    return Size(
      bounds.width - inset.horizontal,
      bounds.height - inset.vertical,
    );
  }

  /// A select key on a focused custom sensor taps its press key, as a
  /// select key on a focused key taps the key.
  KeyEventResult _handleFocusKey(FocusNode node, KeyEvent event) {
    final isSelect =
        event.logicalKey == LogicalKeyboardKey.enter ||
        event.logicalKey == LogicalKeyboardKey.select ||
        event.logicalKey == LogicalKeyboardKey.space;
    if (!isSelect || event is! KeyDownEvent) return KeyEventResult.ignored;
    if (LayeredKeyboardScope.of(context).interaction ==
        KeyboardInteraction.select) {
      _selectThis();
      return KeyEventResult.handled;
    }
    if (LayeredKeyboardScope.of(context).interaction ==
        KeyboardInteraction.display) {
      return KeyEventResult.ignored;
    }
    _slot?.engine?.tapPressKey();
    return KeyEventResult.handled;
  }

  /// [face] with this sensor's mark over it: tint and border, then
  /// the badge in a square a quarter of the slot's shorter side.
  /// Paint only; the face and its touch area are untouched.
  Widget _withMark(Widget face, LayeredKeyboardScope scope) {
    final mark = scope.marks?[widget.sensorId];
    if (mark == null) return face;
    final kindStyle = mark.kind == null
        ? null
        : scope.theme.effectiveMark.styleFor(mark.kind!);
    final style = mark.style == null ? kindStyle : mark.style!.over(kindStyle);
    final badge = mark.badge;
    if (style == null && badge == null) return face;
    final borderRadius = _borderRadius(
      scope.theme.effectiveSensor,
      scope.scaleFactor,
    );
    final slotSize = widget.geometry.bounds.size;
    final side = math.min(slotSize.width, slotSize.height) / 4;
    return Stack(
      children: [
        face,
        if (style?.color != null || style?.border != null)
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: style?.color,
                  borderRadius: borderRadius,
                  border: style?.border == null
                      ? null
                      : Border.fromBorderSide(style!.border!),
                ),
              ),
            ),
          ),
        if (badge != null)
          Positioned.fill(
            child: IgnorePointer(
              child: Align(
                alignment: mark.badgeAlignment,
                child: SizedBox.square(dimension: side, child: badge),
              ),
            ),
          ),
      ],
    );
  }

  /// The corners of a plain sensor. A key-sized one matches the keys, whose
  /// corners follow the keyboard's scale.
  BorderRadiusGeometry _borderRadius(
    KeyboardSensorTheme theme,
    double scaleFactor,
  ) {
    final radius = theme.borderRadius ?? BorderRadius.zero;
    return _isKeySized ? radius * scaleFactor : radius;
  }

  /// The custom actions that let a screen reader operate the sensor.
  Map<CustomSemanticsAction, VoidCallback> _customActions() {
    final engine = _slot?.engine;
    if (engine == null) return const {};
    final steps = {
      const CustomSemanticsAction(label: 'Increase'): engine.increase,
      const CustomSemanticsAction(label: 'Decrease'): engine.decrease,
    };
    final key = engine.pressKeyBinding;
    // A press key without a spoken name gets no custom action: an empty
    // label is an assertion in CustomSemanticsAction.
    final pressLabel = key?.semanticLabel ?? key?.action.defaultSemanticLabel;
    return {
      ...switch (engine.sensor) {
        TouchpadSensor() => _touchpadActions(engine),
        JoystickSensor(isSelfCentering: false) => steps,
        TriggerSensor() ||
        WheelSensor() ||
        RotaryEncoderSensor() ||
        ValueSensor() ||
        CustomSensor() => steps,
        _ => const {},
      },
      ..._bindingActions(engine),
      if (key != null && pressLabel != null && pressLabel.isNotEmpty)
        CustomSemanticsAction(label: pressLabel): engine.tapPressKey,
    };
  }

  static Map<CustomSemanticsAction, VoidCallback> _touchpadActions(
    SensorEngine engine,
  ) => engine is! TouchpadEngine || engine.binding is! TouchpadBinding
      ? const {}
      : {
          const CustomSemanticsAction(label: 'Click'): engine.click,
          const CustomSemanticsAction(label: 'Right click'): () =>
              engine.click(isRight: true),
        };

  Map<CustomSemanticsAction, VoidCallback> _bindingActions(
    SensorEngine engine,
  ) {
    final runtime = KeyboardRuntime.of(
      LayeredKeyboardScope.of(context).controller,
    );
    VoidCallback tap(KeyBinding key) =>
        () => runtime.tapBindingForOutput(key);
    return switch (engine.binding) {
      DirectionBinding(:final up, :final down, :final left, :final right) => {
        for (final (direction, action) in [
          (SensorDirection.up, up),
          (SensorDirection.down, down),
          (SensorDirection.left, left),
          (SensorDirection.right, right),
        ])
          if (action != null && action is! NoopAction)
            CustomSemanticsAction(label: _directionLabel(direction, action)):
                tap(keyForDirection(action)),
      },
      RadialMenuBinding(:final items) => {
        for (final item in items)
          CustomSemanticsAction(label: item.effectiveSemanticLabel): tap(
            KeyBinding(
              action: item.action,
              label: item.label,
              icon: item.effectiveIcon,
              semanticLabel: item.semanticLabel,
            ),
          ),
      },
      _ => const {},
    };
  }

  /// The direction alone when it does what it says, such as an arrow key.
  static String _directionLabel(
    SensorDirection direction,
    KeyboardAction action,
  ) => action == direction.binding.action || action is GamepadDPadAction
      ? direction.semanticLabel
      : '${direction.semanticLabel}, ${action.defaultSemanticLabel}';

  /// What a screen reader announces for a sensor that has a value.
  String? _semanticsValue(KeyboardSensor sensor, SensorPressVisuals visuals) =>
      switch (sensor) {
        TriggerSensor() || ValueSensor() => '${(visuals.value * 100).round()}%',
        WheelSensor() => '${visuals.detentFraction.toStringAsFixed(2)} detents',
        JoystickSensor(isSelfCentering: false) =>
          '${visuals.vector.dx.toStringAsFixed(2)}, '
              '${visuals.vector.dy.toStringAsFixed(2)}',
        _ => null,
      };

  @override
  Widget build(BuildContext context) {
    final scope = LayeredKeyboardScope.of(context);
    _shownMark = scope.marks?[widget.sensorId];
    final sensorTheme = scope.theme.effectiveSensor;
    final engine = _slot?.engine;
    final sensor = _sensor;
    final interaction = scope.interaction;
    final isPressed = (engine?.hasContacts ?? false) || _selectDown;
    final visuals = engine?.visuals ?? const SensorPressVisuals();
    var label = sensor.semanticLabel ?? sensor.defaultSemanticLabel;
    final markLabel = scope.marks?[widget.sensorId]?.resolvedSemanticLabel(
      scope.strings,
    );
    if (markLabel != null && markLabel.isNotEmpty) {
      label = label.isEmpty ? markLabel : '$label, $markLabel';
    }
    final Map<CustomSemanticsAction, VoidCallback> actions;
    if (interaction == KeyboardInteraction.display) {
      actions = const {};
    } else if (interaction == KeyboardInteraction.select) {
      actions = {
        CustomSemanticsAction(label: scope.strings.select): _selectThis,
      };
    } else {
      actions = _customActions();
    }
    final value = _semanticsValue(sensor, visuals);
    final custom = sensor is CustomSensor ? sensor : null;

    Widget face = Padding(
      padding: widget.geometry.faceInset,
      child: custom != null && engine != null
          ? custom.buildFace(
              context,
              SensorFaceDetails(
                engine: engine,
                theme: sensorTheme,
                shape: widget.geometry.shape,
                size: _faceSize,
                isFocused: _isFocused,
                isPressed: isPressed,
                isDisabled: engine.binding == null,
              ),
            )
          : SensorFace(
              sensor: sensor,
              binding: engine?.binding,
              label: engine?.label ?? sensor.label,
              visuals: visuals,
              isPressed: isPressed,
              outline: SensorOutline(
                shape: widget.geometry.shape,
                borderRadius: _borderRadius(sensorTheme, scope.scaleFactor),
                textDirection:
                    Directionality.maybeOf(context) ?? TextDirection.ltr,
              ),
              theme: sensorTheme,
              labelStyle: _labelStyle(scope),
              scaleFactor: scope.scaleFactor,
              iconColor:
                  scope.theme.actionIconColor ??
                  scope.theme.iconColor ??
                  scope.theme.textColor,
              isFloating: widget.geometry.isFloating,
              isKeySized: _isKeySized,
              // A sensor is a surface, not a keycap: it keeps the flat
              // cap's shadow, the theme's when its keycap is flat and the
              // default one otherwise. Sensor painters are its own.
              shadows: _isKeySized
                  ? keycapShadows(
                      scope.theme.keycap is FlatKeycap
                          ? scope.theme.keycap as FlatKeycap
                          : FlatKeycap(elevation: scope.scaleFactor),
                      isPressed: isPressed,
                      scaleFactor: scope.scaleFactor,
                    )
                  : const [],
            ),
    );
    face = _withMark(face, scope);
    // A turned sensor's box is its turned bounds, with its unrotated
    // face centred and turned inside it; contacts arrive in the face's
    // own frame either way. With an upright label the whole face is
    // counter-turned inside the turn, so it reads upright.
    if (widget.geometry.rotation != 0) {
      final turn = widget.geometry.rotation;
      face = Center(
        child: SizedBox.fromSize(
          size: widget.geometry.bounds.size,
          child: RotatedPaint(
            rotation: turn,
            child: widget.geometry.isLabelUpright
                ? Transform.rotate(
                    angle: -turn,
                    alignment: Alignment.center,
                    child: face,
                  )
                : face,
          ),
        ),
      );
    }
    if (custom != null && custom.enableFocus) {
      face = Focus(
        canRequestFocus:
            interaction != KeyboardInteraction.display &&
            (scope.enableFocusNavigation ||
                interaction == KeyboardInteraction.select),
        skipTraversal:
            interaction == KeyboardInteraction.display ||
            !(scope.enableFocusNavigation ||
                interaction == KeyboardInteraction.select),
        onFocusChange: (focused) {
          if (!mounted || focused == _isFocused) return;
          setState(() => _isFocused = focused);
        },
        onKeyEvent: _handleFocusKey,
        child: face,
      );
    }

    return Semantics(
      container: true,
      label: label,
      value: value,
      onTap: interaction == KeyboardInteraction.select ? _selectThis : null,
      customSemanticsActions: actions.isEmpty ? null : actions,
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: _handlePointerDown,
        onPointerMove: _handlePointerMove,
        onPointerUp: _handlePointerUp,
        onPointerCancel: _handlePointerCancel,
        child: interaction == KeyboardInteraction.typing
            ? RawGestureDetector(
                behavior: HitTestBehavior.opaque,
                // A sensor owns every drag that starts on it. The eager
                // recognizer wins the arena at pointer-down, so a scroll
                // strip or the pinned grid above it never turns the drag
                // into a scroll.
                gestures: {
                  EagerGestureRecognizer:
                      GestureRecognizerFactoryWithHandlers<
                        EagerGestureRecognizer
                      >(
                        () => EagerGestureRecognizer(),
                        (EagerGestureRecognizer instance) {},
                      ),
                },
                child: face,
              )
            : face,
      ),
    );
  }
}
