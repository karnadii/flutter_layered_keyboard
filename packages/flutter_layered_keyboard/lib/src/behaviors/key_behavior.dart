import '../composer/keyboard_clock.dart';
import '../feedback/keyboard_feedback.dart';
import '../models/key_alternate.dart';
import '../models/key_binding.dart';
import '../models/keyboard_action.dart';

/// A key behaviour: what a press means over time.
///
/// A behaviour instance is immutable configuration. For each press it makes
/// a [KeyBehaviorState] with [createState], and the keyboard hands that state
/// a [KeyBehaviorContext] through which it taps and presses actions, arms
/// timers and reads the keyboard. A state lives until it finishes itself with
/// [KeyBehaviorContext.finish] or the press is cancelled: the key widget is
/// removed, the keymap changes, or the controller is disposed. Cancellation
/// calls [KeyBehaviorState.onCancel] and releases whatever the state still
/// holds.
///
/// Behaviour that must continue after the key is released — a tap counted
/// while a second tap may follow — simply does not finish yet: the next
/// press of the same key is delivered to the same state with one more
/// [KeyBehaviorState.onPress], and [KeyBehaviorContext.sharedState] carries
/// what the taps have counted so far across presses.
///
/// Put a behaviour on a key with `KeyboardAction.behavior` or
/// `KeyBinding.behavior`, in an alternate, a toolbar item, a radial menu
/// item or a sensor's press key. It may not nest inside a macro, a hold-tap
/// or the actions another behaviour emits; `Keymap.validate` rejects that.
///
/// ```dart
/// final class MyBehavior extends KeyBehavior {
///   const MyBehavior();
///
///   @override
///   KeyBehaviorState createState() => _MyBehaviorState();
/// }
/// ```
abstract base class KeyBehavior {
  /// Creates a behaviour.
  const KeyBehavior();

  /// Makes the state of one press of a key carrying this behaviour.
  KeyBehaviorState createState();

  /// What screen readers say for a key with this behaviour, or null to fall
  /// back to the key's label.
  String? get semanticLabel => null;

  /// The actions this behaviour may emit, for `Keymap.validate`.
  ///
  /// Override it to list the actions your behaviour's fields hold, so that
  /// validation rejects a behaviour action nested inside them before the
  /// keyboard runs. The context checks every emitted action when it is
  /// emitted either way.
  Iterable<KeyboardAction> get emittedActions => const [];
}

/// The per-press state of a [KeyBehavior].
///
/// The keyboard creates one per logical press and keeps it until the state
/// finishes or the press is cancelled. Every callback receives the
/// [KeyBehaviorContext] of the press.
abstract base class KeyBehaviorState {
  /// The key went down.
  void onPress(KeyBehaviorContext context);

  /// The key came up.
  void onRelease(KeyBehaviorContext context);

  /// Another key went down while this state is unfinished.
  ///
  /// This runs before the other key resolves, as the hold-preferred flavour
  /// of a hold-tap needs. Calling `deferOtherKey` on the context holds
  /// that key's resolution until this state finishes.
  void onOtherKeyPress(KeyBehaviorContext context, KeyBinding other) {}

  /// The timer [timerId], armed through the context, ran out.
  void onTimer(KeyBehaviorContext context, Object timerId) {}

  /// The press was cancelled: its key widget went away, the keymap changed
  /// or the controller was disposed.
  ///
  /// Timers are already stopped. Anything still pressed is released by the
  /// context after this returns.
  void onCancel(KeyBehaviorContext context) {}
}

/// What a behaviour state may use from the keyboard, and nothing more.
///
/// The keyboard makes one context per press and hands it to the state: the
/// state taps and presses actions through it, arms timers, reads the layer,
/// Shift, modifiers and its own binding, previews an alternate on the key,
/// answers touch feedback and announces to screen readers. It is a facade
/// over the keyboard's working state, which it never exposes. Every member
/// is safe to call at any step of a press.
///
/// The keyboard makes the contexts. A test may extend this class to drive a
/// state without a keyboard; a member added later comes with a default, so
/// that keeps compiling.
abstract base class KeyBehaviorContext {
  /// A constant base for the contexts the keyboard makes, and for test fakes.
  const KeyBehaviorContext();

  /// Runs [action] once, as a tap of a key carrying it does.
  ///
  /// The tap arrives as its own event with this context's [binding] as the
  /// source key and [action] as its effective action.
  void tap(KeyboardAction action);

  /// Presses [action] until [release] is called with the same action, or
  /// until [finish] releases what is still pressed.
  ///
  /// A character or text action types at that press; a modifier, a held
  /// layer or a device action stays down until it is released.
  void press(KeyboardAction action);

  /// Ends a [press] of [action].
  void release(KeyboardAction action);

  /// Arms the timer [id] to call `KeyBehaviorState.onTimer` after
  /// [duration].
  ///
  /// Arming an id that is already armed replaces its timer. Timers stop
  /// when the state finishes or is cancelled.
  void startTimer(Object id, Duration duration);

  /// Stops the timer [id], if it is armed.
  void cancelTimer(Object id);

  /// The clock the keyboard was given.
  KeyboardClock get clock;

  /// The name of the layer on top now.
  String get currentLayerName;

  /// Whether Shift is on for the next character.
  bool get isShifted;

  /// Whether Caps Lock is on.
  bool get isCapsLocked;

  /// The modifiers that are on, including Shift and Caps Lock as
  /// [ModifierType.shift].
  Set<ModifierType> get activeModifiers;

  /// Whether typing is private: nothing is learned from it or kept.
  bool get isPrivate;

  /// The key whose press this context belongs to.
  KeyBinding get binding;

  /// How long a hold-tap key must be held to count as a hold, unless the
  /// behaviour sets its own term.
  Duration get tappingTerm;

  /// Previews [alternate] on the key and in its press popup: what a release
  /// would type. Null clears the preview.
  void showAlternate(KeyAlternate? alternate);

  /// Responds to the touch with [event], as the keyboard's feedback does for
  /// its own keys.
  void feedback(KeyboardFeedbackEvent event);

  /// Announces [message] to screen readers.
  void announce(String message);

  /// Ends this press.
  ///
  /// Timers stop, and anything still pressed is released first. Finishing
  /// with an action still pressed is a bug: in debug mode it asserts, after
  /// releasing what leaked so nothing stays down.
  void finish();

  /// State that spans presses of the same key.
  ///
  /// Keyed by the binding's slot id and this behaviour instance, so other
  /// keys with the same behaviour keep their own. It is cleared by
  /// [resetShared] and when the keymap changes.
  Map<Object, Object?> get sharedState;

  /// Clears [sharedState].
  void resetShared();

  /// Holds the other key's resolution until this state finishes.
  ///
  /// Call it from `KeyBehaviorState.onOtherKeyPress`: the other key then
  /// starts only once this press has finished, so what this behaviour emits
  /// lands before it.
  void deferOtherKey();
}
