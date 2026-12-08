import '../input/text_target.dart';
import '../models/layered_keyboard_event.dart';
import 'input_composer.dart';

/// A stage of the [InputComposer] pipeline that owns the word being typed.
///
/// The composer calls [handle] for text-editing events, inside the same batch
/// as the rest of the pipeline, and [reset] whenever the word ends. A host can
/// plug in its own word composer, an input method or an autocorrect policy:
///
/// ```dart
/// class MyWordComposer implements WordComposer {
///   @override
///   bool handle(LayeredKeyboardEvent event, TextTarget target) {
///     // Edit the target and return true when nothing else should run.
///     return false;
///   }
///
///   @override
///   void reset() {}
/// }
/// ```
///
/// The pipeline only calls it for fields that allow word work: obscured
/// fields, fields with autocorrect off and non-prose input types are skipped.
/// Shift, Caps Lock and layer changes keep the word; a moved cursor, a new
/// selection, undo and redo, another field or an outside edit end it.
abstract interface class WordComposer {
  /// Handles [event] and may edit [target].
  ///
  /// Runs inside the pipeline's batch, so the field hears once. Return true
  /// when the event is consumed and the pipeline must not edit the text
  /// further; return false to let it run the punctuation and edit stages.
  bool handle(LayeredKeyboardEvent event, TextTarget target);

  /// Forgets the current word.
  ///
  /// Called when the field, the cursor or the text changes elsewhere.
  void reset();
}
