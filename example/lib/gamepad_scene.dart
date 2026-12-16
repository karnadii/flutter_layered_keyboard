import 'package:flutter_layered_keyboard_devices/flutter_layered_keyboard_devices.dart';
import 'package:material_ui/material_ui.dart';

/// Where the scene's rings appear, as fractions of its size, in order.
const gamepadSceneTargets = <Offset>[
  Offset(0.78, 0.34),
  Offset(0.20, 0.75),
  Offset(0.65, 0.80),
  Offset(0.35, 0.30),
  Offset(0.85, 0.60),
  Offset(0.15, 0.45),
];

/// A small playfield the sticks drive.
///
/// The left stick's lean is the bright dot's place and the right stick's is
/// the dim one's, so leaning a stick moves its dot across the field the way
/// it would move a character. Reaching the ring collects it; the page owns
/// the score and calls [onCollect] back, guarded so a build that still
/// overlaps cannot collect twice.
class GamepadScene extends StatelessWidget {
  const GamepadScene({
    super.key,
    required this.state,
    required this.score,
    required this.targetFraction,
    required this.onCollect,
    this.showRightDot = true,
  });

  /// The live gamepad snapshot the dots follow.
  final EmulatedGamepadState state;

  /// Rings collected so far.
  final int score;

  /// The current ring's place, as a fraction of the field.
  final Offset targetFraction;

  /// Called while the left dot reaches the ring.
  final VoidCallback onCollect;

  /// Whether the pad has a right stick to follow.
  final bool showRightDot;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return SizedBox(
      height: 132,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final size = Size(constraints.maxWidth, constraints.maxHeight);
          final player = _stickOffset(state.leftStick, size);
          final target = Offset(
            targetFraction.dx * size.width,
            targetFraction.dy * size.height,
          );
          if ((player - target).distance < 30) onCollect();

          return Container(
            decoration: BoxDecoration(
              color: colors.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: colors.outlineVariant),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Stack(
                children: [
                  Positioned.fill(
                    child: CustomPaint(
                      painter: _DotGridPainter(colors.outlineVariant),
                    ),
                  ),
                  Positioned(
                    left: target.dx - 14,
                    top: target.dy - 14,
                    child: Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: colors.error, width: 2.5),
                      ),
                      child: Center(
                        child: Container(
                          width: 6,
                          height: 6,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: colors.error,
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (showRightDot)
                    Positioned(
                      left: _stickOffset(state.rightStick, size).dx - 6,
                      top: _stickOffset(state.rightStick, size).dy - 6,
                      child: Container(
                        width: 12,
                        height: 12,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: colors.surfaceContainerHighest,
                          border: Border.all(
                            color: colors.onSurfaceVariant,
                            width: 2,
                          ),
                        ),
                      ),
                    ),
                  Positioned(
                    left: player.dx - 9,
                    top: player.dy - 9,
                    child: Container(
                      width: 18,
                      height: 18,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: colors.primary,
                        border: Border.all(color: Colors.white, width: 2),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 12,
                    top: 10,
                    child: Text(
                      'Left stick drives the dot to the ring',
                      style: Theme.of(context).textTheme.labelSmall
                          ?.copyWith(color: colors.onSurfaceVariant),
                    ),
                  ),
                  Positioned(
                    right: 12,
                    top: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: colors.primary,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        'Score $score',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: colors.onPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  static Offset _stickOffset(({double x, double y}) stick, Size size) => Offset(
    size.width / 2 + stick.x * (size.width / 2 - 20),
    size.height / 2 + stick.y * (size.height / 2 - 20),
  );
}

/// A faint dot grid behind the playfield.
class _DotGridPainter extends CustomPainter {
  const _DotGridPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color.withValues(alpha: 0.55);
    for (var x = 11.0; x < size.width; x += 22) {
      for (var y = 11.0; y < size.height; y += 22) {
        canvas.drawCircle(Offset(x, y), 1.2, paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DotGridPainter oldDelegate) => oldDelegate.color != color;
}
