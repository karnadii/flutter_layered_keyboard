import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../models/keyboard_action.dart';
import 'layered_keyboard_scope.dart';

/// A strip of chips naming the active modifiers, and optionally the active
/// layers.
///
/// Pass it to `LayeredKeyboard.modifierBar`, or place it anywhere below a
/// [LayeredKeyboardScope].
class ModifierIndicatorBar extends StatelessWidget {
  /// Creates the bar.
  const ModifierIndicatorBar({
    super.key,
    this.reserveSpace = true,
    this.showActiveLayers = false,
  });

  /// Whether to keep its height while there is nothing to show, so the keys do
  /// not move.
  final bool reserveSpace;

  /// Whether to add a chip for each active layer other than the default one.
  final bool showActiveLayers;

  /// The height the bar takes at [scaleFactor] with the ambient text size.
  @internal
  static double slotHeight(BuildContext context, double scaleFactor) =>
      MediaQuery.textScalerOf(context).scale(24).clamp(24.0, 96.0) *
      scaleFactor;

  @override
  Widget build(BuildContext context) {
    final scope = LayeredKeyboardScope.of(context);
    final controller = scope.controller;
    final theme = scope.theme;
    final scaleFactor = scope.scaleFactor;
    final height = slotHeight(context, scaleFactor);
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final activeModifiers = controller.activeModifiers;
        final activeNonDefaultLayers = showActiveLayers
            ? controller.activeLayerNames
                  .where((l) => l != controller.keymap.defaultLayerName)
                  .toList()
            : const <String>[];

        if (activeModifiers.isEmpty &&
            !controller.isShifted &&
            !controller.isCapsLockShown &&
            activeNonDefaultLayers.isEmpty) {
          return reserveSpace
              ? SizedBox(height: height)
              : const SizedBox.shrink();
        }

        final sf = scaleFactor;
        final modifierBarTheme = theme.effectiveModifierBar;
        final barColor =
            modifierBarTheme.backgroundColor ?? theme.backgroundColor;
        final chipColor = modifierBarTheme.chipColor ?? theme.keyPressedColor;
        final textColor = modifierBarTheme.textColor ?? theme.textColor;
        final textStyle =
            modifierBarTheme.textStyle ??
            TextStyle(
              color: textColor,
              fontSize: 11 * sf,
              fontWeight: FontWeight.w600,
            );

        final chips = <Widget>[];
        if (controller.isCapsLockShown) {
          chips.add(_buildChip('CAPS', chipColor, textStyle, sf));
        } else if (controller.isShifted) {
          chips.add(_buildChip('SHIFT', chipColor, textStyle, sf));
        }
        for (final m in activeModifiers) {
          if (m == ModifierType.shift) continue;
          chips.add(_buildChip(m.name.toUpperCase(), chipColor, textStyle, sf));
        }
        for (final layerName in activeNonDefaultLayers) {
          chips.add(
            _buildChip(layerName.toUpperCase(), chipColor, textStyle, sf),
          );
        }

        return ConstrainedBox(
          constraints: BoxConstraints(minHeight: height),
          child: Center(
            child: Container(
              width: double.infinity,
              color: barColor,
              padding: EdgeInsets.symmetric(
                horizontal: 8 * sf,
                vertical: 2 * sf,
              ),
              child: Wrap(spacing: 4 * sf, runSpacing: 2 * sf, children: chips),
            ),
          ),
        );
      },
    );
  }

  Widget _buildChip(String label, Color color, TextStyle style, double sf) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 6 * sf, vertical: 2 * sf),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(4 * sf),
      ),
      child: Text(label, style: style),
    );
  }
}
