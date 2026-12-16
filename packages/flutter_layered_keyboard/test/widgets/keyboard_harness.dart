import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';

/// A pumped keyboard with everything it emitted.
class KeyboardHarness {
  /// Records the events of [controller].
  KeyboardHarness(this.controller) {
    controller.addKeyEventListener(events.add);
  }

  /// The controller driving the pumped keyboard.
  final LayeredKeyboardController controller;

  /// Every event emitted so far, oldest first.
  final List<LayeredKeyboardEvent> events = [];

  /// Number of events of [type].
  int count(LayeredKeyboardEventType type) =>
      events.where((event) => event.type == type).length;
}

/// A single-layer keymap holding [rows].
Keymap keymapOf(List<List<KeyBinding>> rows) => Keymap(
  name: 'test',
  defaultLayerName: 'default',
  layers: [KeyboardLayer.rows('default', rows)],
);

/// Pumps a keyboard showing [rows].
Future<KeyboardHarness> pumpRows(
  WidgetTester tester,
  List<List<KeyBinding>> rows, {
  double textScale = 1,
  double width = 400,
  KeyboardTheme? theme,
  TextDirection textDirection = TextDirection.ltr,
}) => pumpKeymap(
  tester,
  keymapOf(rows),
  textScale: textScale,
  width: width,
  theme: theme,
  textDirection: textDirection,
);

/// Pumps a keyboard showing [keymap].
Future<KeyboardHarness> pumpKeymap(
  WidgetTester tester,
  Keymap keymap, {
  double textScale = 1,
  double width = 400,
  KeyboardTheme? theme,
  TextDirection textDirection = TextDirection.ltr,
}) async {
  final controller = LayeredKeyboardController(keymap: keymap);
  addTearDown(controller.dispose);
  await pumpHosted(
    tester,
    Directionality(
      textDirection: textDirection,
      child: LayeredKeyboard(
        controller: controller,
        theme: theme ?? KeyboardTheme.materialLight,
        feedback: KeyboardFeedback.none,
      ),
    ),
    textScale: textScale,
    width: width,
  );
  return KeyboardHarness(controller);
}

/// Pumps [child] at the bottom of a plain app.
Future<void> pumpHosted(
  WidgetTester tester,
  Widget child, {
  double textScale = 1,
  double width = 400,
  bool disableAnimations = false,
}) async {
  await tester.pumpWidget(
    WidgetsApp(
      color: const Color(0xFF000000),
      builder: (context, _) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(textScale),
          disableAnimations: disableAnimations,
        ),
        child: Overlay.wrap(
          child: Align(
            alignment: Alignment.bottomCenter,
            child: SizedBox(width: width, child: child),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// Feedback that records what it was asked to do.
class RecordingFeedback implements KeyboardFeedback {
  /// Records calls, and also reports them to [onPerform].
  RecordingFeedback([this.onPerform]);

  /// Called for every interaction.
  final void Function(KeyboardFeedbackEvent event)? onPerform;

  /// The events so far, oldest first.
  final List<KeyboardFeedbackEvent> events = [];

  /// The types of [events], oldest first.
  List<KeyboardFeedbackType> get types => [for (final e in events) e.type];

  /// The key of each entry in [events], or null when it has none.
  List<KeyBinding?> get keys => [for (final e in events) e.key];

  @override
  void perform(KeyboardFeedbackEvent event) {
    events.add(event);
    onPerform?.call(event);
  }
}
