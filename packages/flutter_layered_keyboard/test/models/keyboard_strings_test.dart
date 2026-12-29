import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('KeyboardStrings.toMap', () {
    test('covers every field of the English set', () {
      final map = KeyboardStrings.english.toMap();

      // One entry per constructor field; update both when a word is added.
      expect(map, hasLength(94));
      for (final entry in map.entries) {
        expect(entry.value, isNotEmpty, reason: entry.key);
      }
    });

    test('keys are the field names and values the words', () {
      const strings = KeyboardStrings(search: 'Cari', backspace: 'Hapus');

      final map = strings.toMap();

      expect(map['search'], 'Cari');
      expect(map['backspace'], 'Hapus');
      expect(map['emoji'], KeyboardStrings.english.emoji);
    });
  });

  test('maps each field to its own value', () {
    const strings = KeyboardStrings(
      search: '<search>',
      searchEmoji: '<searchEmoji>',
      clearSearch: '<clearSearch>',
      clipboard: '<clipboard>',
      editClipboard: '<editClipboard>',
      closeClipboardPanel: '<closeClipboardPanel>',
      addToClipboard: '<addToClipboard>',
      addFromClipboard: '<addFromClipboard>',
      add: '<add>',
      cancel: '<cancel>',
      save: '<save>',
      saveClipboardEntry: '<saveClipboardEntry>',
      turnOn: '<turnOn>',
      turnOnClipboard: '<turnOnClipboard>',
      turnClipboardOn: '<turnClipboardOn>',
      turnClipboardOff: '<turnClipboardOff>',
      deleteSelectedItems: '<deleteSelectedItems>',
      pinSelectedItems: '<pinSelectedItems>',
      unpinSelectedItems: '<unpinSelectedItems>',
      pin: '<pin>',
      unpin: '<unpin>',
      delete: '<delete>',
      pinned: '<pinned>',
      recent: '<recent>',
      selectItems: '<selectItems>',
      selected: '<selected>',
      tested: '<tested>',
      warning: '<warning>',
      muted: '<muted>',
      closeSelection: '<closeSelection>',
      privateCopiesNotKept: '<privateCopiesNotKept>',
      clipboardKeepsForHour: '<clipboardKeepsForHour>',
      noCopiedTextYet: '<noCopiedTextYet>',
      panel: '<panel>',
      field: '<field>',
      emoji: '<emoji>',
      emoticons: '<emoticons>',
      returnToLetters: '<returnToLetters>',
      backspace: '<backspace>',
      menu: '<menu>',
      textEditing: '<textEditing>',
      privateMode: '<privateMode>',
      undo: '<undo>',
      redo: '<redo>',
      oneHanded: '<oneHanded>',
      resize: '<resize>',
      floating: '<floating>',
      appearance: '<appearance>',
      closeMenu: '<closeMenu>',
      page: '<page>',
      themes: '<themes>',
      icons: '<icons>',
      fonts: '<fonts>',
      closeAppearance: '<closeAppearance>',
      languages: '<languages>',
      followSystem: '<followSystem>',
      back: '<back>',
      moveCursorLeft: '<moveCursorLeft>',
      moveCursorRight: '<moveCursorRight>',
      moveCursorUp: '<moveCursorUp>',
      moveCursorDown: '<moveCursorDown>',
      select: '<select>',
      selectGroup: '<selectGroup>',
      selectAll: '<selectAll>',
      copy: '<copy>',
      paste: '<paste>',
      moveToStartOfLine: '<moveToStartOfLine>',
      moveToEndOfLine: '<moveToEndOfLine>',
      deletePreviousWord: '<deletePreviousWord>',
      useDeviceKeyboard: '<useDeviceKeyboard>',
      hideKeyboard: '<hideKeyboard>',
      capsLockOn: '<capsLockOn>',
      capsLockOff: '<capsLockOff>',
      layer: '<layer>',
      panelOpened: '<panelOpened>',
      panelClosed: '<panelClosed>',
      space: '<space>',
      shift: '<shift>',
      capsLock: '<capsLock>',
      enter: '<enter>',
      send: '<send>',
      done: '<done>',
      go: '<go>',
      next: '<next>',
      previous: '<previous>',
      continueAction: '<continueAction>',
      join: '<join>',
      route: '<route>',
      emergencyCall: '<emergencyCall>',
      cut: '<cut>',
      switchToLayer: '<switchToLayer>',
      openPanel: '<openPanel>',
      closePanel: '<closePanel>',
      dismissAlternates: '<dismissAlternates>',
    );

    final map = strings.toMap();
    expect(map.keys.toSet(), KeyboardStrings.english.toMap().keys.toSet());
    for (final entry in map.entries) {
      expect(entry.value, '<${entry.key}>', reason: entry.key);
    }
  });
}
