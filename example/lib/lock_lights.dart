import 'package:material_ui/material_ui.dart';

/// One lock indicator: a lamp and the key's name.
///
/// The lamp is filled in the theme's primary colour when the lock is on,
/// and outlined when it is off, with the state also in the semantics
/// label so it does not rely on colour alone.
class LockLight extends StatelessWidget {
  /// Creates a light for [label], on when [isOn].
  const LockLight({super.key, required this.label, required this.isOn});

  /// The lock's name, as on the key: "Caps", "Num" or "Scroll".
  final String label;

  /// Whether the lock is on.
  final bool isOn;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      label: '$label Lock ${isOn ? 'on' : 'off'}',
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            width: 12,
            height: 12,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isOn ? scheme.primary : Colors.transparent,
              border: Border.all(
                color: isOn ? scheme.primary : scheme.outline,
                width: 1.5,
              ),
              boxShadow: isOn
                  ? [
                      BoxShadow(
                        color: scheme.primary.withValues(alpha: 0.5),
                        blurRadius: 6,
                      ),
                    ]
                  : null,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: isOn ? scheme.onSurface : scheme.onSurfaceVariant,
              fontWeight: isOn ? FontWeight.w700 : null,
            ),
          ),
        ],
      ),
    );
  }
}

/// The Caps, Num and Scroll Lock lights of a board.
class LockLights extends StatelessWidget {
  /// Creates the three lights.
  const LockLights({
    super.key,
    required this.isCapsLock,
    required this.isNumLock,
    required this.isScrollLock,
    this.note,
  });

  /// Whether Caps Lock is on.
  final bool isCapsLock;

  /// Whether Num Lock is on.
  final bool isNumLock;

  /// Whether Scroll Lock is on.
  final bool isScrollLock;

  /// A line under the lights, such as where a platform reports none.
  final String? note;

  @override
  Widget build(BuildContext context) {
    final note = this.note;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Wrap(
          spacing: 16,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            LockLight(label: 'Caps', isOn: isCapsLock),
            LockLight(label: 'Num', isOn: isNumLock),
            LockLight(label: 'Scroll', isOn: isScrollLock),
          ],
        ),
        if (note != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              note,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
      ],
    );
  }
}
