import 'package:flutter/widgets.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/symbols.dart';

void main() {
  // The glyphs are spelled out in the library. This is what they have to be.
  final glyphs = {
    KeyboardIcons.fontDownload: (
      Symbols.font_download_rounded,
      Symbols.font_download,
      Symbols.font_download_sharp,
    ),
    KeyboardIcons.palette: (
      Symbols.palette_rounded,
      Symbols.palette,
      Symbols.palette_sharp,
    ),
    KeyboardIcons.pictureInPictureAlt: (
      Symbols.picture_in_picture_alt_rounded,
      Symbols.picture_in_picture_alt,
      Symbols.picture_in_picture_alt_sharp,
    ),
    KeyboardIcons.cropFree: (
      Symbols.crop_free_rounded,
      Symbols.crop_free,
      Symbols.crop_free_sharp,
    ),
    KeyboardIcons.stayCurrentPortrait: (
      Symbols.stay_current_portrait_rounded,
      Symbols.stay_current_portrait,
      Symbols.stay_current_portrait_sharp,
    ),
    KeyboardIcons.gridView: (
      Symbols.grid_view_rounded,
      Symbols.grid_view,
      Symbols.grid_view_sharp,
    ),
    KeyboardIcons.apps: (
      Symbols.apps_rounded,
      Symbols.apps,
      Symbols.apps_sharp,
    ),
    KeyboardIcons.favorite: (
      Symbols.favorite_rounded,
      Symbols.favorite,
      Symbols.favorite_sharp,
    ),
    KeyboardIcons.toggleOff: (
      Symbols.toggle_off_rounded,
      Symbols.toggle_off,
      Symbols.toggle_off_sharp,
    ),
    KeyboardIcons.toggleOn: (
      Symbols.toggle_on_rounded,
      Symbols.toggle_on,
      Symbols.toggle_on_sharp,
    ),
    KeyboardIcons.add: (Symbols.add_rounded, Symbols.add, Symbols.add_sharp),
    KeyboardIcons.delete: (
      Symbols.delete_rounded,
      Symbols.delete,
      Symbols.delete_sharp,
    ),
    KeyboardIcons.edit: (
      Symbols.edit_rounded,
      Symbols.edit,
      Symbols.edit_sharp,
    ),
    KeyboardIcons.pushPin: (
      Symbols.push_pin_rounded,
      Symbols.push_pin,
      Symbols.push_pin_sharp,
    ),
    KeyboardIcons.assignment: (
      Symbols.assignment_rounded,
      Symbols.assignment,
      Symbols.assignment_sharp,
    ),
    KeyboardIcons.contentPaste: (
      Symbols.content_paste_rounded,
      Symbols.content_paste,
      Symbols.content_paste_sharp,
    ),
    KeyboardIcons.contentCopy: (
      Symbols.content_copy_rounded,
      Symbols.content_copy,
      Symbols.content_copy_sharp,
    ),
    KeyboardIcons.contentCut: (
      Symbols.content_cut_rounded,
      Symbols.content_cut,
      Symbols.content_cut_sharp,
    ),
    KeyboardIcons.dominoMask: (
      Symbols.domino_mask_rounded,
      Symbols.domino_mask,
      Symbols.domino_mask_sharp,
    ),
    KeyboardIcons.masks: (
      Symbols.masks_rounded,
      Symbols.masks,
      Symbols.masks_sharp,
    ),
    KeyboardIcons.sentimentSatisfied: (
      Symbols.sentiment_satisfied_rounded,
      Symbols.sentiment_satisfied,
      Symbols.sentiment_satisfied_sharp,
    ),
    KeyboardIcons.emojiFlags: (
      Symbols.emoji_flags_rounded,
      Symbols.emoji_flags,
      Symbols.emoji_flags_sharp,
    ),
    KeyboardIcons.emojiSymbols: (
      Symbols.emoji_symbols_rounded,
      Symbols.emoji_symbols,
      Symbols.emoji_symbols_sharp,
    ),
    KeyboardIcons.emojiObjects: (
      Symbols.emoji_objects_rounded,
      Symbols.emoji_objects,
      Symbols.emoji_objects_sharp,
    ),
    KeyboardIcons.emojiEvents: (
      Symbols.emoji_events_rounded,
      Symbols.emoji_events,
      Symbols.emoji_events_sharp,
    ),
    KeyboardIcons.emojiTransportation: (
      Symbols.emoji_transportation_rounded,
      Symbols.emoji_transportation,
      Symbols.emoji_transportation_sharp,
    ),
    KeyboardIcons.emojiFoodBeverage: (
      Symbols.emoji_food_beverage_rounded,
      Symbols.emoji_food_beverage,
      Symbols.emoji_food_beverage_sharp,
    ),
    KeyboardIcons.emojiNature: (
      Symbols.emoji_nature_rounded,
      Symbols.emoji_nature,
      Symbols.emoji_nature_sharp,
    ),
    KeyboardIcons.emojiPeople: (
      Symbols.emoji_people_rounded,
      Symbols.emoji_people,
      Symbols.emoji_people_sharp,
    ),
    KeyboardIcons.emojiEmotions: (
      Symbols.emoji_emotions_rounded,
      Symbols.emoji_emotions,
      Symbols.emoji_emotions_sharp,
    ),
    KeyboardIcons.schedule: (
      Symbols.schedule_rounded,
      Symbols.schedule,
      Symbols.schedule_sharp,
    ),
    KeyboardIcons.close: (
      Symbols.close_rounded,
      Symbols.close,
      Symbols.close_sharp,
    ),
    KeyboardIcons.arrowBack: (
      Symbols.arrow_back_rounded,
      Symbols.arrow_back,
      Symbols.arrow_back_sharp,
    ),
    KeyboardIcons.spaceBar: (
      Symbols.space_bar_rounded,
      Symbols.space_bar,
      Symbols.space_bar_sharp,
    ),
    KeyboardIcons.arrowUp: (
      Symbols.arrow_upward_rounded,
      Symbols.arrow_upward,
      Symbols.arrow_upward_sharp,
    ),
    KeyboardIcons.calculator: (
      Symbols.calculate_rounded,
      Symbols.calculate,
      Symbols.calculate_sharp,
    ),
    KeyboardIcons.mic: (Symbols.mic_rounded, Symbols.mic, Symbols.mic_sharp),
    KeyboardIcons.redo: (
      Symbols.redo_rounded,
      Symbols.redo,
      Symbols.redo_sharp,
    ),
    KeyboardIcons.undo: (
      Symbols.undo_rounded,
      Symbols.undo,
      Symbols.undo_sharp,
    ),
    KeyboardIcons.textFields: (
      Symbols.text_fields_rounded,
      Symbols.text_fields,
      Symbols.text_fields_sharp,
    ),
    KeyboardIcons.lastPage: (
      Symbols.last_page_rounded,
      Symbols.last_page,
      Symbols.last_page_sharp,
    ),
    KeyboardIcons.firstPage: (
      Symbols.first_page_rounded,
      Symbols.first_page,
      Symbols.first_page_sharp,
    ),
    KeyboardIcons.chevronUp: (
      Symbols.keyboard_arrow_up_rounded,
      Symbols.keyboard_arrow_up,
      Symbols.keyboard_arrow_up_sharp,
    ),
    KeyboardIcons.chevronRight: (
      Symbols.chevron_right_rounded,
      Symbols.chevron_right,
      Symbols.chevron_right_sharp,
    ),
    KeyboardIcons.chevronLeft: (
      Symbols.chevron_left_rounded,
      Symbols.chevron_left,
      Symbols.chevron_left_sharp,
    ),
    KeyboardIcons.language: (
      Symbols.language_rounded,
      Symbols.language,
      Symbols.language_sharp,
    ),
    KeyboardIcons.hideKeyboard: (
      Symbols.keyboard_hide_rounded,
      Symbols.keyboard_hide,
      Symbols.keyboard_hide_sharp,
    ),
    KeyboardIcons.arrowDown: (
      Symbols.keyboard_arrow_down_rounded,
      Symbols.keyboard_arrow_down,
      Symbols.keyboard_arrow_down_sharp,
    ),
    KeyboardIcons.swapHoriz: (
      Symbols.swap_horiz_rounded,
      Symbols.swap_horiz,
      Symbols.swap_horiz_sharp,
    ),
    KeyboardIcons.dragHandle: (
      Symbols.drag_handle_rounded,
      Symbols.drag_handle,
      Symbols.drag_handle_sharp,
    ),
    KeyboardIcons.go: (
      Symbols.arrow_forward_rounded,
      Symbols.arrow_forward,
      Symbols.arrow_forward_sharp,
    ),
    KeyboardIcons.done: (
      Symbols.done_rounded,
      Symbols.done,
      Symbols.done_sharp,
    ),
    KeyboardIcons.send: (
      Symbols.send_rounded,
      Symbols.send,
      Symbols.send_sharp,
    ),
    KeyboardIcons.search: (
      Symbols.search_rounded,
      Symbols.search,
      Symbols.search_sharp,
    ),
    KeyboardIcons.enter: (
      Symbols.keyboard_return_rounded,
      Symbols.keyboard_return,
      Symbols.keyboard_return_sharp,
    ),
    KeyboardIcons.backspace: (
      Symbols.backspace_rounded,
      Symbols.backspace,
      Symbols.backspace_sharp,
    ),
  };

  test('every glyph is the Material Symbol it is named after', () {
    for (final MapEntry(key: glyph, value: (rounded, _, _)) in glyphs.entries) {
      expect(glyph, rounded);
    }
    expect(KeyboardIcons.next, KeyboardIcons.go);
    expect(KeyboardIcons.chevronDown, KeyboardIcons.arrowDown);
    expect(KeyboardIcons.privateMode, KeyboardIcons.dominoMask);
  });

  test('every glyph has the other styles, and finds its way back', () {
    for (final MapEntry(key: glyph, value: (_, outlined, sharp))
        in glyphs.entries) {
      expect(KeyboardIcons.inStyle(glyph, KeyboardIconStyle.rounded), glyph);
      expect(
        KeyboardIcons.inStyle(glyph, KeyboardIconStyle.outlined),
        outlined,
      );
      expect(KeyboardIcons.inStyle(glyph, KeyboardIconStyle.sharp), sharp);
      expect(KeyboardIcons.inStyle(sharp, KeyboardIconStyle.rounded), glyph);
    }
  });

  test('a glyph of another icon font keeps its own font', () {
    const own = IconData(0xe14a, fontFamily: 'MyIcons');
    expect(KeyboardIcons.backspace.codePoint, own.codePoint);
    expect(KeyboardIcons.inStyle(own, KeyboardIconStyle.outlined), own);
  });

  test('a Material Symbol this class does not name is returned as it is', () {
    expect(
      KeyboardIcons.inStyle(
        Symbols.keyboard_tab_rounded,
        KeyboardIconStyle.outlined,
      ),
      Symbols.keyboard_tab_rounded,
    );
  });
}
