import 'package:flutter/services.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/src/input/keyboard_back_handler.dart';
import 'package:flutter_layered_keyboard/src/input/keyboard_switch_bar.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'input_harness.dart';

void main() {
  group('showing', () {
    testWidgets('a focused field opens our keyboard, not the device one', (
      tester,
    ) async {
      final platform = recordPlatformTextInput(tester);
      await tester.pumpWidget(inputApp(body: const TextField()));
      expect(keyboard, findsNothing);

      await focusField(tester);

      expect(keyboard, findsOneWidget);
      expect(platform, contains('client:none'));
    });

    testWidgets('the app sees the keyboard as a bottom view inset', (
      tester,
    ) async {
      await tester.pumpWidget(inputApp(body: const TextField()));
      double inset() =>
          MediaQuery.viewInsetsOf(tester.element(find.byType(Scaffold))).bottom;

      await focusField(tester);
      final shown = tester.getSize(keyboard).height;
      expect(inset(), moreOrLessEquals(shown));
      expect(tester.getBottomLeft(keyboard).dy, 600);

      FocusManager.instance.primaryFocus!.unfocus();
      await tester.pumpAndSettle();
      expect(inset(), 0);
      expect(keyboard, findsNothing);
    });

    testWidgets('it slides up from the bottom edge', (tester) async {
      await tester.pumpWidget(inputApp(body: const TextField()));
      await tester.tap(find.byType(TextField));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      await tester.pump(const Duration(milliseconds: 60));
      final midway = tester.getTopLeft(keyboard).dy;

      await tester.pumpAndSettle();
      expect(midway, greaterThan(tester.getTopLeft(keyboard).dy));
    });

    testWidgets('a field low on the page is scrolled above the keyboard', (
      tester,
    ) async {
      await tester.pumpWidget(
        inputApp(
          body: ListView(
            children: const [
              SizedBox(height: 520),
              TextField(),
              SizedBox(height: 600),
            ],
          ),
        ),
      );

      await focusField(tester);

      expect(
        tester.getBottomLeft(find.byType(EditableText)).dy,
        lessThanOrEqualTo(tester.getTopLeft(keyboard).dy),
      );
    });

    testWidgets('a read-only field opens nothing', (tester) async {
      await tester.pumpWidget(inputApp(body: const TextField(readOnly: true)));
      await focusField(tester);
      expect(keyboard, findsNothing);
    });

    testWidgets('moving between fields keeps the keyboard up', (tester) async {
      await tester.pumpWidget(
        inputApp(
          body: const Column(
            children: [
              TextField(key: Key('a'), textInputAction: TextInputAction.next),
              TextField(key: Key('b'), keyboardType: TextInputType.number),
            ],
          ),
        ),
      );
      await focusField(tester, find.byKey(const Key('a')));
      final handle = LayeredKeyboardInput.of(
        tester.element(find.byKey(const Key('a'))),
      );
      final changes = <bool>[];
      handle.isVisible.addListener(() => changes.add(handle.isVisible.value));

      await press(tester, actionKey<EnterAction>());

      expect(shownKeymap(tester), NumericKeymap.decimal);
      expect(changes, isEmpty);
    });

    testWidgets('the dismiss action hides until the field is tapped again', (
      tester,
    ) async {
      await tester.pumpWidget(inputApp(body: const TextField()));
      await focusField(tester);
      final node = FocusManager.instance.primaryFocus;

      LayeredKeyboardInput.of(
        tester.element(find.byType(TextField)),
      ).hideKeyboard();
      await tester.pumpAndSettle();
      expect(keyboard, findsNothing);
      expect(FocusManager.instance.primaryFocus, node);

      await focusField(tester);
      expect(keyboard, findsOneWidget);
    });

    testWidgets('Escape hides the keyboard', (tester) async {
      await tester.pumpWidget(inputApp(body: const TextField()));
      await focusField(tester);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();

      expect(keyboard, findsNothing);
    });

    testWidgets('typing works in a dialog', (tester) async {
      final navigator = GlobalKey<NavigatorState>();
      final text = TextEditingController();
      await tester.pumpWidget(
        inputApp(navigatorKey: navigator, body: const SizedBox()),
      );
      showDialog<void>(
        context: navigator.currentContext!,
        builder: (_) => AlertDialog(content: TextField(controller: text)),
      ).ignore();
      await tester.pumpAndSettle();

      await focusField(tester);
      await press(tester, charKey('q'));

      expect(text.text, 'q');
      expect(find.byType(AlertDialog), findsOneWidget);
    });
  });

  group('typing', () {
    testWidgets('keys run the field formatters and onChanged', (tester) async {
      final text = TextEditingController();
      final changes = <String>[];
      await tester.pumpWidget(
        inputApp(
          body: TextField(
            controller: text,
            inputFormatters: [FilteringTextInputFormatter.deny('w')],
            onChanged: changes.add,
          ),
        ),
      );
      await focusField(tester);

      await press(tester, charKey('q'));
      await press(tester, charKey('w'));
      await press(tester, charKey('e'));
      await press(tester, actionKey<BackspaceAction>());

      expect(text.text, 'q');
      expect(changes, ['q', 'qe', 'q']);
    });

    testWidgets('Enter performs the field action', (tester) async {
      final submitted = <String>[];
      await tester.pumpWidget(
        inputApp(
          body: TextField(
            textInputAction: TextInputAction.search,
            onSubmitted: submitted.add,
          ),
        ),
      );
      await focusField(tester);
      await press(tester, charKey('q'));

      await press(tester, actionKey<EnterAction>());

      expect(submitted, ['q']);
      expect(keyboard, findsNothing);
    });

    testWidgets('Enter breaks the line in a multiline field', (tester) async {
      final text = TextEditingController();
      await tester.pumpWidget(
        inputApp(body: TextField(controller: text, maxLines: null)),
      );
      await focusField(tester);

      await press(tester, charKey('q'));
      await press(tester, actionKey<EnterAction>());
      await press(tester, charKey('e'));

      expect(text.text, 'q\ne');
    });

    testWidgets('capitalization follows the field and the cursor', (
      tester,
    ) async {
      final text = TextEditingController();
      await tester.pumpWidget(
        inputApp(
          body: TextField(
            controller: text,
            textCapitalization: TextCapitalization.sentences,
          ),
        ),
      );
      await focusField(tester);
      await press(tester, charKey('q'));
      await press(tester, charKey('q'));
      expect(text.text, 'Qq');

      text.value = const TextEditingValue(
        selection: TextSelection.collapsed(offset: 0),
      );
      await tester.pumpAndSettle();
      await press(tester, charKey('e'));

      expect(text.text, 'E');
    });

    testWidgets('onKey can take a key for itself', (tester) async {
      final text = TextEditingController();
      await tester.pumpWidget(
        inputApp(
          body: TextField(controller: text),
          onKey: (event, details) => switch (event.effectiveAction) {
            CharacterAction(character: 'q') => true,
            _ => false,
          },
        ),
      );
      await focusField(tester);

      await press(tester, charKey('q'));
      await press(tester, charKey('w'));

      expect(text.text, 'w');
    });

    testWidgets('long press alternates have an overlay to open in', (
      tester,
    ) async {
      final text = TextEditingController();
      await tester.pumpWidget(inputApp(body: TextField(controller: text)));
      await focusField(tester);

      final hold = await tester.startGesture(tester.getCenter(charKey('e')));
      await tester.pump(const Duration(milliseconds: 500));
      expect(
        find.byKey(LayeredKeyboardWidgetKeys.alternatesPopup),
        findsOneWidget,
      );
      await hold.up();
      await tester.pumpAndSettle();

      expect(text.text, isNotEmpty);
      expect(FocusManager.instance.primaryFocus!.context, isNotNull);
      expect(keyboard, findsOneWidget);
    });
  });

  group('feedback', () {
    testWidgets('receives presses, and can be replaced', (tester) async {
      final first = _RecordingFeedback();
      final second = _RecordingFeedback();
      await tester.pumpWidget(
        inputApp(feedback: first, body: const TextField()),
      );
      await focusField(tester);
      await press(tester, charKey('a'));

      await tester.pumpWidget(
        inputApp(feedback: second, body: const TextField()),
      );
      await tester.pumpAndSettle();
      await press(tester, charKey('b'));

      expect(first.pressed, 1);
      expect(second.pressed, 1);
    });

    testWidgets(
      'marks events from an obscured field, and not the next plain one',
      (tester) async {
        final feedback = _RecordingFeedback();
        await tester.pumpWidget(
          inputApp(
            feedback: feedback,
            body: const Column(
              children: [TextField(obscureText: true), TextField()],
            ),
          ),
        );

        await focusField(tester, find.byType(TextField).first);
        await press(tester, charKey('a'));
        final obscured = feedback.events
            .where((event) => event.type == KeyboardFeedbackType.press)
            .toList();
        expect(obscured, isNotEmpty);
        expect(obscured.every((event) => event.isObscured), isTrue);

        feedback.events.clear();
        await focusField(tester, find.byType(TextField).last);
        await press(tester, charKey('b'));
        final plain = feedback.events
            .where((event) => event.type == KeyboardFeedbackType.press)
            .toList();
        expect(plain, isNotEmpty);
        expect(plain.every((event) => !event.isObscured), isTrue);
      },
    );
  });

  group('per field', () {
    testWidgets('options choose the keymap', (tester) async {
      await tester.pumpWidget(
        inputApp(
          body: LayeredKeyboardInputOptions(
            keymap: DigitPadKeymap.standard,
            child: const TextField(),
          ),
        ),
      );
      await focusField(tester);
      expect(shownKeymap(tester), DigitPadKeymap.standard);
    });

    testWidgets('a password has no press previews', (tester) async {
      var obscure = false;
      late StateSetter update;
      await tester.pumpWidget(
        inputApp(
          body: StatefulBuilder(
            builder: (context, setState) {
              update = setState;
              return TextField(obscureText: obscure);
            },
          ),
        ),
      );
      await focusField(tester);
      bool? previews() =>
          tester.widget<LayeredKeyboard>(keyboard).behavior.showPressPopups;
      expect(previews(), isTrue);

      update(() => obscure = true);
      await tester.pumpAndSettle();

      expect(previews(), isFalse);
    });

    testWidgets('system options give a field the device keyboard', (
      tester,
    ) async {
      final platform = recordPlatformTextInput(tester);
      await tester.pumpWidget(
        inputApp(
          body: const Column(
            children: [
              TextField(
                key: Key('ours'),
                textInputAction: TextInputAction.next,
              ),
              LayeredKeyboardInputOptions.system(
                child: TextField(key: Key('device')),
              ),
            ],
          ),
        ),
      );
      await focusField(tester, find.byKey(const Key('ours')));

      platform.clear();
      await press(tester, actionKey<EnterAction>());
      expect(platform, contains('client:text'));
      expect(keyboard, findsNothing);

      platform.clear();
      await focusField(tester, find.byKey(const Key('ours')));
      expect(platform, contains('client:none'));
      expect(keyboard, findsOneWidget);
    });

    testWidgets('system options apply to an autofocused field', (tester) async {
      final platform = recordPlatformTextInput(tester);
      await tester.pumpWidget(
        inputApp(
          body: const LayeredKeyboardInputOptions.system(
            child: TextField(autofocus: true),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(platform, contains('client:text'));
      expect(platform, isNot(contains('client:none')));
      expect(keyboard, findsNothing);
    });
  });

  group('switching keyboards', () {
    testWidgets('disabled leaves fields to the device', (tester) async {
      final platform = recordPlatformTextInput(tester);
      await tester.pumpWidget(
        inputApp(isEnabled: false, body: const TextField()),
      );

      await focusField(tester);

      expect(platform, contains('client:text'));
      expect(keyboard, findsNothing);
    });

    testWidgets('a focused field moves over and keeps its cursor', (
      tester,
    ) async {
      final platform = recordPlatformTextInput(tester);
      final text = TextEditingController(text: 'hello');
      final field = TextField(controller: text);
      await tester.pumpWidget(inputApp(body: field));
      await focusField(tester);
      text.selection = const TextSelection.collapsed(offset: 2);

      platform.clear();
      await tester.pumpWidget(inputApp(isEnabled: false, body: field));
      await tester.pumpAndSettle();
      expect(platform, contains('client:text'));
      expect(keyboard, findsNothing);
      expect(text.selection, const TextSelection.collapsed(offset: 2));

      platform.clear();
      await tester.pumpWidget(inputApp(body: field));
      await tester.pumpAndSettle();
      expect(platform, contains('client:none'));
      expect(keyboard, findsOneWidget);
      expect(text.selection, const TextSelection.collapsed(offset: 2));
    });

    testWidgets('the toolbar button asks for the device keyboard', (
      tester,
    ) async {
      final asked = <bool>[];
      await tester.pumpWidget(
        inputApp(onEnabledChanged: asked.add, body: const TextField()),
      );
      await focusField(tester);

      await tester.tap(find.bySemanticsLabel('Use device keyboard'));

      expect(asked, [false]);
    });

    testWidgets('a strip above the device keyboard leads back', (tester) async {
      final asked = <bool>[];
      addTearDown(tester.view.reset);
      tester.view
        ..physicalSize = const Size(400, 800)
        ..devicePixelRatio = 1;
      await tester.pumpWidget(
        inputApp(
          isEnabled: false,
          onEnabledChanged: asked.add,
          body: ListView(
            children: const [
              SizedBox(height: 700),
              TextField(),
              SizedBox(height: 600),
            ],
          ),
        ),
      );
      final strip = find.byType(KeyboardSwitchBar);
      expect(strip, findsNothing);

      await focusField(tester);
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await tester.pumpAndSettle();

      expect(tester.getBottomLeft(strip).dy, 500);
      final style = tester
          .widget<RichText>(
            find.descendant(
              of: find.text('App keyboard'),
              matching: find.byType(RichText),
            ),
          )
          .text
          .style!;
      expect(style.fontWeight, isNot(FontWeight.w900));
      expect(style.fontFamily, isNot('monospace'));
      expect(
        tester.getBottomLeft(find.byType(EditableText)).dy,
        lessThanOrEqualTo(tester.getTopLeft(strip).dy),
      );

      final semantics = tester.ensureSemantics();
      final button = find.bySemanticsLabel('Use app keyboard');
      expect(
        tester.getSemantics(button).rect.height,
        tester.getSize(strip).height,
      );
      semantics.dispose();

      await tester.tap(find.text('App keyboard'));
      await tester.pumpAndSettle();
      expect(asked, [true]);
      expect(
        FocusManager.instance.primaryFocus?.context
            ?.findAncestorWidgetOfExactType<TextField>(),
        isNotNull,
      );
    });
  });

  group('back', () {
    testWidgets('closes the keyboard before the page', (tester) async {
      final navigator = GlobalKey<NavigatorState>();
      final popAttempts = <bool>[];
      await tester.pumpWidget(
        inputApp(navigatorKey: navigator, body: const Text('home')),
      );
      navigator.currentState!
          .push(
            MaterialPageRoute<void>(
              builder: (_) => PopScope<void>(
                onPopInvokedWithResult: (didPop, _) => popAttempts.add(didPop),
                child: const Scaffold(body: TextField()),
              ),
            ),
          )
          .ignore();
      await tester.pumpAndSettle();
      await focusField(tester);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(keyboard, findsNothing);
      expect(find.byType(TextField), findsOneWidget);
      expect(popAttempts, isEmpty);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(TextField), findsNothing);
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));

    testWidgets(
      'is claimed by the app while the keyboard is up on the first page',
      (tester) async {
        final handled = <bool>[];
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          (call) async {
            if (call.method == 'SystemNavigator.setFrameworkHandlesBack') {
              handled.add(call.arguments as bool);
            }
            return null;
          },
        );
        addTearDown(
          () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
            SystemChannels.platform,
            null,
          ),
        );
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await tester.pumpWidget(inputApp(body: const TextField()));
        await tester.pumpAndSettle();

        await focusField(tester);
        expect(handled.last, isTrue);

        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(handled.last, isFalse);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.android),
    );

    testWidgets('predictive gesture closes the keyboard and keeps the page', (
      tester,
    ) async {
      final navigator = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        inputApp(navigatorKey: navigator, body: const Text('home')),
      );
      navigator.currentState!
          .push(
            MaterialPageRoute<void>(
              builder: (_) => const Scaffold(body: TextField()),
            ),
          )
          .ignore();
      await tester.pumpAndSettle();
      await focusField(tester);

      Future<void> gesture(String method) =>
          tester.binding.defaultBinaryMessenger.handlePlatformMessage(
            SystemChannels.backGesture.name,
            SystemChannels.backGesture.codec.encodeMethodCall(
              MethodCall(method, <String, Object?>{
                'touchOffset': <double>[5, 300],
                'progress': 0.0,
                'swipeEdge': 0,
              }),
            ),
            (_) {},
          );
      await gesture('startBackGesture');
      await tester.pump();
      await gesture('commitBackGesture');
      await tester.pumpAndSettle();

      expect(keyboard, findsNothing);
      expect(find.byType(TextField), findsOneWidget);
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));

    testWidgets(
      'predictive back commit ignores unclaimed gestures and hidden keyboard',
      (tester) async {
        final isVisible = ValueNotifier<bool>(false);
        addTearDown(isVisible.dispose);
        var backCalls = 0;

        await tester.pumpWidget(
          MaterialApp(
            builder: (context, child) => KeyboardBackHandler(
              isVisible: isVisible,
              onBack: () => backCalls++,
              child: child!,
            ),
            home: const Scaffold(body: TextField()),
          ),
        );
        await tester.pumpAndSettle();

        Future<void> gesture(String method) =>
            tester.binding.defaultBinaryMessenger.handlePlatformMessage(
              SystemChannels.backGesture.name,
              SystemChannels.backGesture.codec.encodeMethodCall(
                MethodCall(method, <String, Object?>{
                  'touchOffset': <double>[5, 300],
                  'progress': 0.0,
                  'swipeEdge': 0,
                }),
              ),
              (_) {},
            );

        // Handler did not claim start because keyboard is hidden.
        await gesture('startBackGesture');
        await gesture('commitBackGesture');
        await tester.pump();
        expect(backCalls, 0);

        // Keyboard hides between start and commit.
        isVisible.value = true;
        await tester.pump();
        await gesture('startBackGesture');
        isVisible.value = false;
        await tester.pump();
        await gesture('commitBackGesture');
        await tester.pump();
        expect(backCalls, 0);

        // Two consecutive starts without cancel/commit do not leak a blocker.
        final navigator = GlobalKey<NavigatorState>();
        await tester.pumpWidget(
          MaterialApp(
            navigatorKey: navigator,
            builder: (context, child) => KeyboardBackHandler(
              isVisible: isVisible,
              onBack: () => backCalls++,
              child: child!,
            ),
            home: const Scaffold(body: Text('home')),
          ),
        );
        navigator.currentState!
            .push(
              MaterialPageRoute<void>(
                builder: (_) => const Scaffold(body: TextField()),
              ),
            )
            .ignore();
        await tester.pumpAndSettle();
        await tester.tap(find.byType(TextField));
        await tester.pumpAndSettle();
        isVisible.value = true;
        await tester.pump();

        await gesture('startBackGesture');
        await gesture('startBackGesture');
        await gesture('cancelBackGesture');
        await tester.pump();

        isVisible.value = false;
        await tester.pump();
        expect(await navigator.currentState!.maybePop(), isTrue);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.android),
    );
  });

  group('without copying the builder', () {
    testWidgets('theme, obscured previews, Enter action and feedback come from '
        'the input', (tester) async {
      final feedback = _RecordingFeedback();
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => LayeredKeyboardInput(
            theme: KeyboardTheme.materialDark,
            feedback: feedback,
            child: child!,
          ),
          home: const Scaffold(
            body: TextField(
              obscureText: true,
              textInputAction: TextInputAction.search,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byType(TextField));
      await tester.pumpAndSettle();

      expect(keyboard, findsOneWidget);
      final keyboardWidget = tester.widget<LayeredKeyboard>(keyboard);
      expect(keyboardWidget.theme, KeyboardTheme.materialDark);
      final scope = tester.widget<LayeredKeyboardScope>(
        find.byType(LayeredKeyboardScope),
      );
      expect(
        scope.theme.board.backgroundColor,
        KeyboardTheme.materialDark.board.backgroundColor,
      );
      expect(scope.showPressPopups, isFalse);
      expect(scope.textInputAction, TextInputAction.search);

      final gesture = await tester.startGesture(tester.getCenter(charKey('a')));
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.byKey(LayeredKeyboardWidgetKeys.pressPopup), findsNothing);
      await gesture.up();
      await tester.pumpAndSettle();

      expect(feedback.pressed, greaterThan(0));
      expect(feedback.events.any((event) => event.isObscured), isTrue);
      await tester.pumpAndSettle();
    });

    testWidgets('a custom builder still gets field values from the scope', (
      tester,
    ) async {
      final feedback = _RecordingFeedback();
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => LayeredKeyboardInput(
            feedback: feedback,
            keyboardBuilder: (context, details) => LayeredKeyboard(
              controller: details.controller,
              theme: KeyboardTheme.materialDark,
            ),
            child: child!,
          ),
          home: const Scaffold(
            body: TextField(
              obscureText: true,
              textInputAction: TextInputAction.search,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byType(TextField));
      await tester.pumpAndSettle();

      final scope = tester.widget<LayeredKeyboardScope>(
        find.byType(LayeredKeyboardScope),
      );
      expect(scope.showPressPopups, isFalse);
      expect(scope.textInputAction, TextInputAction.search);

      await tester.tap(charKey('a'));
      await tester.pumpAndSettle();
      expect(feedback.pressed, greaterThan(0));
      await tester.pumpAndSettle();
    });

    testWidgets('explicit press popups win over an obscured field', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => LayeredKeyboardInput(
            behavior: const KeyboardBehavior(showPressPopups: true),
            child: child!,
          ),
          home: const Scaffold(body: TextField(obscureText: true)),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byType(TextField));
      await tester.pumpAndSettle();

      final scope = tester.widget<LayeredKeyboardScope>(
        find.byType(LayeredKeyboardScope),
      );
      expect(scope.showPressPopups, isTrue);
      await tester.pumpAndSettle();
    });

    testWidgets('the input language chooses keymap and words', (tester) async {
      final french = KeyboardLanguage.builtIns.firstWhere(
        (language) => language.id == 'fr',
      );
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) =>
              LayeredKeyboardInput(language: french, child: child!),
          home: const Scaffold(body: TextField()),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byType(TextField));
      await tester.pumpAndSettle();

      expect(shownKeymap(tester), FrenchKeymap.standard);
      final scope = tester.widget<LayeredKeyboardScope>(
        find.byType(LayeredKeyboardScope),
      );
      expect(scope.strings, french.strings);
      await tester.pumpAndSettle();
    });

    testWidgets(
      'changing the input language updates the active keymap without refocusing',
      (tester) async {
        final english = KeyboardLanguage.builtIns.firstWhere(
          (language) => language.id == 'en',
        );
        final french = KeyboardLanguage.builtIns.firstWhere(
          (language) => language.id == 'fr',
        );
        var currentLanguage = english;
        late StateSetter update;

        await tester.pumpWidget(
          StatefulBuilder(
            builder: (context, setState) {
              update = setState;
              return MaterialApp(
                builder: (context, child) => LayeredKeyboardInput(
                  language: currentLanguage,
                  child: child!,
                ),
                home: const Scaffold(body: TextField()),
              );
            },
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byType(TextField));
        await tester.pumpAndSettle();
        expect(shownKeymap(tester), english.resolvedTextKeymap);

        update(() => currentLanguage = french);
        await tester.pumpAndSettle();

        expect(shownKeymap(tester), FrenchKeymap.standard);
        final scope = tester.widget<LayeredKeyboardScope>(
          find.byType(LayeredKeyboardScope),
        );
        expect(scope.strings, french.strings);
      },
    );

    testWidgets('options language chooses keymap and words for its field', (
      tester,
    ) async {
      final french = KeyboardLanguage.builtIns.firstWhere(
        (language) => language.id == 'fr',
      );
      await tester.pumpWidget(
        inputApp(
          body: LayeredKeyboardInputOptions(
            language: french,
            child: const TextField(),
          ),
        ),
      );
      await tester.tap(find.byType(TextField));
      await tester.pumpAndSettle();

      expect(shownKeymap(tester), FrenchKeymap.standard);
      final scope = tester.widget<LayeredKeyboardScope>(
        find.byType(LayeredKeyboardScope),
      );
      expect(scope.strings, french.strings);
      await tester.pumpAndSettle();
    });
  });

  testWidgets('removing the input gives the device keyboard back', (
    tester,
  ) async {
    await tester.pumpWidget(inputApp(body: const TextField()));
    await tester.pumpWidget(const MaterialApp(home: Material()));
    final platform = recordPlatformTextInput(tester);
    await tester.pumpWidget(
      const MaterialApp(home: Material(child: TextField())),
    );

    await focusField(tester);

    expect(platform, contains('client:text'));
  });
}

class _RecordingFeedback implements KeyboardFeedback {
  int pressed = 0;

  final List<KeyboardFeedbackEvent> events = [];

  @override
  void perform(KeyboardFeedbackEvent event) {
    events.add(event);
    if (event.type == KeyboardFeedbackType.press) pressed++;
  }
}
