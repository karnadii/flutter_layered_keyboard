import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:material_ui/material_ui.dart';

/// A small picture of the emulated gamepad, as a host would see it.
class GamepadReadout extends StatelessWidget {
  const GamepadReadout({super.key, required this.state});

  final EmulatedGamepadState state;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 12,
          children: [
            _TriggerMeter(label: 'LT', value: state.leftTrigger),
            _StickDial(label: 'L', stick: state.leftStick),
            _HatDial(hat: state.hat),
            _StickDial(label: 'R', stick: state.rightStick),
            _TriggerMeter(label: 'RT', value: state.rightTrigger),
          ],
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
