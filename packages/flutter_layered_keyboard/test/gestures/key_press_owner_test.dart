import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/src/gestures/key_press_owner.dart';
import 'package:flutter_layered_keyboard/src/gestures/key_press_session.dart';
import 'package:flutter_layered_keyboard/src/layout/key_group.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeHost implements KeyPressHost {
  @override
  bool get isAttached => true;

  @override
  KeyboardTheme get theme => KeyboardTheme.materialLight;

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
    final controller = LayeredKeyboardController(keymap: UsEnKeymap.standard);
    addTearDown(controller.dispose);
    final session = KeyPressSession(
      pointer: 1,
      binding: key,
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
    controller = LayeredKeyboardController(keymap: UsEnKeymap.standard);
  });

  tearDown(() {
    controller.dispose();
  });

  const a = KeyBinding(action: KeyboardAction.character('a'), label: 'a');

  KeyPressSession session(int pointer) => KeyPressSession(
    pointer: pointer,
    binding: a,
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

  test('two presses without a String are different sessions', () {
    expect(identical(session(1), session(2)), isFalse);
    expect(a.fallThroughId, isNull);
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
    final keymap = Keymap(
      name: 'momentary',
      defaultLayerName: 'default',
      layers: [
        KeyboardLayer.rows('default', [
          [momentary],
        ]),
        KeyboardLayer.rows('symbols', [
          [const KeyBinding(action: KeyboardAction.character('a'), label: 'a')],
        ]),
      ],
    );
    final controller = LayeredKeyboardController(keymap: keymap);
    addTearDown(controller.dispose);
    final events = <LayeredKeyboardEvent>[];
    controller.addKeyEventListener(events.add);
    final owner = KeyPressOwner();
    addTearDown(owner.dispose);
    final held = KeyPressSession(
      pointer: 1,
      binding: momentary,
      controller: controller,
      host: host,
    );
    owner.bind(held);
    held.start(const Offset(10, 10));
    expect(controller.currentLayerName, 'symbols');
    expect(controller.pressedBindings.value, contains(momentary));

    owner.cancelForScroll(1);

    expect(held.isPressed, isFalse, reason: 'the key stops looking pressed');
    expect(controller.pressedBindings.value, isEmpty);
    expect(controller.currentLayerName, 'default');

    owner.handlePointerUp(const PointerUpEvent(pointer: 1));
    await tester.pump();
    expect(
      events.where((event) => event.type == LayeredKeyboardEventType.keyUp),
      hasLength(1),
      reason: 'one keyDown gets exactly one keyUp',
    );
  });

  group('behavior-deferred sessions', () {
    testWidgets(
      'pointer cancel clears a deferred press without emitting keyDown',
      (tester) async {
        late _DeferringBehaviorState deferState;
        final deferKey = KeyBinding(
          action: KeyboardAction.behavior(
            _DeferringBehavior((state) => deferState = state),
          ),
          label: 'defer',
        );
        const otherKey = KeyBinding(
          action: KeyboardAction.character('x'),
          label: 'x',
        );
        final events = <LayeredKeyboardEvent>[];
        controller.addKeyEventListener(events.add);
        final owner = KeyPressOwner();
        addTearDown(owner.dispose);

        final first = KeyPressSession(
          pointer: 1,
          binding: deferKey,
          controller: controller,
          host: host,
        );
        owner.bind(first);
        first.start(const Offset(10, 10));

        final deferred = KeyPressSession(
          pointer: 2,
          binding: otherKey,
          controller: controller,
          host: host,
        );
        owner.bind(deferred);
        deferred.start(const Offset(20, 20));

        owner.handlePointerCancel(const PointerCancelEvent(pointer: 2));
        expect(owner.sessionFor(2), isNull);

        // Finishing the deferring behavior must not emit keyDown or keyUp for x.
        deferState.finishNow();
        await tester.pump();

        final otherEvents = events.where((e) => e.binding == otherKey).toList();
        expect(otherEvents, isEmpty);
        expect(controller.pressedBindings.value, isNot(contains(otherKey)));
      },
    );

    testWidgets(
      'cancelForScroll clears a deferred press without unmatched keyUp',
      (tester) async {
        late _DeferringBehaviorState deferState;
        final deferKey = KeyBinding(
          action: KeyboardAction.behavior(
            _DeferringBehavior((state) => deferState = state),
          ),
          label: 'defer',
        );
        const otherKey = KeyBinding(
          action: KeyboardAction.character('x'),
          label: 'x',
        );
        final events = <LayeredKeyboardEvent>[];
        controller.addKeyEventListener(events.add);
        final owner = KeyPressOwner();
        addTearDown(owner.dispose);

        final first = KeyPressSession(
          pointer: 1,
          binding: deferKey,
          controller: controller,
          host: host,
        );
        owner.bind(first);
        first.start(const Offset(10, 10));

        final deferred = KeyPressSession(
          pointer: 2,
          binding: otherKey,
          controller: controller,
          host: host,
        );
        owner.bind(deferred);
        deferred.start(const Offset(20, 20));

        owner.cancelForScroll(2);
        expect(owner.sessionFor(2), isNull);

        deferState.finishNow();
        await tester.pump();

        final otherEvents = events.where((e) => e.binding == otherKey).toList();
        expect(otherEvents, isEmpty);
      },
    );

    testWidgets(
      'detach while deferred removes session and emits no keyUp on dispose',
      (tester) async {
        late _DeferringBehaviorState deferState;
        final deferKey = KeyBinding(
          action: KeyboardAction.behavior(
            _DeferringBehavior((state) => deferState = state),
          ),
          label: 'defer',
        );
        const otherKey = KeyBinding(
          action: KeyboardAction.character('x'),
          label: 'x',
        );
        final events = <LayeredKeyboardEvent>[];
        controller.addKeyEventListener(events.add);
        final owner = KeyPressOwner();

        final first = KeyPressSession(
          pointer: 1,
          binding: deferKey,
          controller: controller,
          host: host,
        );
        owner.bind(first);
        first.start(const Offset(10, 10));

        final deferred = KeyPressSession(
          pointer: 2,
          binding: otherKey,
          controller: controller,
          host: host,
        );
        owner.bind(deferred);
        deferred.start(const Offset(20, 20));

        deferred.detach();
        expect(owner.sessionFor(2), isNull);

        deferState.finishNow();
        owner.dispose();
        await tester.pump();

        final otherEvents = events.where((e) => e.binding == otherKey).toList();
        expect(otherEvents, isEmpty);
      },
    );
  });

  testWidgets(
    'dragging off a BehaviorAction key cancels instead of releasing',
    (tester) async {
      final log = <String>[];
      final behaviorKey = KeyBinding(
        action: KeyboardAction.behavior(_RecordingBehavior(log)),
        label: 'beh',
      );
      final owner = KeyPressOwner();
      addTearDown(owner.dispose);

      final held = KeyPressSession(
        pointer: 1,
        binding: behaviorKey,
        controller: controller,
        host: host,
        bounds: const Rect.fromLTWH(0, 0, 48, 48),
      );
      owner.bind(held);
      held.start(const Offset(24, 24));
      expect(log, ['press']);

      // Move far outside the keycap bounds + drag-off margin.
      owner.handlePointerMove(
        const PointerMoveEvent(pointer: 1, position: Offset(300, 300)),
      );
      await tester.pump();

      expect(log, ['press', 'cancel']);
      expect(held.isReleased, isTrue);
    },
  );

  testWidgets(
    'rolling off a shared group member detaches pointer so scroll does not kill the other finger',
    (tester) async {
      final owner = KeyPressOwner();
      addTearDown(owner.dispose);

      const geometry = KeyGroupGeometry(
        id: 'pad',
        cell: Rect.fromLTWH(0, 0, 100, 100),
        memberIds: ['up', 'right'],
        width: 2,
        height: 2,
        touch: KeyGroupTouch.roll,
        angularMembers: [('up', 0.0), ('right', 90.0)],
      );
      owner.updateGroupGeometries(const [], const [
        geometry,
      ], (global) => global);

      const upBinding = KeyBinding(
        action: KeyboardAction.character('u'),
        label: 'u',
      );
      const rightBinding = KeyBinding(
        action: KeyboardAction.character('r'),
        label: 'r',
      );

      KeyPressSession startSlot(
        String slotId,
        KeyBinding binding,
        int pointer,
        Offset pos,
      ) {
        final s = KeyPressSession(
          pointer: pointer,
          binding: binding,
          controller: controller,
          host: host,
          slotId: slotId,
          groupId: 'pad',
          isGroupTouchManaged: true,
        );
        final bound = owner.bind(s, allowSharedPointer: true);
        if (identical(bound, s)) s.start(pos);
        return bound;
      }

      owner.registerGroupStarter(
        'up',
        (pointer, pos) => startSlot('up', upBinding, pointer, pos),
      );
      owner.registerGroupStarter(
        'right',
        (pointer, pos) => startSlot('right', rightBinding, pointer, pos),
      );

      // Pointer 1 and pointer 2 both press 'up' (50, 10 is at 0 degrees).
      final sessionUp = startSlot('up', upBinding, 1, const Offset(50, 10));
      owner.groupPointerDown(
        const PointerDownEvent(pointer: 1, position: Offset(50, 10)),
        'up',
      );
      owner.groupPointerDown(
        const PointerDownEvent(pointer: 2, position: Offset(50, 10)),
        'up',
      );

      // Pointer 1 rolls from 'up' to 'right' (90, 50 is at 90 degrees).
      owner.handlePointerMove(
        const PointerMoveEvent(pointer: 1, position: Offset(90, 50)),
      );
      expect(sessionUp.isReleased, isFalse);

      // Pointer 1 starts a scroll: must cancel 'right', NOT pointer 2's 'up'.
      owner.cancelForScroll(1);
      expect(sessionUp.isReleased, isFalse);
      expect(controller.pressedBindings.value, contains(upBinding));

      // Pointer 2 lifts and releases 'up' cleanly.
      owner.handlePointerUp(
        const PointerUpEvent(pointer: 2, position: Offset(50, 10)),
      );
      await tester.pump();
      expect(sessionUp.isReleased, isTrue);
    },
  );

  test('dispose clears group registrations and snapshots', () {
    final owner = KeyPressOwner();
    const geometry = KeyGroupGeometry(
      id: 'pad',
      cell: Rect.fromLTWH(0, 0, 100, 100),
      memberIds: ['up'],
      width: 2,
      height: 2,
      touch: KeyGroupTouch.roll,
      angularMembers: [('up', 0.0)],
    );
    owner.updateGroupGeometries(const [], const [geometry], (global) => global);
    expect(owner.isManagingGroup('pad'), isTrue);

    owner.dispose();
    expect(owner.isManagingGroup('pad'), isFalse);
  });
}

final class _DeferringBehavior extends KeyBehavior {
  const _DeferringBehavior(this.onCreate);
  final void Function(_DeferringBehaviorState) onCreate;

  @override
  KeyBehaviorState createState() {
    final state = _DeferringBehaviorState();
    onCreate(state);
    return state;
  }
}

final class _DeferringBehaviorState extends KeyBehaviorState {
  KeyBehaviorContext? _context;

  @override
  void onPress(KeyBehaviorContext context) {
    _context = context;
  }

  @override
  void onRelease(KeyBehaviorContext context) {}

  @override
  void onOtherKeyPress(KeyBehaviorContext context, KeyBinding other) {
    context.deferOtherKey();
  }

  void finishNow() {
    _context?.finish();
  }
}

final class _RecordingBehavior extends KeyBehavior {
  const _RecordingBehavior(this.log);
  final List<String> log;

  @override
  KeyBehaviorState createState() => _RecordingBehaviorState(log);
}

final class _RecordingBehaviorState extends KeyBehaviorState {
  _RecordingBehaviorState(this.log);
  final List<String> log;

  @override
  void onPress(KeyBehaviorContext context) {
    log.add('press');
  }

  @override
  void onRelease(KeyBehaviorContext context) {
    log.add('release');
    context.finish();
  }

  @override
  void onCancel(KeyBehaviorContext context) {
    log.add('cancel');
  }
}
