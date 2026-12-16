import 'dart:math' as math;

import 'package:flutter/services.dart' show HapticFeedback;
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard_devices/flutter_layered_keyboard_devices.dart';
import 'package:material_ui/material_ui.dart';

import 'device_event_text.dart';
import 'extensions/log_device.dart';
import 'gamepad_layouts.dart';
import 'gamepad_readout.dart';
import 'gamepad_scene.dart';

/// Four gamepad-style demos that drive an emulated gamepad.
///
/// Each style is a freely placed [CanvasNode] with shaped keys and touch
/// sensors. The scene shows what the sticks are for, the readout shows the
/// live gamepad snapshot, and the log shows the last device events. The
/// Home button rumbles the phone, as a host would command it.
class GamepadExample extends StatefulWidget {
  const GamepadExample({super.key});

  @override
  State<GamepadExample> createState() => _GamepadExampleState();
}

class _GamepadExampleState extends State<GamepadExample> {
  GamepadStyle _style = GamepadStyle.offsetSticks;
  final List<EmulatedDeviceEvent> _events = [];
  final ValueNotifier<RumbleState> _rumbleState = ValueNotifier(
    RumbleState.off,
  );
  late final _PhoneRumble _rumbleSink = _PhoneRumble(_rumbleState);
  late final EmulatedDevices _devices = EmulatedDevices(
    mouse: const EmulatedMouseConfig(),
    gamepad: const EmulatedGamepadConfig(
      auxiliaryAxes: {
        AuxiliaryAxis.throttle: AuxiliaryAxisConfig(isBipolar: false),
      },
    ),
    rumble: _rumbleSink,
  );
  final Map<GamepadStyle, LayeredKeyboardController> _controllers = {};
  final List<String> _sinkLog = [];
  bool _isDisposing = false;
  int _score = 0;
  int _targetIndex = 0;
  bool _collectQueued = false;

  @override
  void initState() {
    super.initState();
    _devices.addEventListener(_onDeviceEvent);
  }

  /// The controller of [style], made on first use and kept until disposal.
  ///
  /// Keeping one per style means a style switch never disposes a controller
  /// that the mounted keyboard still uses.
  LayeredKeyboardController _controllerFor(GamepadStyle style) =>
      _controllers.putIfAbsent(style, () {
        return LayeredKeyboardController(
          keymap: style.keymap,
          // The worked log-device example wraps the emulated source, so
          // the sink log below shows what the keyboard asks for.
          deviceOutput: LogDevice(_devices.attach(), onLog: _onSinkLog),
        );
      });

  void _onSinkLog(String entry) {
    // Disposing the controllers sends final axis values through the log
    // device; the page is already going away then.
    if (!mounted || _isDisposing) return;
    setState(() {
      _sinkLog.insert(0, entry);
      if (_sinkLog.length > 20) _sinkLog.length = 20;
    });
  }

  /// Taps the beacon action through the current style's controller, as a
  /// key with the action would.
  void _tapBeacon() => _controllerFor(_style)
      .tapBinding(const KeyBinding(action: BeaconAction(), label: 'Beacon'));

  void _onDeviceEvent(EmulatedDeviceEvent event) {
    if (!mounted) return;
    if (event is EmulatedGamepadButtonEvent &&
        event.button == GamepadButton.home &&
        event.isPressed) {
      _devices.gamepad!.setRumble(
        const RumbleState(
          lowFrequency: 0.9,
          highFrequency: 0.5,
          duration: Duration(milliseconds: 700),
        ),
      );
    }
    setState(() {
      // A sliding stick reports every step; keep only its latest value at
      // the head of the log instead of flooding it.
      if (_events.isNotEmpty && _sameStream(_events.first, event)) {
        _events[0] = event;
      } else {
        _events.insert(0, event);
      }
      if (_events.length > 20) _events.length = 20;
    });
  }

  /// Whether [a] and [b] stream from the same axis or pointer.
  static bool _sameStream(EmulatedDeviceEvent a, EmulatedDeviceEvent b) =>
      switch ((a, b)) {
        (GamepadAxisEvent(axis: final x), GamepadAxisEvent(axis: final y)) =>
          x == y,
        (
          GamepadAuxiliaryAxisEvent(axis: final x),
          GamepadAuxiliaryAxisEvent(axis: final y),
        ) =>
          x == y,
        (MouseMotionEvent(), MouseMotionEvent()) => true,
        _ => false,
      };

  /// A ring reached: score it and bring the next one, once per landing.
  void _collect() {
    if (_collectQueued || !mounted) return;
    _collectQueued = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _collectQueued = false;
      if (!mounted) return;
      setState(() {
        _score++;
        _targetIndex = (_targetIndex + 1) % gamepadSceneTargets.length;
      });
    });
  }

  void _selectStyle(GamepadStyle style) {
    if (style == _style) return;
    _devices.releaseAll();
    setState(() => _style = style);
  }

  void _releaseAll() {
    _devices.releaseAll();
    _devices.gamepad!.stopRumble();
    setState(_events.clear);
  }

  @override
  void dispose() {
    _isDisposing = true;
    // Disposing a controller releases what it holds, which emits events;
    // unsubscribe first so none of them calls setState on a dying state.
    _devices.removeEventListener(_onDeviceEvent);
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    _devices.dispose();
    _rumbleState.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final muted = Theme.of(context).textTheme.bodySmall
        ?.copyWith(color: colorScheme.onSurfaceVariant);
    return LayoutBuilder(
      builder: (context, constraints) {
        final aspectRatio = _style.aspectRatio;
        final padWidth = math.min(constraints.maxWidth - 24, 560.0);
        final padHeight = padWidth / aspectRatio;
        return Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.only(bottom: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                      child: Row(
                        children: [
                          Text(
                            'Gamepad',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const Spacer(),
                          TextButton(
                            key: const Key('gamepad-release-all'),
                            onPressed: _releaseAll,
                            child: const Text('Release all'),
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: SegmentedButton<GamepadStyle>(
                          showSelectedIcon: false,
                          segments: [
                            for (final style in GamepadStyle.values)
                              ButtonSegment(
                                value: style,
                                label: Text(style.label),
                              ),
                          ],
                          selected: {_style},
                          onSelectionChanged: (selection) =>
                              _selectStyle(selection.single),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                      child: Text(
                        'Two thumbs at once: sticks, triggers and buttons '
                        'together. Home rumbles the phone.',
                        style: muted,
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                      child: ValueListenableBuilder<EmulatedGamepadState>(
                        valueListenable: _devices.gamepad!.state,
                        builder: (context, state, _) => GamepadScene(
                          state: state,
                          score: _score,
                          targetFraction: gamepadSceneTargets[_targetIndex],
                          showRightDot: _style != GamepadStyle.handheld,
                          onCollect: _collect,
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                      child: ValueListenableBuilder<EmulatedGamepadState>(
                        valueListenable: _devices.gamepad!.state,
                        builder: (context, state, _) => Column(
                          spacing: 6,
                          children: [
                            GamepadReadout(state: state),
                            Text(
                              _snapshotText(state),
                              key: const Key('gamepad-snapshot'),
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(
                                    color: colorScheme.onSurfaceVariant,
                                    // Digits of one width keep the line from
                                    // jittering.
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                            ),
                            ValueListenableBuilder<RumbleState>(
                              valueListenable: _rumbleState,
                              builder: (context, rumble, _) => Text(
                                rumble.isOff
                                    ? 'rumble off'
                                    : 'rumble low ${rumble.lowFrequency.toStringAsFixed(2)}'
                                          ' · high ${rumble.highFrequency.toStringAsFixed(2)}',
                                key: const Key('gamepad-rumble'),
                                style: muted?.copyWith(
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Events',
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                          const SizedBox(height: 8),
                          Container(
                            key: const Key('gamepad-events'),
                            width: double.infinity,
                            height: 96,
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: colorScheme.surfaceContainerHighest,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: _events.isEmpty
                                ? Text(
                                    'No events yet — press a button or '
                                    'drag a stick.',
                                    style: muted,
                                  )
                                : ListView(
                                    children: [
                                      for (final event in _events)
                                        Padding(
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 1,
                                          ),
                                          child: Text(
                                            deviceEventText(event),
                                            style: const TextStyle(
                                              fontFamily: 'monospace',
                                              fontSize: 12,
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(
                                'Sink log',
                                style: Theme.of(context).textTheme.titleSmall,
                              ),
                              const Spacer(),
                              TextButton(
                                key: const Key('log-device-beacon'),
                                onPressed: _tapBeacon,
                                child: const Text('Beacon'),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Container(
                            key: const Key('log-device-log'),
                            width: double.infinity,
                            height: 72,
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: colorScheme.surfaceContainerHighest,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: _sinkLog.isEmpty
                                ? Text(
                                    'No sink entries yet — the log device '
                                    'records what it is asked for.',
                                    style: muted,
                                  )
                                : ListView(
                                    children: [
                                      for (final entry in _sinkLog)
                                        Padding(
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 1,
                                          ),
                                          child: Text(
                                            entry,
                                            style: const TextStyle(
                                              fontFamily: 'monospace',
                                              fontSize: 12,
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Center(
                child: SizedBox(
                  width: padWidth,
                  height: padHeight,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(24),
                    child: LayeredKeyboard(
                      controller: _controllerFor(_style),
                      theme: _padTheme(colorScheme),
                      sizing: KeyboardSizing.stretched(
                        width: padWidth,
                        height: padHeight,
                      ),
                      behavior: const KeyboardBehavior(
                        shapeHitPolicy: KeyShapeHitPolicy.nearest,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Rumble out through the phone's own motor, and mirror the command into
/// [state] so the page can show it. The gamepad stops a timed rumble by
/// calling back with [RumbleState.off].
class _PhoneRumble implements RumbleFeedback {
  const _PhoneRumble(this._state);

  final ValueNotifier<RumbleState> _state;

  @override
  void rumble(RumbleState state) {
    _state.value = state;
    if (state.isOff) return;
    // A platform without a motor fails the call; that must not break play.
    HapticFeedback.vibrate().catchError((Object _) {});
  }
}

/// The seeded keyboard theme, adjusted from typing keys to pad buttons.
KeyboardTheme _padTheme(ColorScheme colorScheme) {
  final theme = KeyboardTheme.fromSeed(
    seedColor: colorScheme.primary,
    brightness: colorScheme.brightness,
  );
  return theme.copyWith(
    // Equal gaps both ways, or a square slot gives an oval button.
    horizontalKeySpacing: 4,
    verticalKeySpacing: 4,
    keyPadding: const EdgeInsets.all(1),
    // A thumb covers the button it presses, so the colour must be strong
    // enough to show around it. The sensors keep the quieter one, so a
    // touchpad lights only around the finger instead of filling solid.
    actionKeyPressedColor: colorScheme.inversePrimary,
    sensor: KeyboardSensorTheme(pressedColor: theme.actionKeyPressedColor),
  );
}

/// The live gamepad state as short lines.
String _snapshotText(EmulatedGamepadState state) {
  final buttons = state.buttons.isEmpty
      ? 'none'
      : state.buttons.map((button) => button.name).join(', ');
  final aux = state.auxiliaryAxes.entries.toList()
    ..sort((a, b) => a.key.name.compareTo(b.key.name));
  return 'buttons: $buttons\n'
      'left: ${_pairText(state.leftStick)}   '
      'right: ${_pairText(state.rightStick)}\n'
      'triggers: ${state.leftTrigger.toStringAsFixed(2)} / '
      '${state.rightTrigger.toStringAsFixed(2)}   '
      'hat: ${state.hat.name}'
      '${aux.isEmpty ? '' : '\naux ${aux.map((e) => '${e.key.name}: ${e.value.toStringAsFixed(2)}').join('  ')}'}';
}

String _pairText(({double x, double y}) pair) =>
    '${pair.x.toStringAsFixed(2)}, ${pair.y.toStringAsFixed(2)}';
