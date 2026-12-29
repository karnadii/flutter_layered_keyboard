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
/// class MyStage extends InputStage {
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
/// The pipeline skips stages for fields that forbid word work, such as
/// obscured fields and fields with autocorrect off, except the stages that
/// compose a script ([isScriptComposition]). Shift, Caps Lock and layer
/// changes keep the word. Moving the cursor or selecting with a key, a paste
/// and the field's action finish it, calling [finish] and then [reset]. Undo
/// and redo, another field and an outside edit end it, calling only [reset]. A language can carry its own stages with
/// `KeyboardLanguage.createInputStages`; they run after the composer's
/// own stages.
abstract base class InputStage {
  /// A constant base for stages that hold no fields, such as the default
  /// composing stage.
  const InputStage();

  /// Whether this stage performs script composition, such as Hangul, dead
  /// keys or Telex, rather than word-level editing or autocorrect.
  ///
  /// Script stages also run in `TextInputType.name`, `streetAddress`,
  /// `webSearch` and fields with autocorrect off. They stay off in password
  /// fields and in fields for e-mail addresses, URLs, numbers, phone numbers
  /// and dates, which are typed in Latin letters and digits. Other stages only
  /// run where word work is allowed. Defaults to false.
  bool get isScriptComposition => false;

  /// Handles [event] and may edit [target].
  ///
  /// Runs inside the pipeline's batch, so the field hears once. Return true
  /// when the event is consumed and the pipeline must not edit the text
  /// further; return false to let the next stage, the double-space period
  /// and the edit stage run.
  bool handle(LayeredKeyboardEvent event, TextTarget target);

  /// Commits any composition in progress on [target], as when the cursor
  /// moves, the field is submitted, or the stage is swapped for another
  /// language's stages.
  ///
  /// A stage that keeps a composing range open overrides it to clear the
  /// range without deleting the composed text; the default does nothing.
  void finish(TextTarget target) {}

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
