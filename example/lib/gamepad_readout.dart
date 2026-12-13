import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard_devices/flutter_layered_keyboard_devices.dart';
import 'package:material_ui/material_ui.dart';

/// A small picture of the emulated gamepad, as a host would see it.
class GamepadReadout extends StatelessWidget {
  const GamepadReadout({super.key, required this.state});

  final EmulatedGamepadState state;

  @override
  Widget build(BuildContext context) {
    final throttle = state.auxiliaryAxes[AuxiliaryAxis.throttle];
    return ExcludeSemantics(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 8,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 12,
              children: [
                if (throttle != null)
                  _TriggerMeter(label: 'THR', value: throttle),
                _TriggerMeter(label: 'LT', value: state.leftTrigger),
                _StickDial(label: 'L', stick: state.leftStick),
                _HatDial(hat: state.hat),
                _StickDial(label: 'R', stick: state.rightStick),
                _TriggerMeter(label: 'RT', value: state.rightTrigger),
              ],
            ),
            SizedBox(
              width: 320,
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                alignment: WrapAlignment.center,
                children: [
                  for (final (button, label) in _buttonLabels)
                    _ButtonPill(label: label, isHeld: state.isHeld(button)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Every button a style can press, with the label a pad would print.
/// `L2`/`R2` are the triggers' digital clicks and `CTR` the D-pad centre.
const _buttonLabels = <(GamepadButton, String)>[
  (GamepadButton.south, 'A'),
  (GamepadButton.east, 'B'),
  (GamepadButton.west, 'X'),
  (GamepadButton.north, 'Y'),
  (GamepadButton.leftShoulder, 'L1'),
  (GamepadButton.rightShoulder, 'R1'),
  (GamepadButton.leftStickPress, 'L3'),
  (GamepadButton.rightStickPress, 'R3'),
  (GamepadButton.select, 'SEL'),
  (GamepadButton.start, 'START'),
  (GamepadButton.home, 'HOME'),
  (GamepadButton.misc1, 'CTR'),
  (GamepadButton.misc2, 'L2'),
  (GamepadButton.misc3, 'R2'),
];

/// One button of the strip, lit while [isHeld].
class _ButtonPill extends StatelessWidget {
  const _ButtonPill({required this.label, required this.isHeld});

  final String label;
  final bool isHeld;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: isHeld ? colors.primary : colors.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: isHeld ? colors.onPrimary : colors.onSurfaceVariant,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _Caption extends StatelessWidget {
  const _Caption(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: Theme.of(context).textTheme.labelSmall
        ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
  );
}

class _TriggerMeter extends StatelessWidget {
  const _TriggerMeter({required this.label, required this.value});

  final String label;
  final double value;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      spacing: 4,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(7),
          child: Container(
            width: 14,
            height: 56,
            color: colors.surfaceContainerHighest,
            alignment: Alignment.bottomCenter,
            child: FractionallySizedBox(
              heightFactor: value,
              child: ColoredBox(
                color: colors.primary,
                child: const SizedBox.expand(),
              ),
            ),
          ),
        ),
        _Caption(label),
      ],
    );
  }
}

/// A round dial that the stick and the hat share.
class _Dial extends StatelessWidget {
  const _Dial({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    spacing: 4,
    children: [
      Container(
        width: 56,
        height: 56,
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          shape: BoxShape.circle,
        ),
        child: child,
      ),
      _Caption(label),
    ],
  );
}

class _StickDial extends StatelessWidget {
  const _StickDial({required this.label, required this.stick});

  final String label;
  final ({double x, double y}) stick;

  @override
  Widget build(BuildContext context) => _Dial(
    label: label,
    child: Align(
      alignment: Alignment(stick.x, stick.y),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.primary,
          shape: BoxShape.circle,
        ),
        child: const SizedBox.square(dimension: 14),
      ),
    ),
  );
}

class _HatDial extends StatelessWidget {
  const _HatDial({required this.hat});

  final HatSwitchPosition hat;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return _Dial(
      label: 'Hat',
      child: Stack(
        children: [
          for (final (name, icon, alignment) in const [
            ('up', Icons.arrow_drop_up, Alignment(0, -1.4)),
            ('down', Icons.arrow_drop_down, Alignment(0, 1.4)),
            ('left', Icons.arrow_left, Alignment(-1.4, 0)),
            ('right', Icons.arrow_right, Alignment(1.4, 0)),
          ])
            Align(
              alignment: alignment,
              child: Icon(
                icon,
                size: 22,
                // The diagonals are named after both their sides.
                color: hat.name.toLowerCase().contains(name)
                    ? colors.primary
                    : colors.outline,
              ),
            ),
        ],
      ),
    );
  }
}
