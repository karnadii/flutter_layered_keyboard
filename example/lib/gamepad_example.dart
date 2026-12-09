import 'dart:math' as math;

import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:material_ui/material_ui.dart';

import 'gamepad_layouts.dart';

/// Four gamepad-style demos: offset sticks, symmetric sticks, a handheld and
/// twin trackpads.
///
/// Each style is a freely placed [CanvasNode] with shaped keys and touch
/// regions. The readout shows the last key or region event and the live
/// vectors of the sticks.
class GamepadExample extends StatefulWidget {
  const GamepadExample({super.key});

  @override
  State<GamepadExample> createState() => _GamepadExampleState();
}

class _GamepadExampleState extends State<GamepadExample> {
  GamepadStyle _style = GamepadStyle.offsetSticks;
  final ValueNotifier<String> _lastEvent = ValueNotifier('Press a face button');
  final ValueNotifier<Map<String, Offset>> _stickVectors = ValueNotifier(
    const {},
  );
  final Map<GamepadStyle, LayeredKeyboardController> _controllers = {};

  /// The controller of [style], made on first use and kept until disposal.
  ///
  /// Keeping one per style means a style switch never disposes a controller
  /// that the mounted keyboard still uses.
  LayeredKeyboardController _controllerFor(GamepadStyle style) =>
      _controllers.putIfAbsent(style, () {
        final controller = LayeredKeyboardController(
          keymap: style.keymap,
          onKeyEvent: _onKeyEvent,
        );
        controller.addRegionEventListener(_onRegionEvent);
        return controller;
      });

  void _onKeyEvent(LayeredKeyboardEvent event) {
    if (event.type != LayeredKeyboardEventType.keyTap &&
        event.type != LayeredKeyboardEventType.keyRepeat) {
      return;
    }
    _lastEvent.value = switch (event.effectiveAction) {
      ArrowLeftAction() => 'Arrow left',
      ArrowRightAction() => 'Arrow right',
      ArrowUpAction() => 'Arrow up',
      ArrowDownAction() => 'Arrow down',
      CustomAction(:final id) => 'Action $id',
      _ => event.key.label ?? 'Button',
    };
  }

  /// Shows what the regions report, so their events are visible.
  void _onRegionEvent(KeyboardRegionEvent event) {
    if (event case JoystickMoveEvent(:final regionId, :final vector)) {
      _stickVectors.value = {..._stickVectors.value, regionId: vector};
    }
    _lastEvent.value = switch (event) {
      RegionTouchStartEvent(:final regionId) => 'Touch $regionId',
      RegionTouchEndEvent(:final regionId) => 'Release $regionId',
      TrackpadMoveEvent(:final delta) => 'Move ${_offsetText(delta)}',
      TrackpadScrollEvent(:final delta) => 'Scroll ${_offsetText(delta)}',
      TrackpadTapEvent() => 'Tap',
      TrackpadTwoFingerTapEvent() => 'Two-finger tap',
      JoystickMoveEvent(:final regionId, :final vector) =>
        '$regionId ${_vectorText(vector)}',
    };
  }

  void _selectStyle(GamepadStyle style) {
    if (style == _style) return;
    setState(() {
      _style = style;
      _lastEvent.value = 'Press a face button';
      _stickVectors.value = const {};
    });
  }

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.removeRegionEventListener(_onRegionEvent);
      controller.dispose();
    }
    _lastEvent.dispose();
    _stickVectors.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final theme = KeyboardTheme.fromSeed(
      seedColor: colorScheme.primary,
      brightness: colorScheme.brightness,
    );
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SegmentedButton<GamepadStyle>(
              showSelectedIcon: false,
              segments: [
                for (final style in GamepadStyle.values)
                  ButtonSegment(value: style, label: Text(style.label)),
              ],
              selected: {_style},
              onSelectionChanged: (selection) => _selectStyle(selection.single),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: Column(
            children: [
              ValueListenableBuilder<String>(
                valueListenable: _lastEvent,
                builder: (context, value, _) => Text(
                  value,
                  key: const Key('gamepad-last-event'),
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
              ),
              const SizedBox(height: 6),
              ValueListenableBuilder<Map<String, Offset>>(
                valueListenable: _stickVectors,
                builder: (context, vectors, _) => Text(
                  _stickText(vectors),
                  key: const Key('gamepad-stick-vectors'),
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final aspectRatio = _style.aspectRatio;
                final width = math.min(
                  math.min(constraints.maxWidth, 560.0),
                  constraints.maxHeight * aspectRatio,
                );
                final height = width / aspectRatio;
                return Center(
                  child: SizedBox(
                    width: width,
                    height: height,
                    child: LayeredKeyboard(
                      controller: _controllerFor(_style),
                      theme: theme,
                      width: width,
                      height: height,
                      shapeHitPolicy: KeyShapeHitPolicy.nearest,
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }

  /// The vectors of the current style's sticks, by region id.
  String _stickText(Map<String, Offset> vectors) {
    final ids = _style.keymap.defaultLayer.regions.entries
        .where((entry) => entry.value is JoystickRegion)
        .map((entry) => entry.key);
    return [
      for (final id in ids) '$id ${_vectorText(vectors[id] ?? Offset.zero)}',
    ].join('   ');
  }
}

String _vectorText(Offset vector) =>
    '${vector.dx.toStringAsFixed(2)}, ${vector.dy.toStringAsFixed(2)}';

String _offsetText(Offset delta) =>
    '${delta.dx.toStringAsFixed(0)}, ${delta.dy.toStringAsFixed(0)}';
