import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/src/gestures/key_press_owner.dart';
import 'package:flutter_layered_keyboard/src/gestures/key_press_session.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeHost implements KeyPressHost {
  @override
  bool get isAttached => true;

  @override
  KeyboardTheme get theme => KeyboardThemes.materialLight;

  @override
  double get scaleFactor => 1;

  @override
  Rect? get keycapGlobalRect => const Rect.fromLTWH(0, 0, 48, 48);

  @override
  Offset? keycapLocalPosition(Offset globalPosition) => globalPosition;

  @override
  ({Offset origin, Size size, double topInset}) get popupHostSpace =>
      (origin: Offset.zero, size: const Size(400, 800), topInset: 0);

  @override
  bool get enableSpacebarTrackpad => true;

  @override
  bool get enableAlternateSlide => true;

  @override
  double get alternateSlideThreshold => KeyPressSession.alternateSlideThreshold;

  @override
  KeyboardFeedback get feedback => KeyboardFeedback.none;

  @override
  bool get isUpperCase => false;

  @override
  bool get enableFocusNavigation => false;

  @override
  AlternatePopupOrientation get alternatePopupOrientation =>
      AlternatePopupOrientation.horizontal;

  @override
  void showPressPopup({KeyAlternate? alternate}) {}

  @override
  void removePressPopup() {}

  @override
  void showAlternatePopup({
    required KeyBinding owner,
    required List<KeyAlternate> alternates,
    required int highlightedIndex,
    required KeyboardTheme theme,
    required Offset offset,
    required Size size,
    required double scaleFactor,
    required bool isUpperCase,
    required bool enableFocusNavigation,
    required AlternatePopupOrientation orientation,
  }) {}

  @override
  bool hasAlternatePopup(KeyBinding owner) => false;

  @override
  void updateAlternateHighlight(KeyBinding owner, int highlightedIndex) {}

  @override
  void hideAlternatePopup(KeyBinding owner) {}

  @override
  void updateVisuals() {}
}

void main() {
  KeyPressSession held(KeyPressOwner owner, KeyBinding key) {
    final controller = LayeredKeyboardController(
      keymap: UsEnKeymap.defaultKeymap,
    );
    addTearDown(controller.dispose);
    final session = KeyPressSession(
      pointer: 1,
      definition: key,
      controller: controller,
      host: _FakeHost(),
      bounds: const Rect.fromLTWH(0, 0, 48, 48),
    );
    owner.bind(session);
    // The key widget listens for the release too.
    session
      ..onFinished = (_) {}
      ..start(const Offset(24, 24));
    return session;
  }

  testWidgets('a finished press is forgotten', (tester) async {
    final owner = KeyPressOwner();
    final session = held(
      owner,
      const KeyBinding(action: KeyboardAction.character('a')),
    );

    owner.handlePointerUp(const PointerUpEvent(pointer: 1));
    await tester.pump();

    expect(session.isReleased, isTrue);
    expect(owner.sessions, isEmpty);
  });

  testWidgets('a press without its key ignores movement', (tester) async {
    final owner = KeyPressOwner();
    final session = held(
      owner,
      const KeyBinding(action: KeyboardAction.character('a')),
    )..detach();

    owner.handlePointerMove(
      const PointerMoveEvent(pointer: 1, position: Offset(300, 300)),
    );

    expect(session.isReleased, isFalse);
    owner.handlePointerUp(const PointerUpEvent(pointer: 1));
    await tester.pump();
    expect(session.isReleased, isTrue);
  });

  late LayeredKeyboardController controller;
  final host = _FakeHost();

  setUp(() {
    controller = LayeredKeyboardController(keymap: UsEnKeymap.defaultKeymap);
  });

  tearDown(() {
    controller.dispose();
  });

  const a = KeyBinding(action: KeyboardAction.character('a'), label: 'a');

  KeyPressSession session(int pointer) => KeyPressSession(
    pointer: pointer,
    definition: a,
    controller: controller,
    host: host,
  );

  test('a pointer keeps its first session', () {
    final owner = KeyPressOwner();
    addTearDown(owner.dispose);

    final first = session(1);
    final second = session(1);

    expect(owner.bind(first), same(first));
    expect(owner.bind(second), same(first));
    expect(owner.sessionFor(1), same(first));
  });

  test('a second pointer joins the same session', () {
    final owner = KeyPressOwner();
    addTearDown(owner.dispose);
    final held = session(1);
    owner.bind(held);

    owner.addPointer(2, held);

    expect(owner.sessionFor(2), same(held));
    expect(held.removePointer(2), isFalse);
    expect(held.removePointer(1), isTrue);
  });

  test('two presses without a KeyId are different sessions', () {
    expect(identical(session(1), session(2)), isFalse);
    expect(a.id, isNull);
  });

  testWidgets('detaching keeps the press until the pointer lifts', (
    tester,
  ) async {
    final events = <LayeredKeyboardEvent>[];
    controller.addKeyEventListener(events.add);
    final owner = KeyPressOwner();
    final held = session(1);
    owner.bind(held);
    held.start(const Offset(10, 10));
    expect(events.map((event) => event.type), [
      LayeredKeyboardEventType.keyDown,
    ]);

    held.detach();
    await tester.pump();

    expect(
      events.where((event) => event.type == LayeredKeyboardEventType.keyUp),
      isEmpty,
      reason: 'removal alone must not release',
    );

    owner.handlePointerUp(
      const PointerUpEvent(pointer: 1, position: Offset(10, 10)),
    );
    await tester.pump();

    expect(
      events.where((event) => event.type == LayeredKeyboardEventType.keyUp),
      hasLength(1),
      reason: 'the lifted pointer releases exactly once',
    );
    expect(
      events.where((event) => event.type == LayeredKeyboardEventType.keyTap),
      isEmpty,
    );
  });

  testWidgets('disposing the owner releases after the frame', (tester) async {
    final events = <LayeredKeyboardEvent>[];
    controller.addKeyEventListener(events.add);
    final owner = KeyPressOwner();
    final held = session(1);
    owner.bind(held);
    held.start(const Offset(10, 10));

    owner.dispose();
    expect(
      events.where((event) => event.type == LayeredKeyboardEventType.keyUp),
      isEmpty,
      reason: 'the tree is still locked',
    );

    await tester.pump();
    expect(
      events.where((event) => event.type == LayeredKeyboardEventType.keyUp),
      hasLength(1),
    );
  });

  testWidgets('a scroll releases the press it cancels', (tester) async {
    const momentary = KeyBinding(
      action: KeyboardAction.layerMomentary('symbols'),
      label: 'sym',
    );
    final keymap = KeyboardKeymap(
      name: 'momentary',
      defaultLayerName: 'default',
      layers: {
        'default': KeyboardLayer.rows('default', [
          [momentary],
        ]),
        'symbols': KeyboardLayer.rows('symbols', [
          [const KeyBinding(action: KeyboardAction.character('a'), label: 'a')],
        ]),
      },
    );
    final controller = LayeredKeyboardController(keymap: keymap);
    addTearDown(controller.dispose);
    final events = <LayeredKeyboardEvent>[];
    controller.addKeyEventListener(events.add);
    final owner = KeyPressOwner();
    addTearDown(owner.dispose);
    final held = KeyPressSession(
      pointer: 1,
      definition: momentary,
      controller: controller,
      host: host,
    );
    owner.bind(held);
    held.start(const Offset(10, 10));
    expect(controller.currentLayerName, 'symbols');
    expect(controller.pressedKeys.value, contains(momentary));

    owner.cancelForScroll(1);

    expect(held.isPressed, isFalse, reason: 'the key stops looking pressed');
    expect(controller.pressedKeys.value, isEmpty);
    expect(controller.currentLayerName, 'default');

    owner.handlePointerUp(const PointerUpEvent(pointer: 1));
    await tester.pump();
    expect(
      events.where((event) => event.type == LayeredKeyboardEventType.keyUp),
      hasLength(1),
      reason: 'one keyDown gets exactly one keyUp',
    );
  });
}
