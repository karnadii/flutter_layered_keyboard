import '../input/text_target.dart';
import '../models/layered_keyboard_event.dart';
import 'input_composer.dart';

/// A stage of the [InputComposer] pipeline that may rewrite what a key
/// types.
///
/// The composer calls [handle] for text-editing events, in order, inside
/// the same batch as the rest of the pipeline; the first stage that
/// returns true consumes the event. A host can plug in composition rules
/// of its own — dead keys, transliteration, a dictionary, an input method
/// or an autocorrect policy:
///
/// ```dart
/// class MyStage implements InputStage {
///   @override
///   bool handle(LayeredKeyboardEvent event, TextTarget target) {
///     // Edit the target and return true when nothing else should run.
///     return false;
///   }
///
///   @override
///   void reset() {}
///
///   @override
///   void dispose() {}
/// }
/// ```
///
/// The pipeline only calls stages for fields that allow word work:
/// obscured fields, fields with autocorrect off and non-prose input types
/// are skipped. Shift, Caps Lock and layer changes keep the word; a moved
/// cursor, a new selection, undo and redo, another field or an outside
/// edit end it, calling [reset]. A language can carry its own stages with
/// `KeyboardLanguage.createInputStages`; they run after the composer's
/// own stages.
abstract interface class InputStage {
  /// Handles [event] and may edit [target].
  ///
  /// Runs inside the pipeline's batch, so the field hears once. Return true
  /// when the event is consumed and the pipeline must not edit the text
  /// further; return false to let the next stage, the double-space period
  /// and the edit stage run.
  bool handle(LayeredKeyboardEvent event, TextTarget target);

  /// Forgets the current word.
  ///
  /// Called when the field, the cursor or the text changes elsewhere.
  void reset();

  /// Releases whatever the stage holds, such as a timer or a subscription.
  ///
  /// The composer that owns the stage calls this when it is disposed;
  /// stages a language contributed are disposed when the language leaves.
  void dispose();
}
