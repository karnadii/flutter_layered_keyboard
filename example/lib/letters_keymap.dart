import 'package:flutter/services.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:material_ui/material_ui.dart';

/// The region id of the edit menu in [lettersKeymap].
const editMenuId = 'editMenu';

const _cut = KeyboardAction.custom('cut');
const _copy = KeyboardAction.custom('copy');
const _paste = KeyboardAction.custom('paste');

/// The letters with a pointing stick that moves the cursor, and a radial menu
/// for editing.
///
/// The two sit on neighbouring corners of G and V. Null [stick] leaves the
/// stick out.
KeyboardKeymap lettersKeymap({
  PointingStickPlacement? stick = PointingStickPlacement.ghvb,
  double stickSize = UsEnKeymap.defaultPointingStickSize,
  bool hasEditMenu = true,
}) {
  final letters = stick == null
      ? UsEnKeymap.defaultKeymap
      : UsEnKeymap.withPointingStick(placement: stick, size: stickSize);
  final corner = switch (stick) {
    // It covers a part of both corners.
    PointingStickPlacement.gv => null,
    PointingStickPlacement.fgcv => PointingStickPlacement.ghvb,
    PointingStickPlacement.ghvb || null => PointingStickPlacement.fgcv,
  };
  if (!hasEditMenu || corner == null) return letters;
  return letters.withFloatingRegion(
    FloatingRegion(
      editMenuId,
      between: [for (final letter in corner.name.split('')) KeyId(letter)],
      size: UsEnKeymap.defaultPointingStickSize,
    ),
    const RadialMenuSensor(icon: Icons.edit, semanticLabel: 'Edit menu'),
    // Copy and paste are used the most, so they are nearest to straight up.
    binding: const RadialMenuBinding([
      RadialMenuItem(
        action: KeyboardAction.undo(),
        icon: Icons.undo,
        semanticLabel: 'Undo',
      ),
      RadialMenuItem(
        action: _cut,
        icon: Icons.content_cut,
        semanticLabel: 'Cut',
      ),
      RadialMenuItem(
        action: _copy,
        icon: Icons.content_copy,
        semanticLabel: 'Copy',
      ),
      RadialMenuItem(
        action: _paste,
        icon: Icons.content_paste,
        semanticLabel: 'Paste',
      ),
      RadialMenuItem(
        action: KeyboardAction.selectAll(),
        icon: Icons.select_all,
        semanticLabel: 'Select all',
      ),
    ]),
  );
}

/// Cuts, copies or pastes in [target], and says whether [event] asked for it.
///
/// The clipboard belongs to the app, so the keyboard only reports these as
/// custom actions.
bool handleClipboardAction(LayeredKeyboardEvent event, TextTarget? target) {
  final action = event.effectiveAction;
  if (action != _cut && action != _copy && action != _paste) return false;
  if (event.type != LayeredKeyboardEventType.keyTap || target == null) {
    return true;
  }
  if (action == _paste) {
    _pasteInto(target);
    return true;
  }
  final TextEditingValue(:selection, :text) = target.value;
  if (!selection.isValid || selection.isCollapsed || target.hints.isObscured) {
    return true;
  }
  Clipboard.setData(ClipboardData(text: selection.textInside(text)));
  if (action == _cut) target.replaceRange(selection, '');
  return true;
}

Future<void> _pasteInto(TextTarget target) async {
  final data = await Clipboard.getData(Clipboard.kTextPlain);
  if (data?.text case final text? when text.isNotEmpty) {
    target.commitText(text);
  }
}
