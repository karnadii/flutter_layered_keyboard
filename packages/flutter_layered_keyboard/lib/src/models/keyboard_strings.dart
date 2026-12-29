import 'package:flutter/foundation.dart';

import 'keyboard_action.dart';

/// The keyboard's own words — panel titles, button labels and spoken
/// labels — in one language.
///
/// Every field defaults to its English word, so a host overrides only
/// the words it wants to change. A key whose word is still the English one
/// keeps its [KeyboardAction.defaultSemanticLabel]. A companion language package carries
/// full sets (see `flutter_layered_keyboard_languages`); widgets read the
/// set the host passes through `LayeredKeyboard.strings`, falling back to
/// [KeyboardStrings.english].
@immutable
final class KeyboardStrings {
  /// Creates keyboard strings; every word defaults to English.
  const KeyboardStrings({
    this.search = 'Search',
    this.searchEmoji = 'Search emoji',
    this.clearSearch = 'Clear search',
    this.clipboard = 'Clipboard',
    this.editClipboard = 'Edit clipboard',
    this.closeClipboardPanel = 'Close clipboard panel',
    this.addToClipboard = 'Add to clipboard',
    this.addFromClipboard = 'Add from clipboard',
    this.add = 'Add',
    this.cancel = 'Cancel',
    this.save = 'Save',
    this.saveClipboardEntry = 'Save clipboard entry',
    this.turnOn = 'Turn on',
    this.turnOnClipboard = 'Turn on clipboard',
    this.turnClipboardOn = 'Turn clipboard on',
    this.turnClipboardOff = 'Turn clipboard off',
    this.deleteSelectedItems = 'Delete selected items',
    this.pinSelectedItems = 'Pin selected items',
    this.unpinSelectedItems = 'Unpin selected items',
    this.pin = 'Pin',
    this.unpin = 'Unpin',
    this.delete = 'Delete',
    this.pinned = 'Pinned',
    this.recent = 'Recent',
    this.selectItems = 'Select items',
    this.selected = 'selected',
    this.tested = 'tested',
    this.warning = 'warning',
    this.muted = 'muted',
    this.closeSelection = 'Close selection',
    this.privateCopiesNotKept = 'Private mode is on: copies are not kept here',
    this.clipboardKeepsForHour =
        'Keeps what you copy with this keyboard for an hour',
    this.noCopiedTextYet = 'No copied text yet',
    this.panel = 'Panel',
    this.field = 'Field',
    this.emoji = 'Emoji',
    this.emoticons = 'Emoticons',
    this.returnToLetters = 'Return to letters',
    this.backspace = 'Backspace',
    this.menu = 'Menu',
    this.textEditing = 'Text editing',
    this.privateMode = 'Private mode',
    this.undo = 'Undo',
    this.redo = 'Redo',
    this.oneHanded = 'One-handed',
    this.resize = 'Resize',
    this.floating = 'Floating',
    this.appearance = 'Appearance',
    this.closeMenu = 'Close menu',
    this.page = 'Page',
    this.themes = 'Themes',
    this.icons = 'Icons',
    this.fonts = 'Fonts',
    this.closeAppearance = 'Close appearance',
    this.languages = 'Languages',
    this.followSystem = 'Follow system',
    this.back = 'Back',
    this.moveCursorLeft = 'Move cursor left',
    this.moveCursorRight = 'Move cursor right',
    this.moveCursorUp = 'Move cursor up',
    this.moveCursorDown = 'Move cursor down',
    this.select = 'Select',
    this.selectGroup = 'Select group',
    this.selectAll = 'Select all',
    this.copy = 'Copy',
    this.paste = 'Paste',
    this.moveToStartOfLine = 'Move to start of line',
    this.moveToEndOfLine = 'Move to end of line',
    this.deletePreviousWord = 'Delete previous word',
    this.useDeviceKeyboard = 'Use device keyboard',
    this.hideKeyboard = 'Hide keyboard',
    this.capsLockOn = 'Caps Lock on',
    this.capsLockOff = 'Caps Lock off',
    this.layer = '{name} layer',
    this.panelOpened = '{name} panel opened',
    this.panelClosed = '{name} panel closed',
    this.space = 'Space',
    this.shift = 'Shift',
    this.capsLock = 'Caps Lock',
    this.enter = 'Enter',
    this.send = 'Send',
    this.done = 'Done',
    this.go = 'Go',
    this.next = 'Next',
    this.previous = 'Previous',
    this.continueAction = 'Continue',
    this.join = 'Join',
    this.route = 'Route',
    this.emergencyCall = 'Emergency call',
    this.cut = 'Cut',
    this.switchToLayer = 'Switch to {name} layer',
    this.openPanel = 'Open {name} panel',
    this.closePanel = 'Close panel',
    this.dismissAlternates = 'Dismiss alternates',
  });

  /// The English strings, every keyboard's fallback.
  static const KeyboardStrings english = KeyboardStrings();

  /// Every word in this set, keyed by its Dart field name.
  ///
  /// Tooling that checks, exports or merges a translation can walk the set
  /// without naming each field.
  Map<String, String> toMap() => {
    'search': search,
    'searchEmoji': searchEmoji,
    'clearSearch': clearSearch,
    'clipboard': clipboard,
    'editClipboard': editClipboard,
    'closeClipboardPanel': closeClipboardPanel,
    'addToClipboard': addToClipboard,
    'addFromClipboard': addFromClipboard,
    'add': add,
    'cancel': cancel,
    'save': save,
    'saveClipboardEntry': saveClipboardEntry,
    'turnOn': turnOn,
    'turnOnClipboard': turnOnClipboard,
    'turnClipboardOn': turnClipboardOn,
    'turnClipboardOff': turnClipboardOff,
    'deleteSelectedItems': deleteSelectedItems,
    'pinSelectedItems': pinSelectedItems,
    'unpinSelectedItems': unpinSelectedItems,
    'pin': pin,
    'unpin': unpin,
    'delete': delete,
    'pinned': pinned,
    'recent': recent,
    'selectItems': selectItems,
    'selected': selected,
    'tested': tested,
    'warning': warning,
    'muted': muted,
    'closeSelection': closeSelection,
    'privateCopiesNotKept': privateCopiesNotKept,
    'clipboardKeepsForHour': clipboardKeepsForHour,
    'noCopiedTextYet': noCopiedTextYet,
    'panel': panel,
    'field': field,
    'emoji': emoji,
    'emoticons': emoticons,
    'returnToLetters': returnToLetters,
    'backspace': backspace,
    'menu': menu,
    'textEditing': textEditing,
    'privateMode': privateMode,
    'undo': undo,
    'redo': redo,
    'oneHanded': oneHanded,
    'resize': resize,
    'floating': floating,
    'appearance': appearance,
    'closeMenu': closeMenu,
    'page': page,
    'themes': themes,
    'icons': icons,
    'fonts': fonts,
    'closeAppearance': closeAppearance,
    'languages': languages,
    'followSystem': followSystem,
    'back': back,
    'moveCursorLeft': moveCursorLeft,
    'moveCursorRight': moveCursorRight,
    'moveCursorUp': moveCursorUp,
    'moveCursorDown': moveCursorDown,
    'select': select,
    'selectGroup': selectGroup,
    'selectAll': selectAll,
    'copy': copy,
    'paste': paste,
    'moveToStartOfLine': moveToStartOfLine,
    'moveToEndOfLine': moveToEndOfLine,
    'deletePreviousWord': deletePreviousWord,
    'useDeviceKeyboard': useDeviceKeyboard,
    'hideKeyboard': hideKeyboard,
    'capsLockOn': capsLockOn,
    'capsLockOff': capsLockOff,
    'layer': layer,
    'panelOpened': panelOpened,
    'panelClosed': panelClosed,
    'space': space,
    'shift': shift,
    'capsLock': capsLock,
    'enter': enter,
    'send': send,
    'done': done,
    'go': go,
    'next': next,
    'previous': previous,
    'continueAction': continueAction,
    'join': join,
    'route': route,
    'emergencyCall': emergencyCall,
    'cut': cut,
    'switchToLayer': switchToLayer,
    'openPanel': openPanel,
    'closePanel': closePanel,
    'dismissAlternates': dismissAlternates,
  };

  /// Hint of the emoji search field.
  final String search;

  /// Title of the emoji search panel, and label of its opening pill.
  final String searchEmoji;

  /// Clear search.
  final String clearSearch;

  /// Clipboard.
  final String clipboard;

  /// Edit clipboard.
  final String editClipboard;

  /// Close clipboard panel.
  final String closeClipboardPanel;

  /// Add to clipboard.
  final String addToClipboard;

  /// Add from clipboard.
  final String addFromClipboard;

  /// Add.
  final String add;

  /// Cancel.
  final String cancel;

  /// Save.
  final String save;

  /// Save clipboard entry.
  final String saveClipboardEntry;

  /// Turn on.
  final String turnOn;

  /// Turn on clipboard.
  final String turnOnClipboard;

  /// Turn clipboard on.
  final String turnClipboardOn;

  /// Turn clipboard off.
  final String turnClipboardOff;

  /// Delete selected items.
  final String deleteSelectedItems;

  /// Pin selected items.
  final String pinSelectedItems;

  /// Unpin selected items.
  final String unpinSelectedItems;

  /// Pin.
  final String pin;

  /// Unpin.
  final String unpin;

  /// Delete.
  final String delete;

  /// Pinned.
  final String pinned;

  /// Recent.
  final String recent;

  /// Select items.
  final String selectItems;

  /// selected.
  final String selected;

  /// tested.
  final String tested;

  /// warning.
  final String warning;

  /// muted.
  final String muted;

  /// Close selection.
  final String closeSelection;

  /// Private mode is on: copies are not kept here.
  final String privateCopiesNotKept;

  /// Keeps what you copy with this keyboard for an hour.
  final String clipboardKeepsForHour;

  /// No copied text yet.
  final String noCopiedTextYet;

  /// Panel.
  final String panel;

  /// Field.
  final String field;

  /// Emoji.
  final String emoji;

  /// Emoticons.
  final String emoticons;

  /// Return to letters.
  final String returnToLetters;

  /// Backspace.
  final String backspace;

  /// Menu.
  final String menu;

  /// Text editing.
  final String textEditing;

  /// Private mode.
  final String privateMode;

  /// Undo.
  final String undo;

  /// Redo.
  final String redo;

  /// One-handed.
  final String oneHanded;

  /// Resize.
  final String resize;

  /// Floating.
  final String floating;

  /// Appearance.
  final String appearance;

  /// Close menu.
  final String closeMenu;

  /// Page.
  final String page;

  /// Themes.
  final String themes;

  /// Icons.
  final String icons;

  /// Fonts.
  final String fonts;

  /// Close appearance.
  final String closeAppearance;

  /// Languages.
  final String languages;

  /// Follow system, as in following the device's language.
  final String followSystem;

  /// Back.
  final String back;

  /// Move cursor left.
  final String moveCursorLeft;

  /// Move cursor right.
  final String moveCursorRight;

  /// Move cursor up.
  final String moveCursorUp;

  /// Move cursor down.
  final String moveCursorDown;

  /// Select.
  final String select;

  /// Select group.
  final String selectGroup;

  /// Select all.
  final String selectAll;

  /// Copy.
  final String copy;

  /// Paste.
  final String paste;

  /// Move to start of line.
  final String moveToStartOfLine;

  /// Move to end of line.
  final String moveToEndOfLine;

  /// Delete previous word.
  final String deletePreviousWord;

  /// Use device keyboard.
  final String useDeviceKeyboard;

  /// Hide keyboard.
  final String hideKeyboard;

  /// Spoken when Caps Lock turns on.
  final String capsLockOn;

  /// Spoken when Caps Lock turns off.
  final String capsLockOff;

  /// Spoken when a layer is shown, with its name at `{name}`.
  ///
  /// A text without `{name}` is said after the name.
  final String layer;

  /// Spoken when a panel opens, with its name at `{name}`.
  ///
  /// A text without `{name}` is said after the name.
  final String panelOpened;

  /// Spoken when a panel closes, with its name at `{name}`.
  ///
  /// A text without `{name}` is said after the name.
  final String panelClosed;

  /// Spoken name of the space bar.
  final String space;

  /// Spoken name of the Shift key.
  final String shift;

  /// Spoken name of the Caps Lock key.
  final String capsLock;

  /// Spoken name of an Enter key that starts a new line.
  final String enter;

  /// Spoken name of an Enter key that sends.
  final String send;

  /// Spoken name of an Enter key that ends the typing.
  final String done;

  /// Spoken name of an Enter key that opens what was typed.
  final String go;

  /// Spoken name of an Enter key that goes to the next field.
  final String next;

  /// Spoken name of an Enter key that goes to the previous field.
  final String previous;

  /// Shown and spoken on an Enter key that continues.
  final String continueAction;

  /// Shown and spoken on an Enter key that joins, such as a network.
  final String join;

  /// Shown and spoken on an Enter key that finds a route.
  final String route;

  /// Shown and spoken on an Enter key that makes an emergency call.
  final String emergencyCall;

  /// Cut.
  final String cut;

  /// Spoken name of a key that shows another layer, with the layer's name at
  /// `{name}`.
  final String switchToLayer;

  /// Spoken name of a key that opens a panel, with the panel's name at
  /// `{name}`.
  final String openPanel;

  /// Spoken name of a key that closes a panel.
  final String closePanel;

  /// Spoken name of the space around a key's alternates, which closes them.
  final String dismissAlternates;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is KeyboardStrings &&
          other.search == search &&
          other.searchEmoji == searchEmoji &&
          other.clearSearch == clearSearch &&
          other.clipboard == clipboard &&
          other.editClipboard == editClipboard &&
          other.closeClipboardPanel == closeClipboardPanel &&
          other.addToClipboard == addToClipboard &&
          other.addFromClipboard == addFromClipboard &&
          other.add == add &&
          other.cancel == cancel &&
          other.save == save &&
          other.saveClipboardEntry == saveClipboardEntry &&
          other.turnOn == turnOn &&
          other.turnOnClipboard == turnOnClipboard &&
          other.turnClipboardOn == turnClipboardOn &&
          other.turnClipboardOff == turnClipboardOff &&
          other.deleteSelectedItems == deleteSelectedItems &&
          other.pinSelectedItems == pinSelectedItems &&
          other.unpinSelectedItems == unpinSelectedItems &&
          other.pin == pin &&
          other.unpin == unpin &&
          other.delete == delete &&
          other.pinned == pinned &&
          other.recent == recent &&
          other.selectItems == selectItems &&
          other.selected == selected &&
          other.tested == tested &&
          other.warning == warning &&
          other.muted == muted &&
          other.closeSelection == closeSelection &&
          other.privateCopiesNotKept == privateCopiesNotKept &&
          other.clipboardKeepsForHour == clipboardKeepsForHour &&
          other.noCopiedTextYet == noCopiedTextYet &&
          other.panel == panel &&
          other.field == field &&
          other.emoji == emoji &&
          other.emoticons == emoticons &&
          other.returnToLetters == returnToLetters &&
          other.backspace == backspace &&
          other.menu == menu &&
          other.textEditing == textEditing &&
          other.privateMode == privateMode &&
          other.undo == undo &&
          other.redo == redo &&
          other.oneHanded == oneHanded &&
          other.resize == resize &&
          other.floating == floating &&
          other.appearance == appearance &&
          other.closeMenu == closeMenu &&
          other.page == page &&
          other.themes == themes &&
          other.icons == icons &&
          other.fonts == fonts &&
          other.closeAppearance == closeAppearance &&
          other.languages == languages &&
          other.followSystem == followSystem &&
          other.back == back &&
          other.moveCursorLeft == moveCursorLeft &&
          other.moveCursorRight == moveCursorRight &&
          other.moveCursorUp == moveCursorUp &&
          other.moveCursorDown == moveCursorDown &&
          other.select == select &&
          other.selectGroup == selectGroup &&
          other.selectAll == selectAll &&
          other.copy == copy &&
          other.paste == paste &&
          other.moveToStartOfLine == moveToStartOfLine &&
          other.moveToEndOfLine == moveToEndOfLine &&
          other.deletePreviousWord == deletePreviousWord &&
          other.useDeviceKeyboard == useDeviceKeyboard &&
          other.hideKeyboard == hideKeyboard &&
          other.capsLockOn == capsLockOn &&
          other.capsLockOff == capsLockOff &&
          other.layer == layer &&
          other.panelOpened == panelOpened &&
          other.panelClosed == panelClosed &&
          other.space == space &&
          other.shift == shift &&
          other.capsLock == capsLock &&
          other.enter == enter &&
          other.send == send &&
          other.done == done &&
          other.go == go &&
          other.next == next &&
          other.previous == previous &&
          other.continueAction == continueAction &&
          other.join == join &&
          other.route == route &&
          other.emergencyCall == emergencyCall &&
          other.cut == cut &&
          other.switchToLayer == switchToLayer &&
          other.openPanel == openPanel &&
          other.closePanel == closePanel &&
          other.dismissAlternates == dismissAlternates;

  @override
  int get hashCode => Object.hashAll([
    search,
    searchEmoji,
    clearSearch,
    clipboard,
    editClipboard,
    closeClipboardPanel,
    addToClipboard,
    addFromClipboard,
    add,
    cancel,
    save,
    saveClipboardEntry,
    turnOn,
    turnOnClipboard,
    turnClipboardOn,
    turnClipboardOff,
    deleteSelectedItems,
    pinSelectedItems,
    unpinSelectedItems,
    pin,
    unpin,
    delete,
    pinned,
    recent,
    selectItems,
    selected,
    tested,
    warning,
    muted,
    closeSelection,
    privateCopiesNotKept,
    clipboardKeepsForHour,
    noCopiedTextYet,
    panel,
    field,
    emoji,
    emoticons,
    returnToLetters,
    backspace,
    menu,
    textEditing,
    privateMode,
    undo,
    redo,
    oneHanded,
    resize,
    floating,
    appearance,
    closeMenu,
    page,
    themes,
    icons,
    fonts,
    closeAppearance,
    languages,
    followSystem,
    back,
    moveCursorLeft,
    moveCursorRight,
    moveCursorUp,
    moveCursorDown,
    select,
    selectGroup,
    selectAll,
    copy,
    paste,
    moveToStartOfLine,
    moveToEndOfLine,
    deletePreviousWord,
    useDeviceKeyboard,
    hideKeyboard,
    capsLockOn,
    capsLockOff,
    layer,
    panelOpened,
    panelClosed,
    space,
    shift,
    capsLock,
    enter,
    send,
    done,
    go,
    next,
    previous,
    continueAction,
    join,
    route,
    emergencyCall,
    cut,
    switchToLayer,
    openPanel,
    closePanel,
    dismissAlternates,
  ]);
}
