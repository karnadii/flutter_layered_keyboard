import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';

import 'keyboard_harness.dart';

/// A pumped keyboard with its region and key events recorded.
class RegionHarness {
  /// Records the events of [controller].
  RegionHarness(this.controller) {
    controller.addRegionEventListener(regionEvents.add);
    controller.addKeyEventListener(keyEvents.add);
  }

  /// The controller driving the pumped keyboard.
  final LayeredKeyboardController controller;

  /// Every region event so far, oldest first.
  final List<KeyboardRegionEvent> regionEvents = [];

  /// Every key event so far, oldest first.
  final List<LayeredKeyboardEvent> keyEvents = [];

  /// The region events since [mark].
  List<KeyboardRegionEvent> regionEventsAfter(int mark) =>
      regionEvents.sublist(mark);

  /// The key events since [mark].
  List<LayeredKeyboardEvent> keyEventsAfter(int mark) =>
      keyEvents.sublist(mark);

  /// The actions of the key taps since [mark].
  List<KeyboardAction> tappedActionsAfter(int mark) =>
      keyEventsAfter(mark)
          .where((event) => event.type == LayeredKeyboardEventType.keyTap)
          .map((event) => event.effectiveAction)
          .toList();

  /// The actions of the key repeats since [mark].
  List<KeyboardAction> repeatedActionsAfter(int mark) =>
      keyEventsAfter(mark)
          .where((event) => event.type == LayeredKeyboardEventType.keyRepeat)
          .map((event) => event.effectiveAction)
          .toList();
}

/// Pumps a keyboard with one layer of [regions] and a plain layer without them.
///
/// The plain layer is there to remove a region in the middle of a touch.
Future<RegionHarness> pumpRegionKeyboard(
  WidgetTester tester, {
  required KeyboardLayout layout,
  required Map<String, KeyboardRegion> regions,
  Map<KeyId, KeyBinding> bindings = const {},
  KeyboardRepeatConfig repeatConfig = const KeyboardRepeatConfig(),
  KeyboardFeedback feedback = KeyboardFeedback.none,
  EmulatedDevices? devices,
  KeyboardOutput? output,
  double width = 400,
  double? height,
  bool enableFocusNavigation = false,
  double textScale = 1,
  bool disableAnimations = false,
}) {
  final keymap = KeyboardKeymap(
    name: 'regions',
    defaultLayerName: 'default',
    layouts: {'regions': layout},
    layers: {
      'default': KeyboardLayer(
        name: 'default',
        layoutId: 'regions',
        bindings: bindings,
        regions: regions,
      ),
      'plain': KeyboardLayer(
        name: 'plain',
        layoutId: 'regions',
        bindings: bindings,
      ),
    },
  );
  return pumpRegionKeymap(
    tester,
    keymap,
    repeatConfig: repeatConfig,
    feedback: feedback,
    devices: devices,
    output: output,
    width: width,
    height: height,
    enableFocusNavigation: enableFocusNavigation,
    textScale: textScale,
    disableAnimations: disableAnimations,
  );
}

/// Pumps a keyboard showing [keymap].
Future<RegionHarness> pumpRegionKeymap(
  WidgetTester tester,
  KeyboardKeymap keymap, {
  KeyboardRepeatConfig repeatConfig = const KeyboardRepeatConfig(),
  KeyboardFeedback feedback = KeyboardFeedback.none,
  EmulatedDevices? devices,
  KeyboardOutput? output,
  double width = 400,
  double? height,
  bool enableFocusNavigation = false,
  double textScale = 1,
  bool disableAnimations = false,
}) async {
  final controller = LayeredKeyboardController(
    keymap: keymap,
    repeatConfig: repeatConfig,
    devices: devices,
    output: output,
  );
  addTearDown(controller.dispose);
  final harness = RegionHarness(controller);
  await pumpHosted(
    tester,
    LayeredKeyboard(
      controller: controller,
      theme: KeyboardThemes.gboardLight,
      feedback: feedback,
      height: height,
      enableFocusNavigation: enableFocusNavigation,
    ),
    width: width,
    textScale: textScale,
    disableAnimations: disableAnimations,
  );
  return harness;
}

/// The box of region [id] in a pumped keyboard.
Finder regionBox(String id) => find.byKey(ValueKey('region:$id'));

/// The centre of region [id].
Offset regionCenter(WidgetTester tester, String id) =>
    tester.getCenter(regionBox(id));
