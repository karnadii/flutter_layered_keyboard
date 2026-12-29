import 'package:flutter/foundation.dart' show ValueListenable, ValueNotifier;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard/sensor_kit.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the library exports what a host app builds with', () {
    const key = KeyBinding(action: KeyboardAction.character('a'), label: 'a');
    const layout = KeyboardLayout(
      'letters',
      ColumnNode([
        LayoutChild.flex(KeySlot('a'), 1),
        LayoutChild.flex(Gap(), 1),
      ]),
    );
    final geometry = const KeyGeometry(
      hitBounds: Rect.fromLTWH(0, 0, 10, 10),
      keycap: Rect.fromLTWH(1, 1, 8, 8),
      focusOrder: 0,
    );
    const strip = ScrollNode(
      id: 'operators',
      axis: Axis.vertical,
      visibleUnits: 1,
      children: [KeySlot('a'), KeySlot('b')],
    );
    const span = RowSpan(key, 2);
    const rowGap = RowGap();
    const rowSensor = RowSensor('stick');
    const split = RowSplit.horizontal([key, key], units: 2);
    const pinnedLayout = KeyboardLayout(
      'pinned',
      ColumnNode([LayoutChild.flex(KeySlot('a'), 1)]),
      pinnedRoot: RowNode([LayoutChild.flex(KeySlot('pinned'), 1)]),
    );
    final pinnedLayer = KeyboardLayer.rows('pinned', [
      [key],
      [key],
    ], pinnedRowCount: 1);
    final controller = LayeredKeyboardController(keymap: UsEnKeymap.standard);
    addTearDown(controller.dispose);

    final widgets = <Widget>[
      LayeredKeyboard(
        controller: controller,
        panels: {'test': const KeyboardPanel(builder: _buildPanel)},
      ),
      LayeredKeyboardOverlay(
        controller: controller,
        theme: KeyboardTheme.materialLight,
        child: const LayeredKeyboardKey(binding: key),
      ),
      const KeyboardToolbar(),
      SuggestionStrip(suggestions: const [Suggestion('a')], onSelected: (_) {}),
      const LayeredKeyboardInput(
        child: LayeredKeyboardInputOptions.system(child: SizedBox()),
      ),
    ];
    const KeyboardFeedback feedback = KeyboardHapticFeedback();
    const settings = KeyboardFeedbackSettings(enableSounds: true);
    const soundFeedback = SystemSoundFeedback(shouldPlayDetents: true);
    const feedbackEvent = KeyboardFeedbackEvent(
      KeyboardFeedbackType.press,
      key: key,
    );

    final textController = TextEditingController();
    addTearDown(textController.dispose);
    final target = TextEditingControllerTarget(textController);
    addTearDown(target.dispose);
    final words = _TestInputStage();
    final composer = InputComposer(stages: [words]);
    composer.handle(
      const LayeredKeyboardEvent(
        type: LayeredKeyboardEventType.keyTap,
        binding: KeyBinding(action: KeyboardAction.character('a'), label: 'a'),
        layerName: 'default',
        character: 'a',
      ),
      target,
    );

    expect(widgets, hasLength(5));
    expect(feedback, isNot(KeyboardFeedback.none));
    expect(KeyboardFeedback.all([feedback]), KeyboardFeedback.all([feedback]));
    expect(settings.enableSounds, isTrue);
    expect(settings.toFeedback(), isNot(KeyboardFeedback.none));
    expect(soundFeedback.shouldPlayDetents, isTrue);
    expect(feedbackEvent.type, KeyboardFeedbackType.press);
    expect(feedbackEvent.sensorId, isNull);
    expect(controller.pressedBindings.value, isEmpty);
    expect(
      () => controller.pressedBindings.value.add(key),
      throwsUnsupportedError,
    );
    expect(controller.pressedKeyIds.value, isEmpty);
    controller.showPressed('a', isPressed: true);
    expect(controller.pressedKeyIds.value, {'a'});
    controller.clearShownPressed();
    expect(controller.pressedKeyIds.value, isEmpty);
    expect(KeyboardInteraction.typing, isA<KeyboardInteraction>());
    expect(KeyboardInteraction.select, isA<KeyboardInteraction>());
    expect(KeyboardInteraction.display, isA<KeyboardInteraction>());
    const combo = KeyCombo(
      keyIds: {'a', 'b'},
      binding: KeyBinding(action: KeyboardAction.enter()),
      layerNames: {'default'},
    );
    expect(combo.keyIds, {'a', 'b'});
    expect(combo.timeout, const Duration(milliseconds: 50));
    expect(combo.slowRelease, isFalse);
    expect(combo.copyWith(layerNames: null).layerNames, isNull);
    expect(controller.keymap.combos, isEmpty);
    final marks = KeyMarks({'a': const KeyMark.success()});
    addTearDown(marks.dispose);
    expect(marks['a'], const KeyMark.success());
    expect(marks.all, {'a': const KeyMark.success()});
    expect(KeyboardTheme.materialLight.mark, isNotNull);
    expect(KeyMark, isA<Type>());
    expect(KeyMarks, isA<Type>());
    expect(KeyboardMarkTheme, isA<Type>());
    expect(KeySelection, isA<Type>());
    const selection = KeySelection(
      slotId: 'a',
      layerName: 'default',
      bounds: Rect.fromLTWH(0, 0, 10, 10),
    );
    expect(selection.binding, isNull);
    expect(selection.isSensor, isFalse);
    expect(selection.groupId, isNull);
    expect(KeyGroupSelection, isA<Type>());
    const groupSelection = KeyGroupSelection(
      groupId: 'd',
      layerName: 'default',
      memberIds: ['d.up', 'd.right'],
      bounds: Rect.fromLTWH(0, 0, 10, 10),
    );
    expect(groupSelection.memberIds, ['d.up', 'd.right']);
    final selectable = LayeredKeyboard(
      controller: controller,
      interaction: KeyboardInteraction.select,
      onKeySelected: (_) {},
      marks: marks,
    );
    expect(selectable.interaction, KeyboardInteraction.select);
    expect(selectable.onKeySelected, isNotNull);
    expect(selectable.onGroupSelected, isNull);
    expect(
      LayeredKeyboard(
        controller: controller,
        onGroupSelected: (_) {},
      ).onGroupSelected,
      isNotNull,
    );
    expect(selectable.marks, marks);
    final overlay = LayeredKeyboardOverlay(
      controller: controller,
      interaction: KeyboardInteraction.display,
      marks: marks,
      child: const SizedBox(),
    );
    expect(overlay.interaction, KeyboardInteraction.display);
    expect(overlay.marks, marks);
    expect(layout.keyIds, ['a']);
    expect(layout.intrinsicUnits, 2);
    const placedLayout = KeyboardLayout(
      'placed',
      RowNode([LayoutChild.flex(KeySlot('a'), 1)]),
      physicalKeys: {'a': PhysicalKeyboardKey.keyA},
    );
    expect(placedLayout.physicalKeys, {'a': PhysicalKeyboardKey.keyA});
    expect(placedLayout.physicalKeyIds, {PhysicalKeyboardKey.keyA: 'a'});
    expect(placedLayout.copyWith().physicalKeys, placedLayout.physicalKeys);
    expect(PhysicalKeyLookup.layoutOnly, isA<PhysicalKeyLookup>());
    expect(PhysicalKeyLookup.layoutThenBindings, isA<PhysicalKeyLookup>());
    expect(PhysicalKeyLookup.bindingsOnly, isA<PhysicalKeyLookup>());
    expect(strip.intrinsicUnits, 1);
    expect(strip.axis, Axis.vertical);
    expect(geometry.focusOrder, 0);
    expect(geometry.rotation, 0);
    expect(geometry.bounds, geometry.hitBounds);
    expect(geometry.center, geometry.hitBounds.center);

    const turnedChild = CanvasChild(
      KeySlot('a'),
      x: 0,
      y: 0,
      width: 1,
      height: 1,
      rotation: 25,
      pivot: Offset(0, 0),
      isLabelUpright: true,
    );
    expect(turnedChild.rotation, 25);
    expect(turnedChild.pivot, const Offset(0, 0));
    expect(turnedChild.isLabelUpright, isTrue);
    const plainChild = CanvasChild(
      KeySlot('a'),
      x: 0,
      y: 0,
      width: 1,
      height: 1,
    );
    expect(plainChild.rotation, 0);
    expect(plainChild.pivot, isNull);
    expect(plainChild.isLabelUpright, isFalse);
    final fitted = CanvasNode.fitted([turnedChild], padding: 0.5);
    expect(fitted.width, greaterThan(1));
    expect(fitted.height, greaterThan(1));
    expect(fitted.children.single.rotation, 25);

    const polygon = KeyShape.polygon([
      Offset(0, 0),
      Offset(1, 0),
      Offset(0, 1),
    ]);
    expect(polygon, isA<PolygonKeyShape>());
    expect((polygon as PolygonKeyShape).vertices, hasLength(3));
    expect(
      polygon,
      const KeyShape.polygon([Offset(0, 0), Offset(1, 0), Offset(0, 1)]),
    );
    const regular = KeyShape.regularPolygon(sides: 6, rotation: 15);
    expect(regular, isA<RegularPolygonKeyShape>());
    expect((regular as RegularPolygonKeyShape).sides, 6);
    expect(regular.rotation, 15);
    final outlineShape = CustomKeyShape.outline(
      (cell, inset) => Path()..addRect(cell.deflate(inset)),
    );
    expect(outlineShape.outlineBuilder, isNotNull);
    expect(
      outlineShape.pathFor(const Rect.fromLTWH(0, 0, 40, 40)).getBounds(),
      const Rect.fromLTWH(0, 0, 40, 40),
    );
    expect(
      const KeyShape.customOutline(_outlineRect),
      const CustomKeyShape.outline(_outlineRect),
    );
    expect(geometry.outlineInset, 0);
    expect(geometry.outlineCornerRadius, 0);

    final triangles = Tessellations.triangles(rows: 1, columns: 2);
    expect(triangles.width, 1.5);
    expect((triangles.children[1].node as KeySlot).id, 't:0:1');
    final hexagons = Tessellations.hexagons(
      rows: 1,
      columns: 1,
      orientation: HexOrientation.flatTop,
    );
    expect(hexagons.height, 1);
    expect(HexOrientation.pointyTop, isA<HexOrientation>());
    final rhombi = Tessellations.rhombi(rows: 1, columns: 1);
    expect(rhombi.children.single.width, closeTo(1.5, 1e-9));
    expect(Tessellations, isA<Type>());

    const group = KeyGroupNode(
      id: 'arrows',
      width: 3,
      height: 3,
      outline: KeyGroupOutline.union(padding: 0.08),
      semanticLabel: 'Arrows',
      members: [
        CanvasChild(KeySlot('up'), x: 1, y: 0, width: 1, height: 1),
        CanvasChild(KeySlot('right'), x: 2, y: 1, width: 1, height: 1),
        CanvasChild(KeySlot('down'), x: 1, y: 2, width: 1, height: 1),
        CanvasChild(KeySlot('left'), x: 0, y: 1, width: 1, height: 1),
      ],
    );
    expect(group, isA<KeyGroupNode>());
    expect(group.intrinsicUnits, 3);
    expect(group.isPartitioned, isFalse);
    expect(group.touch, KeyGroupTouch.independent);
    expect(group.chordAngle, 30);
    expect(group.outline, const KeyGroupOutline.union(padding: 0.08));
    expect(const KeyGroupOutline.hull(), const KeyGroupOutline.hull());
    expect(
      const KeyGroupOutline.plate(KeyShape.ellipse()),
      isNot(const KeyGroupOutline.none()),
    );
    const partitioned = KeyGroupNode.partitioned(
      id: 'hat',
      startAngle: -22.5,
      centerRadius: 0.3,
      centerId: 'hat.press',
      sectorIds: ['n', 'ne', 'e', 'se', 's', 'sw', 'w', 'nw'],
    );
    expect(partitioned.isPartitioned, isTrue);
    expect(partitioned.sectorIds, hasLength(8));
    expect(partitioned.centerId, 'hat.press');
    expect(partitioned.touch, KeyGroupTouch.roll);
    expect(partitioned.chordAngle, 30);
    expect(KeyGroupTouch.chord, isA<KeyGroupTouch>());

    final dPad = KeyGroups.dPad(id: 'dpad', center: 'ok');
    expect(dPad.sectorIds, ['dpad.up', 'dpad.right', 'dpad.down', 'dpad.left']);
    expect(dPad.centerId, 'ok');
    expect(dPad.semanticLabel, 'D-pad');
    expect(KeyGroups.cross(id: 'x').shape, isA<PolygonKeyShape>());
    final diamond = KeyGroups.diamond(
      id: 'face',
      top: 'y',
      right: 'b',
      bottom: 'a',
      left: 'x',
    );
    expect(diamond.members, hasLength(4));
    expect(diamond.width, 1);
    expect(KeyGroups.invertedT(id: 'arrows').height, 2);
    expect(KeyGroups, isA<Type>());

    expect(geometry.groupId, isNull);
    expect(KeyGroupTheme, isA<Type>());
    expect(KeyboardTheme.materialLight.keyGroup, isNull);
    expect(KeyboardTheme.materialLight.effectiveKeyGroup.plateColor, isNotNull);
    expect(KeyboardTheme.materialLight.effectiveKeyGroup.defaultPadding, 0.1);

    const turnedGeometry = KeyGeometry(
      hitBounds: Rect.fromLTWH(0, 0, 10, 10),
      keycap: Rect.fromLTWH(1, 1, 8, 8),
      focusOrder: 0,
      rotation: 0.5,
    );
    expect(turnedGeometry.center, const Offset(5, 5));
    expect(turnedGeometry.bounds.width, greaterThan(10));
    final roundTrip = turnedGeometry.toLocal(
      turnedGeometry.toBody(const Offset(1, 2)),
    );
    expect(roundTrip.dx, closeTo(1, 0.1));
    expect(roundTrip.dy, closeTo(2, 0.1));
    expect(turnedGeometry.outlinePath.contains(const Offset(5, 5)), isTrue);
    expect(span.flex, 2);
    expect(rowGap.flex, 1);
    expect(rowSensor.flex, 1);
    expect(split.units, 2);
    expect(split.axis, Axis.horizontal);
    expect(split.keys, [key, key]);
    expect(pinnedLayout.pinnedUnits, 1);
    expect(pinnedLayer.layout!.pinnedUnits, 1);
    expect(target.value.text, 'a');
    expect(target.hints, const TextTargetHints());
    expect(
      const TextTargetHints(isAutocorrectEnabled: false).isAutocorrectEnabled,
      isFalse,
    );
    expect(composer.enableDoubleSpacePeriod, isFalse);
    expect(words.handled, 1);
    expect(TextTarget, isA<Type>());
    expect(TextInputClientTarget, isA<Type>());
    final bareOverlay = LayeredKeyboardOverlay(
      controller: controller,
      child: const SizedBox(),
    );
    expect(bareOverlay.theme, isNull);
    expect(bareOverlay.strings, isNull);
    expect(bareOverlay.feedback, isNull);
    expect(InputComposer, isA<Type>());
    expect(InputStage, isA<Type>());
    expect(MultiTapStage, isA<Type>());
    expect(SuggestionProvider, isA<Type>());
    expect(SuggestionQuery, isA<Type>());
    expect(SuggestionCancellation, isA<Type>());
    expect(Suggestion, isA<Type>());
    expect(KeyboardSuggestionTheme, isA<Type>());
  });

  test('panel ids name the panels package panels', () {
    expect(KeyboardPanelIds.emoji, 'emoji');
    expect(KeyboardPanelIds.emojiSearch, 'emoji_search');
    expect(KeyboardPanelIds.clipboard, 'clipboard');
    expect(KeyboardPanelIds.textEditing, 'text-editing');
    expect(KeyboardPanelIds.menu, 'menu');
    expect(KeyboardPanelIds.language, 'language');
    expect(KeyboardPanelIds.appearance, 'appearance');
  });

  test('a custom text target supplies four members and gets the rest', () {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    final target = _HostTextTarget(controller);
    addTearDown(target.dispose);

    target.commitText('héllo');
    expect(controller.text, 'héllo');
    target.deleteSurrounding(1, 0);
    expect(controller.text, 'héll');
    target.batch(() {
      target.deleteSurrounding(1, 0);
      target.commitText('o');
    });
    expect(controller.text, 'hélo');
    target.applyValue(
      target.value.copyWith(
        selection: const TextSelection(baseOffset: 0, extentOffset: 4),
      ),
    );
    expect(controller.selection.isCollapsed, isFalse);
    // What the field can't do, the target says so.
    expect(target.undo(), isFalse);
    expect(target.redo(), isFalse);
    expect(
      target.insertContent(
        const KeyboardInsertedContent(
          mimeType: 'image/gif',
          uri: 'content://a',
        ),
      ),
      isFalse,
    );
    target.performAction(TextInputAction.done);
    expect(controller.text, 'hélo');
  });

  test('every key binding factory takes the presentation parameters', () {
    const icon = IconData(0xE001);
    const activeIcon = IconData(0xE002);
    const alternates = [
      KeyAlternate(action: KeyboardAction.character('é'), label: 'é'),
    ];
    const legends = {KeyLegendPosition.topRight: KeyLegend('hint')};
    final character = KeyBinding.character(
      'e',
      icon: icon,
      activeIcon: activeIcon,
      alternates: alternates,
      legends: legends,
      primaryPosition: KeyLegendPosition.topLeft,
      semanticLabel: 'letter e',
      data: 1,
    );
    expect(character.icon, icon);
    expect(character.activeIcon, activeIcon);
    expect(character.alternates, alternates);
    expect(character.legends, legends);
    expect(character.primaryPosition, KeyLegendPosition.topLeft);
    expect(character.semanticLabel, 'letter e');
    expect(character.data, 1);

    final holdTap = KeyBinding.holdTap(
      tap: const KeyboardAction.character('a'),
      hold: const KeyboardAction.layerMomentary('symbols'),
      icon: icon,
      activeIcon: activeIcon,
      alternates: alternates,
      legends: legends,
      labelBuilder: _testLabelBuilder,
    );
    expect(holdTap.icon, icon);
    expect(holdTap.activeIcon, activeIcon);
    expect(holdTap.alternates, alternates);
    expect(holdTap.legends, legends);
    expect(holdTap.labelBuilder, _testLabelBuilder);

    final layer = KeyBinding.layerTo(
      'symbols',
      icon: icon,
      legends: legends,
      alternates: alternates,
    );
    expect(layer.legends, legends);
    expect(layer.alternates, alternates);

    const shift = KeyBinding.shift(icon: icon, activeIcon: activeIcon);
    expect(shift.icon, icon);
    expect(shift.activeIcon, activeIcon);
    const space = KeyBinding.space(legends: legends);
    expect(space.legends, legends);
    final macro = KeyBinding.macro('hi', icon: icon, alternates: alternates);
    expect(macro.icon, icon);
    expect(macro.alternates, alternates);
  });

  test('a clipboard history is implementable and both pipelines take it', () {
    final history = _TestClipboardHistory();
    final composer = InputComposer(clipboardHistory: history);
    addTearDown(composer.dispose);
    expect(composer.clipboardHistory, history);
    expect(
      const LayeredKeyboardInput(child: SizedBox()).clipboardHistory,
      isNull,
    );
    final input = LayeredKeyboardInput(
      clipboardHistory: _TestClipboardHistory(),
      child: const SizedBox(),
    );
    expect(input.clipboardHistory, isA<ClipboardHistory>());
  });

  test('the panels controller is on the controller', () {
    final controller = LayeredKeyboardController(keymap: UsEnKeymap.standard);
    addTearDown(controller.dispose);

    expect(controller.panels, isA<KeyboardPanelController>());
    expect(controller.panels.hasOpenPanel, isFalse);
    controller.panels.open('emoji');
    expect(controller.panels.stack, ['emoji']);
    expect(controller.panels.topPanelId, 'emoji');
    expect(controller.panels.hasOpenPanel, isTrue);
    controller.panels.replaceTop('emoji_search');
    expect(controller.panels.topPanelId, 'emoji_search');
    controller.panels.setBackHandler('emoji_search', () => true);
    controller.panels.close();
    expect(controller.panels.hasOpenPanel, isFalse);
    controller.panels
      ..open('menu')
      ..open('clipboard')
      ..closeAll();
    expect(controller.panels.stack, isEmpty);
  });

  test('activations are taps and shouldRepeat, heard after key listeners', () {
    final seen = <String>[];
    final controller = LayeredKeyboardController(
      keymap: UsEnKeymap.standard,
      onKeyEvent: (event) => seen.add('key:${event.type.name}'),
      onActivation: (event) => seen.add('activation:${event.type.name}'),
    );
    addTearDown(controller.dispose);

    controller.tapBinding(KeyBinding.character('a'));
    expect(seen, ['key:keyTap', 'activation:keyTap']);

    seen.clear();
    expect(
      LayeredKeyboardEvent(
        type: LayeredKeyboardEventType.keyDown,
        binding: KeyBinding.character('a'),
        layerName: 'default',
      ).isActivation,
      isFalse,
    );
    expect(
      LayeredKeyboardEvent(
        type: LayeredKeyboardEventType.keyRepeat,
        binding: KeyBinding.character('a'),
        layerName: 'default',
      ).isActivation,
      isTrue,
    );

    void listener(LayeredKeyboardEvent event) =>
        seen.add('extra:${event.type.name}');
    controller.addActivationListener(listener);
    controller.tapBinding(KeyBinding.character('b'));
    expect(seen, ['key:keyTap', 'activation:keyTap', 'extra:keyTap']);
    controller.removeActivationListener(listener);
    seen.clear();
    controller.tapBinding(KeyBinding.character('c'));
    expect(seen, ['key:keyTap', 'activation:keyTap']);

    seen.clear();
    controller.tapAction(const KeyboardAction.character('d'));
    expect(seen, ['key:keyTap', 'activation:keyTap']);
  });

  test('a panel context taps a binding with an alternate or override', () {
    final controller = LayeredKeyboardController(keymap: UsEnKeymap.standard);
    addTearDown(controller.dispose);
    final seen = <KeyboardAction>[];
    controller.addKeyEventListener((event) => seen.add(event.effectiveAction));

    final panel = KeyboardPanelContext(
      panelId: 'test',
      controller: controller,
      theme: KeyboardTheme.materialLight,
      scaleFactor: 1,
      strings: KeyboardStrings.english,
    );
    panel.tap(
      KeyBinding.character('x'),
      alternate: const KeyAlternate(
        action: KeyboardAction.character('y'),
        label: 'y',
      ),
    );
    expect(seen.last, const KeyboardAction.character('y'));
    panel.tap(
      KeyBinding.character('x'),
      actionOverride: const KeyboardAction.character('z'),
    );
    expect(seen.last, const KeyboardAction.character('z'));
  });

  test('attachTarget types into its target until detached', () {
    final field = TextEditingController();
    addTearDown(field.dispose);
    final other = TextEditingController();
    addTearDown(other.dispose);
    final keyboard = LayeredKeyboardController(keymap: UsEnKeymap.standard);
    addTearDown(keyboard.dispose);
    final target = TextEditingControllerTarget(field);
    addTearDown(target.dispose);

    final attachment = keyboard.attachTarget(
      target,
      capitalization: TextCapitalization.sentences,
    );
    expect(attachment.composer, isA<InputComposer>());
    keyboard.tapBinding(KeyBinding.character('a'));
    expect(field.text, 'A');

    attachment.detach();
    keyboard.tapBinding(KeyBinding.character('b'));
    expect(field.text, 'A');

    // Attaching again detaches the previous target.
    final otherTarget = TextEditingControllerTarget(other);
    addTearDown(otherTarget.dispose);
    keyboard.attachTarget(otherTarget);
    keyboard.attachTarget(target);
    keyboard.tapBinding(KeyBinding.character('c'));
    expect(field.text, 'Ac');
    expect(other.text, isEmpty);
  });

  test('a device output is implementable and the controller takes it', () {
    final output = _TestDeviceOutput();
    addTearDown(output.dispose);
    final controller = LayeredKeyboardController(
      keymap: UsEnKeymap.standard,
      deviceOutput: output,
    );
    addTearDown(controller.dispose);

    expect(controller.deviceOutput, output);
    expect(controller.output, KeyboardOutput.emulatedDevices);
    // The defaults a subclass inherits.
    expect(output.targetLayout, isNull);
    expect(output.mouseButtonCount, 0);
    expect(output.hasGamepad, isFalse);
    expect(output.hasTouchpad, isFalse);
    expect(output.hasHorizontalWheel, isFalse);
    expect(output.auxiliaryAxis(AuxiliaryAxis.throttle), isNull);
    expect(output.keyboardLeds.value, isNull);
    output.pressKey(PhysicalKeyboardKey.keyA);
    output.pressGamepadButton(GamepadButton.south);
    output.handleCustomAction(
      const KeyboardAction.custom('beacon') as NamedCustomAction,
      isDown: true,
    );
    expect(
      TargetKeyboardLayout.us.strokesFor('a')?.single.key,
      PhysicalKeyboardKey.keyA,
    );
    expect(emulatedKeyLabel(PhysicalKeyboardKey.keyA)?.label, 'A');
    expect(ConsumerKeys.volumeUp.usbHidUsage, 0x000C00E9);
    expect(SystemKeys.power.usbHidUsage, 0x00010081);
    expect(const KeyboardLeds(isCapsLock: true).isCapsLock, isTrue);
  });

  test('a key style merges per key and string ids name keys', () {
    const style = KeyStyle(
      color: Color(0xFF111111),
      pressedColor: Color(0xFF222222),
      textColor: Color(0xFFEEEEEE),
      borderRadius: BorderRadius.all(Radius.circular(4)),
    );
    const key = KeyBinding(
      action: KeyboardAction.character('a'),
      label: 'a',
      fallThroughId: 'space',
      style: style,
    );
    expect(key.fallThroughId, 'space');
    expect(key.style, style);
    expect(
      style.copyWith(color: const Color(0xFF333333)).color,
      const Color(0xFF333333),
    );
    expect(KeyStyle.lerp(style, null, 0).color, style.color);
    expect(const KeyStyle(), isNot(style));

    final built = UsEnKeymap.build(
      hasEmojiKey: true,
      hasNumberRow: true,
      pointingStick: PointingStickPlacement.key,
    );
    expect(built.layer('default'), isNotNull);
    expect(built.layer('missing'), isNull);
    expect(built.layout('missing'), isNull);
    expect(built.layerNames, ['default', 'symbols', 'symbolsAlt', 'numbers']);
    expect(built.defaultLayerName, 'default');
    expect(UsEnKeymap.standard.name, 'English (US)');
    expect(
      UsEnKeymap.standard
          .layer('default')!
          .bindings
          .values
          .any((binding) => binding.fallThroughId == 'emoji'),
      isFalse,
    );
  });

  test('keyboard sizing and behavior group the keyboard parameters', () {
    const StretchedKeyboardSizing sizing = StretchedKeyboardSizing();
    expect(sizing.width, isNull);
    expect(sizing.height, isNull);
    expect(sizing.bodyUnits, isNull);
    expect(sizing.minWidth, 320);
    expect(sizing.maxWidth, 960);
    expect(sizing.baseWidth, 400);
    expect(sizing.minScale, 0.85);
    expect(sizing.maxScale, 1.4);
    expect(sizing.copyWith(width: 500, bodyUnits: 4).width, 500);
    expect(sizing.copyWith(width: 500).bodyUnits, isNull);
    const StretchedKeyboardSizing sized = StretchedKeyboardSizing(
      width: 500,
      height: 200,
      bodyUnits: 4,
    );
    expect(sized.copyWith(width: null).width, isNull);
    expect(sized.copyWith(height: null).height, isNull);
    expect(sized.copyWith(bodyUnits: null).bodyUnits, isNull);
    expect(sized.copyWith().width, 500);
    expect(sizing.copyWith(maxWidth: 800), isNot(sizing));
    expect(
      const KeyboardSizing.stretched(width: 500, maxWidth: 800),
      const KeyboardSizing.stretched(width: 500, maxWidth: 800),
    );
    expect(
      const KeyboardSizing.stretched(width: 500).hashCode,
      const KeyboardSizing.stretched(width: 500).hashCode,
    );

    const behavior = KeyboardBehavior();
    expect(behavior.showPressPopups, isNull);
    expect(behavior.showKeyHints, isTrue);
    expect(behavior.showKeyCaptions, isTrue);
    expect(
      behavior.alternatePopupOrientation,
      AlternatePopupOrientation.horizontal,
    );
    expect(behavior.isDimmedOnAlternatePopup, isTrue);
    expect(behavior.enableAlternateSlide, isTrue);
    expect(behavior.alternateSlideThreshold, isNull);
    expect(behavior.enableSpacebarTrackpad, isTrue);
    expect(behavior.enableKeyPressAnimation, isTrue);
    expect(behavior.enableFocusNavigation, isFalse);
    expect(behavior.shapeHitPolicy, KeyShapeHitPolicy.nearest);
    expect(behavior.longPressDuration, const Duration(milliseconds: 300));
    expect(behavior.copyWith(showPressPopups: false).showPressPopups, isFalse);
    const popping = KeyboardBehavior(
      showPressPopups: true,
      alternateSlideThreshold: 24,
    );
    expect(popping.copyWith(showPressPopups: null).showPressPopups, isNull);
    expect(
      popping.copyWith(alternateSlideThreshold: null).alternateSlideThreshold,
      isNull,
    );
    expect(popping.copyWith().showPressPopups, isTrue);
    expect(
      behavior
          .copyWith(isDimmedOnAlternatePopup: false)
          .isDimmedOnAlternatePopup,
      isFalse,
    );
    expect(
      const KeyboardBehavior(showPressPopups: true),
      const KeyboardBehavior(showPressPopups: true),
    );

    final controller = LayeredKeyboardController(keymap: UsEnKeymap.standard);
    addTearDown(controller.dispose);
    final keyboard = LayeredKeyboard(
      controller: controller,
      sizing: const KeyboardSizing.stretched(width: 500),
      behavior: const KeyboardBehavior(showPressPopups: false),
    );
    expect(keyboard.sizing, const KeyboardSizing.stretched(width: 500));
    expect(keyboard.behavior.showPressPopups, isFalse);
    expect(
      LayeredKeyboard(controller: controller).sizing,
      const KeyboardSizing.stretched(),
    );
    expect(
      LayeredKeyboard(controller: controller).behavior,
      const KeyboardBehavior(),
    );

    final input = LayeredKeyboardInput(
      theme: KeyboardTheme.materialDark,
      sizing: const KeyboardSizing.stretched(height: 200),
      behavior: const KeyboardBehavior(enableFocusNavigation: true),
      language: KeyboardLanguage.usEnglish,
      child: const SizedBox(),
    );
    expect(input.theme, KeyboardTheme.materialDark);
    expect(input.sizing, const KeyboardSizing.stretched(height: 200));
    expect(input.behavior?.enableFocusNavigation, isTrue);
    expect(input.language?.id, 'en');
    const bareInput = LayeredKeyboardInput(child: SizedBox());
    expect(bareInput.theme, isNull);
    expect(bareInput.toolbar, isNull);
    expect(bareInput.footer, isNull);
    expect(bareInput.panels, isEmpty);
    expect(bareInput.sizing, isNull);
    expect(bareInput.behavior, isNull);
    expect(bareInput.language, isNull);
    expect(bareInput.languages, isNull);

    const resolver = DefaultKeymapResolver();
    const bareLanguage = KeyboardLanguage(id: 'test', name: 'Test');
    expect(
      resolver(
        const KeymapRequest(
          configuration: TextInputConfiguration(),
          language: bareLanguage,
        ),
      ),
      UsEnKeymap.standard,
    );

    const motion = KeyboardMotionTheme();
    expect(motion.showDuration, isNull);
    expect(motion.showCurve, isNull);
    final shown = motion.copyWith(
      showDuration: const Duration(milliseconds: 120),
      showCurve: Curves.linear,
    );
    expect(shown.showDuration, const Duration(milliseconds: 120));
    expect(shown.showCurve, Curves.linear);
    expect(
      KeyboardMotionTheme.lerp(motion, shown, 0.5)?.showDuration,
      const Duration(milliseconds: 210),
    );
    expect(KeyboardMotionTheme.lerp(null, null, 0.5), isNull);
  });

  test('every built-in keymap starts on a layer it defines', () {
    for (final keymap in [
      UsEnKeymap.standard,
      EmailKeymap.standard,
      UrlKeymap.standard,
      PasswordKeymap.standard,
      DigitPadKeymap.standard,
      PhoneKeymap.standard,
      DateTimeKeymap.standard,
      NumericKeymap.decimal,
      NumericKeymap.signed,
      NumericKeymap.standard,
    ]) {
      expect(keymap.layer(keymap.defaultLayerName), isNotNull);
    }
  });

  test('the sensor kit library exports what a sensor package builds with', () {
    expect(SensorEngine, isA<Type>());
    expect(SensorEngineContext, isA<Type>());
    expect(MotionTicker, isA<Type>());
    expect(SensorContact, isA<Type>());
    expect(SensorPressVisuals, isA<Type>());
    expect(SensorEnvironment, isA<Type>());
    expect(DirectionOutput, isA<Type>());
    expect(SensorPalette, isA<Type>());
    expect(SensorOutline, isA<Type>());
    expect(SensorFaceDetails, isA<Type>());
    expect(SensorDirection, isA<Type>());
    expect(SensorKeyPress, isA<Type>());
    expect(CustomSensor, isA<Type>());
    expect(CustomSensorBinding, isA<Type>());
    expect(KeyboardThemeExtension, isA<Type>());

    const contact = SensorContact(
      pointer: 1,
      localPosition: Offset(10, 20),
      delta: Offset(2, 3),
      sensorRect: Rect.fromLTWH(100, 200, 50, 60),
      timeStamp: Duration(milliseconds: 16),
    );
    expect(contact.globalPosition, const Offset(110, 220));
    expect(contact.at(const Offset(5, 5)).localPosition, const Offset(5, 5));

    const visuals = SensorPressVisuals();
    expect(visuals.direction, isNull);
    expect(visuals.directions, isEmpty);
    expect(visuals.value, 0);
    const environment = SensorEnvironment();
    expect(environment.scaleFactor, 1);
    expect(SensorDirection.up.binding.action, const KeyboardAction.arrowUp());
    expect(SensorDirection.sectorOf(const Offset(3, 1)), SensorDirection.right);
    expect(SensorDirection.ofDPad(DPadDirection.down), SensorDirection.down);

    final theme = KeyboardTheme.materialLight;
    final palette = SensorPalette(theme.effectiveSensor);
    expect(palette.surface, theme.effectiveSensor.backgroundColor);
    final outline = SensorOutline(
      shape: null,
      borderRadius: BorderRadius.circular(8),
      textDirection: TextDirection.ltr,
    );
    expect(
      outline.pathFor(const Size(40, 30)).getBounds().size,
      const Size(40, 30),
    );

    const shaped = StickResponse();
    final lean = shaped.apply(1, 0);
    expect(lean.x, greaterThan(0));
    expect(PointingStickCurve.standard.speedFor(20), greaterThan(0));
    final coasting = ScrollCoasting()..start(velocityX: 100, velocityY: 0);
    expect(coasting.speed, greaterThan(0));
    expect(coasting.step().x, greaterThan(0));
    expect(WheelDetents(detentPixels: 10).add(25).crossed, 2);
    expect(const DPadSectors(directions: 4).resolve(1, 0), {
      DPadDirection.right,
    });
  });
  test('key behaviours are public keymap types', () {
    const morph = ModMorphBehavior(
      normal: KeyboardAction.character('/'),
      morphed: KeyboardAction.character('?'),
    );
    const dance = TapDanceBehavior(
      taps: [KeyboardAction.character('a'), KeyboardAction.character('b')],
    );
    final behaviorKey = KeyBinding.behavior(morph, label: '/', data: 'm');
    final danceKey = KeyBinding.behavior(dance, label: 'a');

    expect(KeyBehavior, isA<Type>());
    expect(KeyBehaviorState, isA<Type>());
    expect(KeyBehaviorContext, isA<Type>());
    expect(behaviorKey.action, isA<BehaviorAction>());
    expect((behaviorKey.action as BehaviorAction).behavior, same(morph));
    expect(behaviorKey.data, 'm');
    expect(dance.hintLabelForCount(0), 'a');
    expect(dance.hintLabelForCount(1), 'b');
    expect(
      morph.resolve(isShifted: true, activeModifiers: const {}),
      const KeyboardAction.character('?'),
    );
    expect(
      morph.resolve(isShifted: false, activeModifiers: const {}),
      const KeyboardAction.character('/'),
    );
    expect(
      Keymap(
        name: 'behaviors',
        defaultLayerName: 'default',
        layers: [
          KeyboardLayer.rows('default', [
            [behaviorKey, danceKey],
          ]),
        ],
      ).validate,
      returnsNormally,
    );
  });
}

Widget _testLabelBuilder(BuildContext context, KeyLabelInfo info) =>
    const SizedBox.shrink();

Path _outlineRect(Rect cell, double inset) =>
    Path()..addRect(cell.deflate(inset));

/// A host-side input stage, to show the interface is implementable.
final class _TestInputStage extends InputStage {
  int handled = 0;

  @override
  bool handle(LayeredKeyboardEvent event, TextTarget target) {
    handled++;
    return false;
  }

  @override
  void reset() {}

  @override
  void dispose() {}
}

/// A host-side panel, to show the type is constructible.
Widget _buildPanel(BuildContext context, KeyboardPanelContext panel) =>
    const SizedBox.shrink();

/// A host-side clipboard history, to show the interface is implementable.
class _TestClipboardHistory implements ClipboardHistory {
  final List<String> texts = [];

  @override
  void add(String text) => texts.add(text);
}

/// A host-side text target, with only what a custom [TextTarget] must
/// supply.
final class _HostTextTarget with TextTarget {
  _HostTextTarget(this._controller);

  final TextEditingController _controller;
  bool _disposed = false;

  @override
  bool get isDisposed => _disposed;

  @override
  TextTargetHints get hints => const TextTargetHints();

  @override
  TextEditingValue readValue() => _controller.value;

  @override
  void writeValue(TextEditingValue value) => _controller.value = value;

  void dispose() => _disposed = true;
}

/// A host-side device output, to show a host extends it and overrides
/// only what it drives, inheriting the no-op defaults for the rest.
final class _TestDeviceOutput extends DeviceOutput {
  final ValueNotifier<KeyboardLeds?> _leds = ValueNotifier(null);

  /// Releases the LED notifier.
  void dispose() => _leds.dispose();

  @override
  ValueListenable<KeyboardLeds?> get keyboardLeds => _leds;
}
