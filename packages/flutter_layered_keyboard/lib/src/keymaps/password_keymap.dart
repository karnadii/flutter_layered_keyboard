import '../layout/keyboard_layout.dart';
import '../layout/layout_node.dart';
import '../models/key_alternate.dart';
import '../models/key_binding.dart';
import '../models/keyboard_action.dart';
import '../models/keymap.dart';
import '../models/keyboard_layer.dart';
import 'punctuation_slots.dart';
import 'us_en_keymap.dart';

/// A letters keymap with a number row, for obscured and visible passwords.
///
/// The number row makes digits reachable without leaving the letters layer, and
/// types symbols while Shift is on. The comma and period keys follow the
/// same physical US mapping under Shift (`<` and `>`), instead of the
/// prose keyboard's `!` and `…`.
/// Press previews are still controlled by the keyboard's behavior
/// (`KeyboardBehavior.showPressPopups`).
abstract final class PasswordKeymap {
  /// The password keymap, with five rows on the letters layer.
  static final Keymap standard = from(
    UsEnKeymap.standard,
  ).copyWith(name: 'Password (US)');

  /// [base] with a number row and the punctuation keys beside its spacebar
  /// shifted to the physical US symbols a password is likely to need.
  ///
  /// The number row is added only when the default layer has a layout whose
  /// root is a [ColumnNode] and whose first row is not already a row of digit
  /// keys. A layer without a layout, or with another root shape, keeps its
  /// keys as they are, as does one that already has a number row. The row is
  /// ten digits that type symbols while Shift is on.
  ///
  /// The comma slot shifts to `<` and the period slot to `>`, with the same
  /// alternates as [standard]. The slots are matched by position (see
  /// [PunctuationSlots]), so a language that types its own punctuation there,
  /// such as Arabic `،`, still reaches both.
  static Keymap from(Keymap base) {
    final slots = PunctuationSlots.of(base);
    return _withNumberRow(
      base.mapBindings((layer, id, key) {
        if (layer != base.defaultLayerName) return key;
        if (id == slots.comma) return _lessThan(key);
        if (id == slots.period) return _greaterThan(key);
        return key;
      }),
    ).copyWith(name: 'Password (${base.name})');
  }

  static const String _numberRowSlotPrefix = 'password.number:';

  static final RegExp _digit = RegExp(r'^\p{Nd}$', unicode: true);

  /// [keymap] with the password number row above its default layer's keys,
  /// unless that layer already starts with one.
  static Keymap _withNumberRow(Keymap keymap) {
    final layer = keymap.defaultLayer;
    final layout = layer.layout;
    if (layout == null) return keymap;
    final root = layout.root;
    if (root is! ColumnNode || _hasNumberRow(layer, root)) return keymap;
    final ids = [
      for (var index = 0; index < _numberRow.length; index++)
        '$_numberRowSlotPrefix$index',
    ];
    final newLayout = KeyboardLayout.validated(
      layout.id,
      ColumnNode([
        LayoutChild.flex(
          RowNode([for (final id in ids) LayoutChild.flex(KeySlot(id), 1)]),
          1,
        ),
        ...root.children,
      ]),
      pinnedRoot: layout.pinnedRoot,
      floatingSensors: layout.floatingSensors,
      physicalKeys: layout.physicalKeys,
    );
    final newLayer = layer
        .copyWith(
          bindings: {
            for (var index = 0; index < ids.length; index++)
              ids[index]: _numberRow[index],
            ...layer.bindings,
          },
        )
        .withRowsLayout(newLayout);
    return keymap.copyWith(
      layers: [
        newLayer,
        for (final candidate in keymap.layers)
          if (candidate.name != newLayer.name) candidate,
      ],
    );
  }

  /// Whether [layer]'s first row is already a row of digit keys.
  static bool _hasNumberRow(KeyboardLayer layer, ColumnNode root) {
    if (root.children.isEmpty) return false;
    final first = root.children.first.node;
    if (first is! RowNode) return false;
    var digits = 0;
    for (final child in first.children) {
      final node = child.node;
      if (node is! KeySlot) continue;
      final action = layer.bindings[node.id]?.action;
      if (action is CharacterAction && _digit.hasMatch(action.character)) {
        digits++;
      }
    }
    return digits >= 10;
  }

  static KeyBinding _lessThan(KeyBinding key) {
    return key.copyWith(
      shiftedLabel: '<',
      shiftedAction: const KeyboardAction.character('<'),
      alternates: const [
        KeyAlternate(action: KeyboardAction.character('<'), label: '<'),
        KeyAlternate(action: KeyboardAction.character('!'), label: '!'),
        KeyAlternate(action: KeyboardAction.character('?'), label: '?'),
      ],
    );
  }

  static KeyBinding _greaterThan(KeyBinding key) {
    return key.copyWith(
      shiftedLabel: '>',
      shiftedAction: const KeyboardAction.character('>'),
      alternates: const [
        KeyAlternate(action: KeyboardAction.character('>'), label: '>'),
        KeyAlternate(action: KeyboardAction.character('…'), label: '…'),
        KeyAlternate(action: KeyboardAction.character('!'), label: '!'),
        KeyAlternate(action: KeyboardAction.character('?'), label: '?'),
      ],
    );
  }

  static const List<KeyBinding> _numberRow = [
    KeyBinding(
      action: KeyboardAction.character('1'),
      label: '1',
      shiftedLabel: '!',
      shiftedAction: KeyboardAction.character('!'),
      alternates: [
        KeyAlternate(action: KeyboardAction.character('!'), label: '!'),
      ],
    ),
    KeyBinding(
      action: KeyboardAction.character('2'),
      label: '2',
      shiftedLabel: '@',
      shiftedAction: KeyboardAction.character('@'),
      alternates: [
        KeyAlternate(action: KeyboardAction.character('@'), label: '@'),
      ],
    ),
    KeyBinding(
      action: KeyboardAction.character('3'),
      label: '3',
      shiftedLabel: '#',
      shiftedAction: KeyboardAction.character('#'),
      alternates: [
        KeyAlternate(action: KeyboardAction.character('#'), label: '#'),
      ],
    ),
    KeyBinding(
      action: KeyboardAction.character('4'),
      label: '4',
      shiftedLabel: '\$',
      shiftedAction: KeyboardAction.character('\$'),
      alternates: [
        KeyAlternate(action: KeyboardAction.character('\$'), label: '\$'),
      ],
    ),
    KeyBinding(
      action: KeyboardAction.character('5'),
      label: '5',
      shiftedLabel: '%',
      shiftedAction: KeyboardAction.character('%'),
      alternates: [
        KeyAlternate(action: KeyboardAction.character('%'), label: '%'),
      ],
    ),
    KeyBinding(
      action: KeyboardAction.character('6'),
      label: '6',
      shiftedLabel: '^',
      shiftedAction: KeyboardAction.character('^'),
      alternates: [
        KeyAlternate(action: KeyboardAction.character('^'), label: '^'),
      ],
    ),
    KeyBinding(
      action: KeyboardAction.character('7'),
      label: '7',
      shiftedLabel: '&',
      shiftedAction: KeyboardAction.character('&'),
      alternates: [
        KeyAlternate(action: KeyboardAction.character('&'), label: '&'),
      ],
    ),
    KeyBinding(
      action: KeyboardAction.character('8'),
      label: '8',
      shiftedLabel: '*',
      shiftedAction: KeyboardAction.character('*'),
      alternates: [
        KeyAlternate(action: KeyboardAction.character('*'), label: '*'),
      ],
    ),
    KeyBinding(
      action: KeyboardAction.character('9'),
      label: '9',
      shiftedLabel: '(',
      shiftedAction: KeyboardAction.character('('),
      alternates: [
        KeyAlternate(action: KeyboardAction.character('('), label: '('),
      ],
    ),
    KeyBinding(
      action: KeyboardAction.character('0'),
      label: '0',
      shiftedLabel: ')',
      shiftedAction: KeyboardAction.character(')'),
      alternates: [
        KeyAlternate(action: KeyboardAction.character(')'), label: ')'),
      ],
    ),
  ];
}
