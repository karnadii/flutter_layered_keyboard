import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/src/widgets/keyboard_announcement.dart'
    as vk_a11y;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../input/input_harness.dart';
import 'keyboard_harness.dart';

void main() {
  const panelKey = Key('panel');

  Keymap twoLayerKeymap() => Keymap(
    name: 'test',
    defaultLayerName: 'default',
    layers: [
      KeyboardLayer.rows('default', [
        [KeyBinding.character('a', label: 'a')],
      ]),
      KeyboardLayer.rows('numbers', [
        [KeyBinding.character('1', label: 'one')],
      ]),
    ],
  );

  Future<LayeredKeyboardController> pumpKeyboard(
    WidgetTester tester, {
    required Map<String, KeyboardPanel> panels,
    Widget? toolbar,
    double? height,
    Keymap? keymap,
    KeyboardStrings? strings,
    bool enableFocusNavigation = false,
  }) async {
    final controller = LayeredKeyboardController(
      keymap: keymap ?? twoLayerKeymap(),
    );
    addTearDown(controller.dispose);
    await pumpHosted(
      tester,
      LayeredKeyboard(
        controller: controller,
        theme: KeyboardTheme.materialLight,
        strings: strings,
        feedback: KeyboardFeedback.none,
        panels: panels,
        toolbar: toolbar,
        sizing: KeyboardSizing.stretched(height: height),
        behavior: KeyboardBehavior(
          enableFocusNavigation: enableFocusNavigation,
        ),
      ),
    );
    return controller;
  }

  KeyboardPanel placeholderPanel({
    bool showToolbar = true,
    String? keyLayerName,
    String? semanticLabel,
    String Function(KeyboardStrings strings)? semanticLabelBuilder,
  }) => KeyboardPanel(
    showToolbar: showToolbar,
    keyLayerName: keyLayerName,
    semanticLabel: semanticLabel,
    semanticLabelBuilder: semanticLabelBuilder,
    builder: (context, panel) => ColoredBox(
      key: panelKey,
      color: panel.theme.keyColor,
      child: Center(child: Text('panel ${panel.panelId}')),
    ),
  );

  double columnHeight(WidgetTester tester) => tester
      .getSize(find.byKey(const ValueKey('layered-keyboard-column')))
      .height;

  group('panel layout', () {
    testWidgets('takes the key body, keeps the toolbar and the height', (
      tester,
    ) async {
      await pumpKeyboard(
        tester,
        panels: {'symbols': placeholderPanel()},
        toolbar: const KeyboardToolbar(
          items: [
            KeyboardToolbarItem(
              semanticLabel: 'Symbols',
              label: '±',
              action: KeyboardAction.openPanel('symbols'),
            ),
          ],
        ),
      );
      final heightBefore = columnHeight(tester);
      final toolbarHeight = tester.getSize(find.byType(KeyboardToolbar)).height;

      await tester.tap(find.text('±'));
      await tester.pumpAndSettle();

      expect(columnHeight(tester), heightBefore);
      expect(find.byType(KeyboardToolbar), findsOneWidget);
      expect(
        tester.getSize(find.byKey(panelKey)).height,
        heightBefore - toolbarHeight,
      );
      expect(find.byType(LayeredKeyboardKey), findsNothing);
      expect(find.text('panel symbols'), findsOneWidget);
    });

    testWidgets('without showToolbar the toolbar is gone and the panel '
        'takes its room in a keyboard of fixed height', (tester) async {
      final controller = await pumpKeyboard(
        tester,
        height: 300,
        panels: {'symbols': placeholderPanel(showToolbar: false)},
        toolbar: const KeyboardToolbar(
          items: [
            KeyboardToolbarItem(
              semanticLabel: 'Symbols',
              label: '±',
              action: KeyboardAction.openPanel('symbols'),
            ),
          ],
        ),
      );
      expect(find.byType(KeyboardToolbar), findsOneWidget);

      controller.panels.open('symbols');
      await tester.pumpAndSettle();

      expect(find.byType(KeyboardToolbar), findsNothing);
      expect(
        tester
            .getSize(find.byKey(const ValueKey('layered-keyboard-body')))
            .height,
        300,
      );
      expect(tester.getSize(find.byKey(panelKey)).height, 300);
    });

    testWidgets('keys of keyLayerName are shown below the panel', (
      tester,
    ) async {
      final controller = await pumpKeyboard(
        tester,
        panels: {'symbols': placeholderPanel(keyLayerName: 'numbers')},
      );

      controller.panels.open('symbols');
      await tester.pumpAndSettle();

      expect(find.text('panel symbols'), findsOneWidget);
      expect(find.text('one'), findsWidgets);
      expect(find.text('a'), findsNothing);
      expect(
        tester.getBottomLeft(find.byKey(panelKey)).dy,
        lessThanOrEqualTo(tester.getTopLeft(find.text('one').first).dy),
      );
    });

    testWidgets('a missing key layer is ignored', (tester) async {
      final controller = await pumpKeyboard(
        tester,
        panels: {'symbols': placeholderPanel(keyLayerName: 'missing')},
      );

      controller.panels.open('symbols');
      await tester.pumpAndSettle();

      expect(find.text('panel symbols'), findsOneWidget);
      expect(tester.getSize(find.byKey(panelKey)).height, columnHeight(tester));
    });

    testWidgets('a keymap change closes the panel', (tester) async {
      final controller = await pumpKeyboard(
        tester,
        panels: {'symbols': placeholderPanel()},
      );
      controller.panels.open('symbols');
      await tester.pumpAndSettle();
      expect(find.byKey(panelKey), findsOneWidget);

      controller.keymap = UsEnKeymap.standard;
      await tester.pumpAndSettle();

      expect(find.byKey(panelKey), findsNothing);
      expect(find.byType(LayeredKeyboardKey), findsWidgets);
    });

    testWidgets('removing the panel from the map closes it after the frame', (
      tester,
    ) async {
      final controller = await pumpKeyboard(
        tester,
        panels: {'symbols': placeholderPanel()},
      );
      controller.panels.open('symbols');
      await tester.pumpAndSettle();

      await pumpHosted(
        tester,
        LayeredKeyboard(
          controller: controller,
          theme: KeyboardTheme.materialLight,
          feedback: KeyboardFeedback.none,
        ),
      );
      await tester.pumpAndSettle();

      expect(controller.panels.hasOpenPanel, isFalse);
      expect(find.byType(LayeredKeyboardKey), findsWidgets);
    });

    testWidgets('without showToolbar a keyboard sized to its content keeps '
        'its height', (tester) async {
      final controller = await pumpKeyboard(
        tester,
        panels: {'symbols': placeholderPanel(showToolbar: false)},
        // Not a KeyboardToolbar, so its height is only known once laid out.
        toolbar: const SizedBox(height: 56, width: double.infinity),
      );
      final heightBefore = columnHeight(tester);

      controller.panels.open('symbols');
      await tester.pumpAndSettle();

      expect(columnHeight(tester), heightBefore);
      expect(tester.getSize(find.byKey(panelKey)).height, heightBefore);
    });

    testWidgets('a panel change is instant when animations are disabled', (
      tester,
    ) async {
      final controller = LayeredKeyboardController(keymap: twoLayerKeymap());
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: LayeredKeyboard(
              controller: controller,
              theme: KeyboardTheme.materialLight,
              feedback: KeyboardFeedback.none,
              panels: {'symbols': placeholderPanel()},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      controller.panels.open('symbols');
      await tester.pump();

      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('D-pad focus moves into the panel when it opens', (
      tester,
    ) async {
      final controller = await pumpKeyboard(
        tester,
        panels: {'symbols': placeholderPanel()},
        enableFocusNavigation: true,
      );

      controller.panels.open('symbols');
      await tester.pumpAndSettle();

      final panelScope = tester.widget<FocusScope>(
        find.byWidgetPredicate(
          (widget) =>
              widget is FocusScope &&
              widget.focusNode?.debugLabel == 'LayeredKeyboard panel',
        ),
      );
      expect(panelScope.focusNode!.hasFocus, isTrue);
    });
  });

  group('panel text hand-off', () {
    Widget app(Map<String, KeyboardPanel> panels) => MaterialApp(
      builder: (context, child) => LayeredKeyboardInput(
        keyboardBuilder: (context, details) => LayeredKeyboard(
          controller: details.controller,
          theme: KeyboardTheme.materialLight,
          feedback: KeyboardFeedback.none,
          panels: panels,
        ),
        child: child!,
      ),
      home: const Scaffold(body: TextField()),
    );

    String fieldText(WidgetTester tester) =>
        tester.widget<EditableText>(find.byType(EditableText)).controller.text;

    testWidgets('keys type into the panel target, then back into the field', (
      tester,
    ) async {
      await tester.pumpWidget(
        app({
          'search': KeyboardPanel(
            keyLayerName: 'default',
            builder: (context, panel) => _SearchPanel(panelContext: panel),
          ),
        }),
      );
      await focusField(tester);
      final controller = LayeredKeyboardInput.of(
        tester.element(find.byType(TextField)),
      ).controller;

      controller.panels.open('search');
      await tester.pumpAndSettle();
      expect(find.text('search:'), findsOneWidget);

      await press(tester, charKey('a').first);
      expect(find.text('search:a'), findsOneWidget);
      expect(fieldText(tester), isEmpty);

      controller.panels.close();
      await tester.pumpAndSettle();
      await press(tester, charKey('a').first);

      expect(fieldText(tester), 'a');
      expect(find.text('search:a'), findsNothing);
    });

    testWidgets('back closes the panel before the keyboard', (tester) async {
      await tester.pumpWidget(
        app({
          'search': KeyboardPanel(
            keyLayerName: 'default',
            builder: (context, panel) => _SearchPanel(panelContext: panel),
          ),
        }),
      );
      await focusField(tester);
      final controller = LayeredKeyboardInput.of(
        tester.element(find.byType(TextField)),
      ).controller;
      controller.panels.open('search');
      await tester.pumpAndSettle();

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(controller.panels.hasOpenPanel, isFalse);
      expect(keyboard, findsOneWidget);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(keyboard, findsNothing);
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));
  });

  group('panel accessibility', () {
    testWidgets('opening and closing is announced once', (tester) async {
      final announcements = <String>[];
      vk_a11y.debugKeyboardAnnouncementSender =
          (view, message, direction) async {
            announcements.add(message);
          };
      addTearDown(() => vk_a11y.debugKeyboardAnnouncementSender = null);

      final controller = await pumpKeyboard(
        tester,
        panels: {'symbols': placeholderPanel(semanticLabel: 'Symbols')},
      );
      controller.panels.open('symbols');
      await tester.pumpAndSettle();
      expect(announcements, ['Symbols panel opened']);

      controller.panels.close();
      await tester.pumpAndSettle();
      expect(announcements, ['Symbols panel opened', 'Symbols panel closed']);
    });

    testWidgets('a panel name resolves from the keyboard words', (
      tester,
    ) async {
      final announcements = <String>[];
      vk_a11y.debugKeyboardAnnouncementSender =
          (view, message, direction) async {
            announcements.add(message);
          };
      addTearDown(() => vk_a11y.debugKeyboardAnnouncementSender = null);

      final controller = await pumpKeyboard(
        tester,
        strings: const KeyboardStrings(languages: 'Idiomas'),
        panels: {
          'language': placeholderPanel(
            semanticLabelBuilder: (strings) => strings.languages,
          ),
        },
      );
      controller.panels.open('language');
      await tester.pumpAndSettle();

      expect(announcements, ['Idiomas panel opened']);
    });

    testWidgets('opening and closing speak the keyboard words', (tester) async {
      final announcements = <String>[];
      vk_a11y.debugKeyboardAnnouncementSender =
          (view, message, direction) async {
            announcements.add(message);
          };
      addTearDown(() => vk_a11y.debugKeyboardAnnouncementSender = null);

      final controller = await pumpKeyboard(
        tester,
        strings: const KeyboardStrings(
          panelOpened: 'dibuka',
          panelClosed: 'ditutup',
        ),
        panels: {'symbols': placeholderPanel(semanticLabel: 'Symbols')},
      );
      controller.panels.open('symbols');
      await tester.pumpAndSettle();
      expect(announcements, ['Symbols dibuka']);

      controller.panels.close();
      await tester.pumpAndSettle();
      expect(announcements, ['Symbols dibuka', 'Symbols ditutup']);
    });

    testWidgets('the panel content is in the semantics tree', (tester) async {
      final semantics = tester.ensureSemantics();
      final controller = await pumpKeyboard(
        tester,
        panels: {
          'symbols': KeyboardPanel(
            builder: (context, panel) => Semantics(
              label: 'Symbols grid',
              child: const SizedBox.expand(),
            ),
          ),
        },
      );
      controller.panels.open('symbols');
      await tester.pumpAndSettle();

      expect(find.bySemanticsLabel('Symbols grid'), findsOneWidget);
      semantics.dispose();
    });
  });
}

/// A panel with a search box that takes the keys while it is open.
class _SearchPanel extends StatefulWidget {
  const _SearchPanel({required this.panelContext});

  final KeyboardPanelContext panelContext;

  @override
  State<_SearchPanel> createState() => _SearchPanelState();
}

class _SearchPanelState extends State<_SearchPanel> {
  final TextEditingController _search = TextEditingController();
  late final TextEditingControllerTarget _target = TextEditingControllerTarget(
    _search,
  );

  @override
  void initState() {
    super.initState();
    widget.panelContext.redirectTextTo(_target);
  }

  @override
  void dispose() {
    widget.panelContext.redirectTextTo(null);
    _target.dispose();
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      ValueListenableBuilder<TextEditingValue>(
        valueListenable: _search,
        builder: (context, value, _) => Align(
          alignment: Alignment.topCenter,
          child: Text('search:${value.text}'),
        ),
      );
}
