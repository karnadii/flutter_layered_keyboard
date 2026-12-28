import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';

/// Checks the rule every `copyWith` follows: a field left out keeps its value,
/// and null clears one that may be null.
///
/// [full] has a value in every nullable field, [same] is a copy with nothing
/// given, and [cleared] has a copy with one field cleared and how to read it.
void _check<T extends Object>(
  T full,
  T same,
  List<(String, T, Object? Function(T))> cleared,
) {
  test('$T.copyWith keeps what is left out and clears what is null', () {
    expect(same, full);
    for (final (field, copy, read) in cleared) {
      expect(read(full), isNotNull, reason: '$field is set before');
      expect(read(copy), isNull, reason: '$field is cleared');
    }
  });
}

const _color = Color(0xFF112233);
const _style = TextStyle(fontSize: 9);
const _radius = BorderRadius.all(Radius.circular(3));
const _side = BorderSide(color: _color);
const _duration = Duration(milliseconds: 7);
const _icon = IconData(0xE001);
const _uno = KeyLegend('uno');

Widget _label(BuildContext context, KeyLabelInfo info) => const SizedBox();

void main() {
  const keyBinding = KeyBinding(
    action: KeyboardAction.character('1'),
    label: '1',
    icon: _icon,
    primaryPosition: KeyLegendPosition.topLeft,
    activeIcon: _icon,
    style: KeyStyle(color: _color),
    alternatePopupOrientation: AlternatePopupOrientation.vertical,
    semanticLabel: 'one',
    role: KeyRole.modifier,
    shiftedLabel: '!',
    shiftedAction: KeyboardAction.character('!'),
    labelBuilder: _label,
    showPressPopup: true,
    showLongPressSemantics: true,
    fallThroughId: 'one',
    data: 1,
  );
  _check<KeyBinding>(keyBinding, keyBinding.copyWith(), [
    (
      'primaryLegend',
      keyBinding.copyWith(primaryLegend: null),
      (value) => value.primaryLegend,
    ),
    ('label', keyBinding.copyWith(label: null), (value) => value.label),
    ('icon', keyBinding.copyWith(icon: null), (value) => value.icon),
    (
      'primaryPosition',
      keyBinding.copyWith(primaryPosition: null),
      (value) => value.primaryPosition,
    ),
    (
      'activeIcon',
      keyBinding.copyWith(activeIcon: null),
      (value) => value.activeIcon,
    ),
    ('style', keyBinding.copyWith(style: null), (value) => value.style),
    (
      'alternatePopupOrientation',
      keyBinding.copyWith(alternatePopupOrientation: null),
      (value) => value.alternatePopupOrientation,
    ),
    (
      'semanticLabel',
      keyBinding.copyWith(semanticLabel: null),
      (value) => value.semanticLabel,
    ),
    ('role', keyBinding.copyWith(role: null), (value) => value.role),
    (
      'shiftedLabel',
      keyBinding.copyWith(shiftedLabel: null),
      (value) => value.shiftedLabel,
    ),
    (
      'shiftedAction',
      keyBinding.copyWith(shiftedAction: null),
      (value) => value.shiftedAction,
    ),
    (
      'labelBuilder',
      keyBinding.copyWith(labelBuilder: null),
      (value) => value.labelBuilder,
    ),
    (
      'showPressPopup',
      keyBinding.copyWith(showPressPopup: null),
      (value) => value.showPressPopup,
    ),
    (
      'showLongPressSemantics',
      keyBinding.copyWith(showLongPressSemantics: null),
      (value) => value.showLongPressSemantics,
    ),
    (
      'fallThroughId',
      keyBinding.copyWith(fallThroughId: null),
      (value) => value.fallThroughId,
    ),
    ('data', keyBinding.copyWith(data: null), (value) => value.data),
  ]);

  const keyLegend = KeyLegend(
    '1',
    icon: _icon,
    style: _style,
    scale: 2,
    builder: _label,
  );
  _check<KeyLegend>(keyLegend, keyLegend.copyWith(), [
    ('text', keyLegend.copyWith(text: null), (value) => value.text),
    ('icon', keyLegend.copyWith(icon: null), (value) => value.icon),
    ('style', keyLegend.copyWith(style: null), (value) => value.style),
    ('builder', keyLegend.copyWith(builder: null), (value) => value.builder),
  ]);

  const keyAlternate = KeyAlternate(
    action: KeyboardAction.character('1'),
    label: '1',
    icon: _icon,
    semanticLabel: 'one',
    labelBuilder: _label,
  );
  _check<KeyAlternate>(keyAlternate, keyAlternate.copyWith(), [
    ('label', keyAlternate.copyWith(label: null), (value) => value.label),
    ('icon', keyAlternate.copyWith(icon: null), (value) => value.icon),
    (
      'semanticLabel',
      keyAlternate.copyWith(semanticLabel: null),
      (value) => value.semanticLabel,
    ),
    (
      'labelBuilder',
      keyAlternate.copyWith(labelBuilder: null),
      (value) => value.labelBuilder,
    ),
  ]);

  const keyCombo = KeyCombo(
    keyIds: {'a', 'b'},
    binding: KeyBinding(action: KeyboardAction.space()),
    layerNames: {'base'},
    requirePriorIdle: _duration,
  );
  _check<KeyCombo>(keyCombo, keyCombo.copyWith(), [
    (
      'layerNames',
      keyCombo.copyWith(layerNames: null),
      (value) => value.layerNames,
    ),
    (
      'requirePriorIdle',
      keyCombo.copyWith(requirePriorIdle: null),
      (value) => value.requirePriorIdle,
    ),
  ]);

  const keyboardLayer = KeyboardLayer(
    name: 'base',
    layoutId: 'board',
    bindings: {},
  );
  _check<KeyboardLayer>(keyboardLayer, keyboardLayer.copyWith(), [
    (
      'layoutId',
      keyboardLayer.copyWith(layoutId: null),
      (value) => value.layoutId,
    ),
  ]);

  final keyboardLayout = const KeyboardLayout(
    'board',
    RowNode([LayoutChild.flex(KeySlot('a'), 1)]),
    pinnedRoot: RowNode([LayoutChild.flex(KeySlot('b'), 1)]),
  );
  _check<KeyboardLayout>(keyboardLayout, keyboardLayout.copyWith(), [
    (
      'pinnedRoot',
      keyboardLayout.copyWith(pinnedRoot: null),
      (value) => value.pinnedRoot,
    ),
  ]);

  final keymap = const Keymap(
    name: 'map',
    layers: [KeyboardLayer(name: 'base', bindings: {})],
    defaultLayoutId: 'board',
  );
  _check<Keymap>(keymap, keymap.copyWith(), [
    (
      'defaultLayoutId',
      keymap.copyWith(defaultLayoutId: null),
      (value) => value.defaultLayoutId,
    ),
  ]);

  const keyboardLanguage = KeyboardLanguage(
    id: 'x',
    name: 'X',
    nativeName: 'x',
    strings: KeyboardStrings.english,
  );
  _check<KeyboardLanguage>(keyboardLanguage, keyboardLanguage.copyWith(), [
    (
      'nativeName',
      keyboardLanguage.copyWith(nativeName: null),
      (value) => value.nativeName,
    ),
    (
      'strings',
      keyboardLanguage.copyWith(strings: null),
      (value) => value.strings,
    ),
  ]);

  const suggestion = Suggestion('hello', label: 'hel');
  _check<Suggestion>(suggestion, suggestion.copyWith(), [
    ('label', suggestion.copyWith(label: null), (value) => value.label),
  ]);

  const suggestionQuery = SuggestionQuery(
    word: 'hel',
    textBeforeCursor: 'hel',
    locale: Locale('en'),
  );
  _check<SuggestionQuery>(suggestionQuery, suggestionQuery.copyWith(), [
    ('locale', suggestionQuery.copyWith(locale: null), (value) => value.locale),
  ]);

  const keyboardFeedbackEvent = KeyboardFeedbackEvent(
    KeyboardFeedbackType.press,
    key: KeyBinding(action: KeyboardAction.space()),
    sensorId: 'stick',
    sensor: PointingStickSensor(),
  );
  _check<KeyboardFeedbackEvent>(
    keyboardFeedbackEvent,
    keyboardFeedbackEvent.copyWith(),
    [
      ('key', keyboardFeedbackEvent.copyWith(key: null), (value) => value.key),
      (
        'sensorId',
        keyboardFeedbackEvent.copyWith(sensorId: null),
        (value) => value.sensorId,
      ),
      (
        'sensor',
        keyboardFeedbackEvent.copyWith(sensor: null),
        (value) => value.sensor,
      ),
    ],
  );

  const keyStyle = KeyStyle(
    color: _color,
    pressedColor: _color,
    textColor: _color,
    iconColor: _color,
    border: _side,
    textStyle: _style,
    hintTextStyle: _style,
    borderRadius: _radius,
    shadow: [],
    keycap: FlatKeycap(),
    isHoming: true,
  );
  _check<KeyStyle>(keyStyle, keyStyle.copyWith(), [
    ('color', keyStyle.copyWith(color: null), (value) => value.color),
    (
      'pressedColor',
      keyStyle.copyWith(pressedColor: null),
      (value) => value.pressedColor,
    ),
    (
      'textColor',
      keyStyle.copyWith(textColor: null),
      (value) => value.textColor,
    ),
    (
      'iconColor',
      keyStyle.copyWith(iconColor: null),
      (value) => value.iconColor,
    ),
    ('border', keyStyle.copyWith(border: null), (value) => value.border),
    (
      'textStyle',
      keyStyle.copyWith(textStyle: null),
      (value) => value.textStyle,
    ),
    (
      'hintTextStyle',
      keyStyle.copyWith(hintTextStyle: null),
      (value) => value.hintTextStyle,
    ),
    (
      'borderRadius',
      keyStyle.copyWith(borderRadius: null),
      (value) => value.borderRadius,
    ),
    ('shadow', keyStyle.copyWith(shadow: null), (value) => value.shadow),
    ('keycap', keyStyle.copyWith(keycap: null), (value) => value.keycap),
    ('isHoming', keyStyle.copyWith(isHoming: null), (value) => value.isHoming),
  ]);

  const flatKeycap = FlatKeycap(shadowColor: _color);
  _check<FlatKeycap>(flatKeycap, flatKeycap.copyWith(), [
    (
      'shadowColor',
      flatKeycap.copyWith(shadowColor: null),
      (value) => value.shadowColor,
    ),
  ]);

  const keyLegendLayout = KeyLegendLayout(
    hintPosition: KeyLegendPosition.topLeft,
    shiftedPosition: KeyLegendPosition.topRight,
    edgeInset: 0.1,
  );
  _check<KeyLegendLayout>(keyLegendLayout, keyLegendLayout.copyWith(), [
    (
      'hintPosition',
      keyLegendLayout.copyWith(hintPosition: null),
      (value) => value.hintPosition,
    ),
    (
      'shiftedPosition',
      keyLegendLayout.copyWith(shiftedPosition: null),
      (value) => value.shiftedPosition,
    ),
    (
      'edgeInset',
      keyLegendLayout.copyWith(edgeInset: null),
      (value) => value.edgeInset,
    ),
  ]);

  const keyboardPopupTheme = KeyboardPopupTheme(
    backgroundColor: _color,
    textColor: _color,
    textStyle: _style,
    borderRadius: _radius,
    highlightColor: _color,
    highlightTextColor: _color,
    backdropBlur: 1,
    gapAboveKey: 1,
    shouldHighlightSourceKey: true,
    itemScale: 1,
    minItemSize: 1,
    padding: 1,
    screenMargin: 1,
  );
  _check<KeyboardPopupTheme>(
    keyboardPopupTheme,
    keyboardPopupTheme.copyWith(),
    [
      (
        'backgroundColor',
        keyboardPopupTheme.copyWith(backgroundColor: null),
        (value) => value.backgroundColor,
      ),
      (
        'textColor',
        keyboardPopupTheme.copyWith(textColor: null),
        (value) => value.textColor,
      ),
      (
        'textStyle',
        keyboardPopupTheme.copyWith(textStyle: null),
        (value) => value.textStyle,
      ),
      (
        'borderRadius',
        keyboardPopupTheme.copyWith(borderRadius: null),
        (value) => value.borderRadius,
      ),
      (
        'highlightColor',
        keyboardPopupTheme.copyWith(highlightColor: null),
        (value) => value.highlightColor,
      ),
      (
        'highlightTextColor',
        keyboardPopupTheme.copyWith(highlightTextColor: null),
        (value) => value.highlightTextColor,
      ),
      (
        'backdropBlur',
        keyboardPopupTheme.copyWith(backdropBlur: null),
        (value) => value.backdropBlur,
      ),
      (
        'gapAboveKey',
        keyboardPopupTheme.copyWith(gapAboveKey: null),
        (value) => value.gapAboveKey,
      ),
      (
        'shouldHighlightSourceKey',
        keyboardPopupTheme.copyWith(shouldHighlightSourceKey: null),
        (value) => value.shouldHighlightSourceKey,
      ),
      (
        'itemScale',
        keyboardPopupTheme.copyWith(itemScale: null),
        (value) => value.itemScale,
      ),
      (
        'minItemSize',
        keyboardPopupTheme.copyWith(minItemSize: null),
        (value) => value.minItemSize,
      ),
      (
        'padding',
        keyboardPopupTheme.copyWith(padding: null),
        (value) => value.padding,
      ),
      (
        'screenMargin',
        keyboardPopupTheme.copyWith(screenMargin: null),
        (value) => value.screenMargin,
      ),
    ],
  );

  const keyboardFocusTheme = KeyboardFocusTheme(
    keyColor: _color,
    highlightColor: _color,
    border: _side,
    scale: 2,
    textStyle: _style,
  );
  _check<KeyboardFocusTheme>(
    keyboardFocusTheme,
    keyboardFocusTheme.copyWith(),
    [
      (
        'keyColor',
        keyboardFocusTheme.copyWith(keyColor: null),
        (value) => value.keyColor,
      ),
      (
        'highlightColor',
        keyboardFocusTheme.copyWith(highlightColor: null),
        (value) => value.highlightColor,
      ),
      (
        'border',
        keyboardFocusTheme.copyWith(border: null),
        (value) => value.border,
      ),
      (
        'scale',
        keyboardFocusTheme.copyWith(scale: null),
        (value) => value.scale,
      ),
      (
        'textStyle',
        keyboardFocusTheme.copyWith(textStyle: null),
        (value) => value.textStyle,
      ),
    ],
  );

  const keyboardSensorTheme = KeyboardSensorTheme(
    backgroundColor: _color,
    pressedColor: _color,
    border: _side,
    borderRadius: _radius,
    accentColor: _color,
    onAccentColor: _color,
    controlColor: _color,
    trackColor: _color,
    markColor: _color,
  );
  _check<KeyboardSensorTheme>(
    keyboardSensorTheme,
    keyboardSensorTheme.copyWith(),
    [
      (
        'backgroundColor',
        keyboardSensorTheme.copyWith(backgroundColor: null),
        (value) => value.backgroundColor,
      ),
      (
        'pressedColor',
        keyboardSensorTheme.copyWith(pressedColor: null),
        (value) => value.pressedColor,
      ),
      (
        'border',
        keyboardSensorTheme.copyWith(border: null),
        (value) => value.border,
      ),
      (
        'borderRadius',
        keyboardSensorTheme.copyWith(borderRadius: null),
        (value) => value.borderRadius,
      ),
      (
        'accentColor',
        keyboardSensorTheme.copyWith(accentColor: null),
        (value) => value.accentColor,
      ),
      (
        'onAccentColor',
        keyboardSensorTheme.copyWith(onAccentColor: null),
        (value) => value.onAccentColor,
      ),
      (
        'controlColor',
        keyboardSensorTheme.copyWith(controlColor: null),
        (value) => value.controlColor,
      ),
      (
        'trackColor',
        keyboardSensorTheme.copyWith(trackColor: null),
        (value) => value.trackColor,
      ),
      (
        'markColor',
        keyboardSensorTheme.copyWith(markColor: null),
        (value) => value.markColor,
      ),
    ],
  );

  const keyGroupTheme = KeyGroupTheme(
    plateColor: _color,
    plateBorder: _side,
    plateShadows: [],
    sectorDividerColor: _color,
  );
  _check<KeyGroupTheme>(keyGroupTheme, keyGroupTheme.copyWith(), [
    (
      'plateColor',
      keyGroupTheme.copyWith(plateColor: null),
      (value) => value.plateColor,
    ),
    (
      'plateBorder',
      keyGroupTheme.copyWith(plateBorder: null),
      (value) => value.plateBorder,
    ),
    (
      'plateShadows',
      keyGroupTheme.copyWith(plateShadows: null),
      (value) => value.plateShadows,
    ),
    (
      'sectorDividerColor',
      keyGroupTheme.copyWith(sectorDividerColor: null),
      (value) => value.sectorDividerColor,
    ),
  ]);

  const keyboardSuggestionTheme = KeyboardSuggestionTheme(
    backgroundColor: _color,
    textColor: _color,
    emphasisTextColor: _color,
    emphasisBackgroundColor: _color,
    textStyle: _style,
    emphasisTextStyle: _style,
    borderRadius: _radius,
  );
  _check<KeyboardSuggestionTheme>(
    keyboardSuggestionTheme,
    keyboardSuggestionTheme.copyWith(),
    [
      (
        'backgroundColor',
        keyboardSuggestionTheme.copyWith(backgroundColor: null),
        (value) => value.backgroundColor,
      ),
      (
        'textColor',
        keyboardSuggestionTheme.copyWith(textColor: null),
        (value) => value.textColor,
      ),
      (
        'emphasisTextColor',
        keyboardSuggestionTheme.copyWith(emphasisTextColor: null),
        (value) => value.emphasisTextColor,
      ),
      (
        'emphasisBackgroundColor',
        keyboardSuggestionTheme.copyWith(emphasisBackgroundColor: null),
        (value) => value.emphasisBackgroundColor,
      ),
      (
        'textStyle',
        keyboardSuggestionTheme.copyWith(textStyle: null),
        (value) => value.textStyle,
      ),
      (
        'emphasisTextStyle',
        keyboardSuggestionTheme.copyWith(emphasisTextStyle: null),
        (value) => value.emphasisTextStyle,
      ),
      (
        'borderRadius',
        keyboardSuggestionTheme.copyWith(borderRadius: null),
        (value) => value.borderRadius,
      ),
    ],
  );

  const keyboardMotionTheme = KeyboardMotionTheme(
    keyPressDuration: _duration,
    keyReleaseDuration: _duration,
    keySlideDuration: _duration,
    keySlideReturnDuration: _duration,
    keyPressDepth: 1,
    panelOpenDuration: _duration,
    panelCloseDuration: _duration,
    keyAreaDuration: _duration,
    popupShowDuration: _duration,
    alternatePopupDuration: _duration,
    barColorDuration: _duration,
    suggestionSwapDuration: _duration,
    showDuration: _duration,
    showCurve: Curves.ease,
  );
  _check<KeyboardMotionTheme>(
    keyboardMotionTheme,
    keyboardMotionTheme.copyWith(),
    [
      (
        'keyPressDuration',
        keyboardMotionTheme.copyWith(keyPressDuration: null),
        (value) => value.keyPressDuration,
      ),
      (
        'keyReleaseDuration',
        keyboardMotionTheme.copyWith(keyReleaseDuration: null),
        (value) => value.keyReleaseDuration,
      ),
      (
        'keySlideDuration',
        keyboardMotionTheme.copyWith(keySlideDuration: null),
        (value) => value.keySlideDuration,
      ),
      (
        'keySlideReturnDuration',
        keyboardMotionTheme.copyWith(keySlideReturnDuration: null),
        (value) => value.keySlideReturnDuration,
      ),
      (
        'keyPressDepth',
        keyboardMotionTheme.copyWith(keyPressDepth: null),
        (value) => value.keyPressDepth,
      ),
      (
        'panelOpenDuration',
        keyboardMotionTheme.copyWith(panelOpenDuration: null),
        (value) => value.panelOpenDuration,
      ),
      (
        'panelCloseDuration',
        keyboardMotionTheme.copyWith(panelCloseDuration: null),
        (value) => value.panelCloseDuration,
      ),
      (
        'keyAreaDuration',
        keyboardMotionTheme.copyWith(keyAreaDuration: null),
        (value) => value.keyAreaDuration,
      ),
      (
        'popupShowDuration',
        keyboardMotionTheme.copyWith(popupShowDuration: null),
        (value) => value.popupShowDuration,
      ),
      (
        'alternatePopupDuration',
        keyboardMotionTheme.copyWith(alternatePopupDuration: null),
        (value) => value.alternatePopupDuration,
      ),
      (
        'barColorDuration',
        keyboardMotionTheme.copyWith(barColorDuration: null),
        (value) => value.barColorDuration,
      ),
      (
        'suggestionSwapDuration',
        keyboardMotionTheme.copyWith(suggestionSwapDuration: null),
        (value) => value.suggestionSwapDuration,
      ),
      (
        'showDuration',
        keyboardMotionTheme.copyWith(showDuration: null),
        (value) => value.showDuration,
      ),
      (
        'showCurve',
        keyboardMotionTheme.copyWith(showCurve: null),
        (value) => value.showCurve,
      ),
    ],
  );

  const keyboardCaseTheme = KeyboardCaseTheme(
    decoration: BoxDecoration(),
    fit: KeyboardCaseFit.keys,
    plate: BoxDecoration(),
  );
  _check<KeyboardCaseTheme>(keyboardCaseTheme, keyboardCaseTheme.copyWith(), [
    (
      'decoration',
      keyboardCaseTheme.copyWith(decoration: null),
      (value) => value.decoration,
    ),
    ('fit', keyboardCaseTheme.copyWith(fit: null), (value) => value.fit),
    ('plate', keyboardCaseTheme.copyWith(plate: null), (value) => value.plate),
  ]);

  const stretchedKeyboardSizing = StretchedKeyboardSizing(
    width: 300,
    height: 200,
    bodyUnits: 4,
  );
  _check<StretchedKeyboardSizing>(
    stretchedKeyboardSizing,
    stretchedKeyboardSizing.copyWith(),
    [
      (
        'width',
        stretchedKeyboardSizing.copyWith(width: null),
        (value) => value.width,
      ),
      (
        'height',
        stretchedKeyboardSizing.copyWith(height: null),
        (value) => value.height,
      ),
      (
        'bodyUnits',
        stretchedKeyboardSizing.copyWith(bodyUnits: null),
        (value) => value.bodyUnits,
      ),
    ],
  );

  const unitKeyboardSizing = UnitKeyboardSizing(unitSize: 40);
  _check<UnitKeyboardSizing>(
    unitKeyboardSizing,
    unitKeyboardSizing.copyWith(),
    [
      (
        'unitSize',
        unitKeyboardSizing.copyWith(unitSize: null),
        (value) => value.unitSize,
      ),
    ],
  );

  const keyboardBehavior = KeyboardBehavior(
    showPressPopups: true,
    alternateSlideThreshold: 5,
  );
  _check<KeyboardBehavior>(keyboardBehavior, keyboardBehavior.copyWith(), [
    (
      'showPressPopups',
      keyboardBehavior.copyWith(showPressPopups: null),
      (value) => value.showPressPopups,
    ),
    (
      'alternateSlideThreshold',
      keyboardBehavior.copyWith(alternateSlideThreshold: null),
      (value) => value.alternateSlideThreshold,
    ),
  ]);

  group('the legend of a key', () {
    const key = KeyBinding(
      action: KeyboardAction.character('1'),
      label: 'one',
      icon: _icon,
    );

    test('label and icon change one part of it', () {
      expect(key.copyWith(label: null).icon, _icon);
      expect(key.copyWith(icon: null).label, 'one');
      expect(key.copyWith(label: 'uno').icon, _icon);
      expect(key.copyWith(label: null, icon: null).primaryLegend, isNull);
    });

    test('a whole legend keeps its style while its text changes', () {
      final whole = key.copyWith(
        primaryLegend: const KeyLegend('one', style: _style, scale: 2),
      );
      final copy = whole.copyWith(label: 'uno');
      expect(
        copy.primaryLegend,
        const KeyLegend('uno', style: _style, scale: 2),
      );
      expect(
        whole.copyWith(primaryLegend: null, label: 'uno').primaryLegend,
        _uno,
      );
    });

    test('an editor can turn a symbol key into Enter', () {
      final symbol = KeyBinding.character('1', shifted: '!');
      final enter = symbol.copyWith(
        action: const KeyboardAction.enter(),
        label: 'Enter',
        shiftedAction: null,
        shiftedLabel: null,
      );
      expect(enter.resolveLabel(isShifted: true, isCapsLocked: false), 'Enter');
      expect(
        enter.resolveTapAction(isShifted: true),
        const KeyboardAction.enter(),
      );
    });
  });

  test('a rows layer pointed at another layout drops its own', () {
    final layer = KeyboardLayer.rows('base', [
      [KeyBinding.character('a')],
    ]);
    expect(layer.layout, isNotNull);
    expect(layer.copyWith(name: 'other').layout, layer.layout);
    expect(layer.copyWith(layoutId: 'other').layout, isNull);
    expect(layer.copyWith(layoutId: null).layout, isNull);
  });
}
