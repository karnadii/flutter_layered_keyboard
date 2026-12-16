import '../models/key_binding.dart';
import '../models/keyboard_action.dart';
import '../models/layered_keyboard_event.dart';

/// The deepest macro nesting that is expanded.
const int maxMacroDepth = 16;

/// [event], or each step of its macro sequence in order.
///
/// Nested sequences are flattened up to [maxMacroDepth] levels; a sequence
/// deeper than that is dropped. A step keeps the layer of [event] and gets the
/// character of a character action, as the keyboard would have sent it.
Iterable<LayeredKeyboardEvent> expandMacroSequence(
  LayeredKeyboardEvent event, [
  int depth = 0,
]) sync* {
  final action = event.effectiveAction;
  if (action is! MacroSequenceAction) {
    yield event;
    return;
  }
  if (depth >= maxMacroDepth) return;
  for (final step in action.actions) {
    yield* expandMacroSequence(
      LayeredKeyboardEvent(
        type: LayeredKeyboardEventType.keyTap,
        binding: KeyBinding(action: step),
        layerName: event.layerName,
        character: step is CharacterAction ? step.character : null,
      ),
      depth + 1,
    );
  }
}
