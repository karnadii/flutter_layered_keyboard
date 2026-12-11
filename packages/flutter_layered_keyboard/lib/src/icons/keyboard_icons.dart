import 'package:flutter/widgets.dart';
import 'package:material_symbols_icons/symbols.dart';

/// Maps a key's icon to the glyph to draw for it.
///
/// A keymap's keys carry the icons their author chose — the rounded
/// Material Symbols glyphs of [KeyboardIcons] in the built-in
/// keymaps. An icon pack whose glyphs differ per key (another font,
/// another codepoint for the same job) cannot be expressed by
/// swapping font families alone, so the keyboard asks this resolver
/// for every key icon it draws, the Enter key's action icons
/// included, and draws what it returns. Return [icon] unchanged for
/// glyphs the pack does not remap.
///
/// ```dart
/// iconResolver: (icon) => icon.codePoint == KeyboardIcons.backspace.codePoint
///     ? const IconData(0xe001, fontFamily: 'MyPack')
///     : icon,
/// ```
///
/// Compare `KeyboardIconPack.resolveIcon`, which builds the resolver
/// for a pack: the pack's own resolver when it carries one, else
/// the font-family twins of [KeyboardIcons].
typedef KeyboardIconResolver = IconData Function(IconData icon);

/// The keyboard's glyphs, in Material Symbols' rounded style, from
/// `package:material_symbols_icons`.
///
/// The names match the symbols they show; for the outlined or sharp
/// styles, or the fill/weight axes, use `Symbols` from that package
/// directly (re-exported by the main library).
abstract final class KeyboardIcons {
  /// Backspace outline glyph matching Material Symbols' `Symbols.backspace_rounded`.
  static const IconData backspace = Symbols.backspace_rounded;

  /// Return/Enter glyph matching Material Symbols' `Symbols.keyboard_return_rounded`.
  static const IconData enter = Symbols.keyboard_return_rounded;

  /// Search glyph matching Material Symbols' `Symbols.search_rounded`.
  static const IconData search = Symbols.search_rounded;

  /// Send glyph matching Material Symbols' `Symbols.send_rounded`.
  static const IconData send = Symbols.send_rounded;

  /// Done checkmark glyph matching Material Symbols' `Symbols.done_rounded`.
  static const IconData done = Symbols.done_rounded;

  /// Go forward arrow glyph matching Material Symbols' `Symbols.arrow_forward_rounded`.
  static const IconData go = Symbols.arrow_forward_rounded;

  /// Next field arrow glyph matching Material Symbols' `Symbols.arrow_forward_rounded`.
  static const IconData next = go;

  /// Drag handle / equals glyph matching Material Symbols' `Symbols.drag_handle_rounded`.
  static const IconData dragHandle = Symbols.drag_handle_rounded;

  /// Horizontal swap glyph matching Material Symbols' `Symbols.swap_horiz_rounded`.
  static const IconData swapHoriz = Symbols.swap_horiz_rounded;

  /// Downward chevron matching Material Symbols' `Symbols.keyboard_arrow_down_rounded`, with
  /// which Android closes its keyboard.
  static const IconData arrowDown = Symbols.keyboard_arrow_down_rounded;

  /// Keyboard hide glyph matching Material Symbols' `Symbols.keyboard_hide_rounded`.
  static const IconData hideKeyboard = Symbols.keyboard_hide_rounded;

  /// Globe / language glyph matching Material Symbols' `Symbols.language_rounded`.
  static const IconData language = Symbols.language_rounded;

  /// Chevron left glyph matching Material Symbols' `Symbols.chevron_left_rounded`.
  static const IconData chevronLeft = Symbols.chevron_left_rounded;

  /// Chevron right glyph matching Material Symbols' `Symbols.chevron_right_rounded`.
  static const IconData chevronRight = Symbols.chevron_right_rounded;

  /// Chevron up glyph matching Material Symbols' `Symbols.keyboard_arrow_up_rounded`.
  static const IconData chevronUp = Symbols.keyboard_arrow_up_rounded;

  /// Chevron down, the glyph of [arrowDown] under this name.
  static const IconData chevronDown = arrowDown;

  /// First page glyph matching Material Symbols' `Symbols.first_page_rounded`.
  static const IconData firstPage = Symbols.first_page_rounded;

  /// Last page glyph matching Material Symbols' `Symbols.last_page_rounded`.
  static const IconData lastPage = Symbols.last_page_rounded;

  /// Text fields glyph matching Material Symbols' `Symbols.text_fields_rounded`: a T over
  /// editing lines, for a panel that edits text.
  static const IconData textFields = Symbols.text_fields_rounded;

  /// Undo glyph matching Material Symbols' `Symbols.undo_rounded`.
  static const IconData undo = Symbols.undo_rounded;

  /// Redo glyph matching Material Symbols' `Symbols.redo_rounded`.
  static const IconData redo = Symbols.redo_rounded;

  /// Microphone glyph matching Material Symbols' `Symbols.mic_rounded`.
  static const IconData mic = Symbols.mic_rounded;

  /// Calculator glyph matching Material Symbols' `Symbols.calculate_rounded`.
  static const IconData calculator = Symbols.calculate_rounded;

  /// Upward arrow glyph matching Material Symbols' `Symbols.arrow_upward_rounded`.
  static const IconData arrowUp = Symbols.arrow_upward_rounded;

  /// Space bar glyph matching Material Symbols' `Symbols.space_bar_rounded`.
  static const IconData spaceBar = Symbols.space_bar_rounded;

  /// Back arrow glyph matching Material Symbols' `Symbols.arrow_back_rounded`.
  static const IconData arrowBack = Symbols.arrow_back_rounded;

  /// Close glyph matching Material Symbols' `Symbols.close_rounded`.
  static const IconData close = Symbols.close_rounded;

  /// Clock glyph matching Material Symbols' `Symbols.schedule_rounded`, used for recent emojis.
  static const IconData schedule = Symbols.schedule_rounded;

  /// Smiley glyph matching Material Symbols' `Symbols.emoji_emotions_rounded`.
  static const IconData emojiEmotions = Symbols.emoji_emotions_rounded;

  /// People glyph matching Material Symbols' `Symbols.emoji_people_rounded`.
  static const IconData emojiPeople = Symbols.emoji_people_rounded;

  /// Nature glyph matching Material Symbols' `Symbols.emoji_nature_rounded`.
  static const IconData emojiNature = Symbols.emoji_nature_rounded;

  /// Food and drink glyph matching Material Symbols' `Symbols.emoji_food_beverage_rounded`.
  static const IconData emojiFoodBeverage = Symbols.emoji_food_beverage_rounded;

  /// Travel and places glyph matching Material Symbols' `Symbols.emoji_transportation_rounded`.
  static const IconData emojiTransportation =
      Symbols.emoji_transportation_rounded;

  /// Activities glyph matching Material Symbols' `Symbols.emoji_events_rounded`.
  static const IconData emojiEvents = Symbols.emoji_events_rounded;

  /// Objects glyph matching Material Symbols' `Symbols.emoji_objects_rounded`.
  static const IconData emojiObjects = Symbols.emoji_objects_rounded;

  /// Symbols glyph matching Material Symbols' `Symbols.emoji_symbols_rounded`.
  static const IconData emojiSymbols = Symbols.emoji_symbols_rounded;

  /// Flags glyph matching Material Symbols' `Symbols.emoji_flags_rounded`.
  static const IconData emojiFlags = Symbols.emoji_flags_rounded;

  /// Outlined smiley glyph matching Material Symbols' `Symbols.sentiment_satisfied_rounded`.
  static const IconData sentimentSatisfied =
      Symbols.sentiment_satisfied_rounded;

  /// Masks glyph matching Material Symbols' `Symbols.masks_rounded`: a pair of theater
  /// masks.
  static const IconData masks = Symbols.masks_rounded;

  /// Domino mask glyph matching Material Symbols'
  /// `Symbols.domino_mask_rounded`: a carnival eye mask.
  static const IconData dominoMask = Symbols.domino_mask_rounded;

  /// Glyph for private mode: the [dominoMask] above, so private reads
  /// as disguised.
  static const IconData privateMode = dominoMask;

  /// Scissors glyph matching Material Symbols' `Symbols.content_cut_rounded`.
  static const IconData contentCut = Symbols.content_cut_rounded;

  /// Two pages glyph matching Material Symbols' `Symbols.content_copy_rounded`.
  static const IconData contentCopy = Symbols.content_copy_rounded;

  /// Clipboard glyph matching Material Symbols' `Symbols.content_paste_rounded`.
  static const IconData contentPaste = Symbols.content_paste_rounded;

  /// Assignment glyph matching Material Symbols' `Symbols.assignment_rounded`: a clipboard
  /// page with lines, for a panel of kept texts.
  static const IconData assignment = Symbols.assignment_rounded;

  /// Pin glyph matching Material Symbols' `Symbols.push_pin_rounded`.
  static const IconData pushPin = Symbols.push_pin_rounded;

  /// Edit glyph matching Material Symbols' `Symbols.edit_rounded`.
  static const IconData edit = Symbols.edit_rounded;

  /// Delete glyph matching Material Symbols' `Symbols.delete_rounded`.
  static const IconData delete = Symbols.delete_rounded;

  /// Add glyph matching Material Symbols' `Symbols.add_rounded`.
  static const IconData add = Symbols.add_rounded;

  /// Toggle-on glyph matching Material Symbols' `Symbols.toggle_on_rounded`.
  static const IconData toggleOn = Symbols.toggle_on_rounded;

  /// Toggle-off glyph matching Material Symbols' `Symbols.toggle_off_rounded`.
  static const IconData toggleOff = Symbols.toggle_off_rounded;

  /// Favorite glyph matching Material Symbols' `Symbols.favorite_rounded`: a heart.
  static const IconData favorite = Symbols.favorite_rounded;

  /// Apps glyph matching Material Symbols' `Symbols.apps_rounded`: four squares, for a
  /// menu of panels.
  static const IconData apps = Symbols.apps_rounded;

  /// Grid-view glyph matching Material Symbols' `Symbols.grid_view_rounded`: four filled
  /// rounded squares, for a menu of panels.
  static const IconData gridView = Symbols.grid_view_rounded;

  /// Stay-current-portrait glyph matching Material Symbols'
  /// `Symbols.stay_current_portrait_rounded`: a phone outline, for one-handed use.
  static const IconData stayCurrentPortrait =
      Symbols.stay_current_portrait_rounded;

  /// Crop-free glyph matching Material Symbols' `Symbols.crop_free_rounded`: corner
  /// brackets, for resizing.
  static const IconData cropFree = Symbols.crop_free_rounded;

  /// Picture-in-picture glyph matching Material Symbols'
  /// `Symbols.picture_in_picture_alt_rounded`: a window in a window, for a
  /// floating keyboard.
  static const IconData pictureInPictureAlt =
      Symbols.picture_in_picture_alt_rounded;

  /// Palette glyph matching Material Symbols' `Symbols.palette_rounded`, for themes.
  static const IconData palette = Symbols.palette_rounded;

  /// Font-download glyph matching Material Symbols' `Symbols.font_download_rounded`: a
  /// letter being fetched, for the keyboard's font.
  static const IconData fontDownload = Symbols.font_download_rounded;

  /// A copy of [icon] drawn from [fontFamily] instead of its own.
  ///
  /// Material Symbols glyphs share their codepoints across the rounded,
  /// outlined and sharp fonts, so this re-families a glyph without
  /// changing which one it is: the outlined or sharp twin of a rounded
  /// [icon] is `inFontFamily(icon, 'MaterialSymbolsOutlined')` or
  /// `'MaterialSymbolsSharp'`. Only glyphs this class names have twins;
  /// any other icon is returned unchanged, as is an icon asked for in
  /// its own family. The twins are constants, so web tree-shaking
  /// keeps working, unlike a runtime-built [IconData].
  static IconData inFontFamily(IconData icon, String fontFamily) {
    return switch (fontFamily) {
      'MaterialSymbolsOutlined' => _outlinedByCodePoint[icon.codePoint] ?? icon,
      'MaterialSymbolsSharp' => _sharpByCodePoint[icon.codePoint] ?? icon,
      _ => icon,
    };
  }

  /// The outlined twin of each glyph this class names, by codepoint.
  static const Map<int, IconData> _outlinedByCodePoint = {
    0xe145: Symbols.add,
    0xe5c3: Symbols.apps,
    0xe5c4: Symbols.arrow_back,
    0xe5c8: Symbols.arrow_forward,
    0xe5d8: Symbols.arrow_upward,
    0xe85d: Symbols.assignment,
    0xe14a: Symbols.backspace,
    0xea5f: Symbols.calculate,
    0xe5cb: Symbols.chevron_left,
    0xe5cc: Symbols.chevron_right,
    0xe5cd: Symbols.close,
    0xe14d: Symbols.content_copy,
    0xe14e: Symbols.content_cut,
    0xe14f: Symbols.content_paste,
    0xe3c2: Symbols.crop_free,
    0xe92e: Symbols.delete,
    0xf5e4: Symbols.domino_mask,
    0xe876: Symbols.done,
    0xe25d: Symbols.drag_handle,
    0xf097: Symbols.edit,
    0xea22: Symbols.emoji_emotions,
    0xea23: Symbols.emoji_events,
    0xf0c6: Symbols.emoji_flags,
    0xea1b: Symbols.emoji_food_beverage,
    0xea1c: Symbols.emoji_nature,
    0xea24: Symbols.emoji_objects,
    0xea1d: Symbols.emoji_people,
    0xea1e: Symbols.emoji_symbols,
    0xe87e: Symbols.favorite,
    0xe5dc: Symbols.first_page,
    0xe167: Symbols.font_download,
    0xe9b0: Symbols.grid_view,
    0xe313: Symbols.keyboard_arrow_down,
    0xe316: Symbols.keyboard_arrow_up,
    0xe31a: Symbols.keyboard_hide,
    0xe31b: Symbols.keyboard_return,
    0xea07: Symbols.language,
    0xe5dd: Symbols.last_page,
    0xf218: Symbols.masks,
    0xe31d: Symbols.mic,
    0xe40a: Symbols.palette,
    0xf10d: Symbols.push_pin,
    0xe15a: Symbols.redo,
    0xefd6: Symbols.schedule,
    0xef7a: Symbols.search,
    0xe163: Symbols.send,
    0xe256: Symbols.space_bar,
    0xe8d4: Symbols.swap_horiz,
    0xe262: Symbols.text_fields,
    0xe9f5: Symbols.toggle_off,
    0xe9f6: Symbols.toggle_on,
    0xe166: Symbols.undo,
  };

  /// The sharp twin of each glyph this class names, by codepoint.
  static const Map<int, IconData> _sharpByCodePoint = {
    0xe145: Symbols.add_sharp,
    0xe5c3: Symbols.apps_sharp,
    0xe5c4: Symbols.arrow_back_sharp,
    0xe5c8: Symbols.arrow_forward_sharp,
    0xe5d8: Symbols.arrow_upward_sharp,
    0xe85d: Symbols.assignment_sharp,
    0xe14a: Symbols.backspace_sharp,
    0xea5f: Symbols.calculate_sharp,
    0xe5cb: Symbols.chevron_left_sharp,
    0xe5cc: Symbols.chevron_right_sharp,
    0xe5cd: Symbols.close_sharp,
    0xe14d: Symbols.content_copy_sharp,
    0xe14e: Symbols.content_cut_sharp,
    0xe14f: Symbols.content_paste_sharp,
    0xe3c2: Symbols.crop_free_sharp,
    0xe92e: Symbols.delete_sharp,
    0xf5e4: Symbols.domino_mask_sharp,
    0xe876: Symbols.done_sharp,
    0xe25d: Symbols.drag_handle_sharp,
    0xf097: Symbols.edit_sharp,
    0xea22: Symbols.emoji_emotions_sharp,
    0xea23: Symbols.emoji_events_sharp,
    0xf0c6: Symbols.emoji_flags_sharp,
    0xea1b: Symbols.emoji_food_beverage_sharp,
    0xea1c: Symbols.emoji_nature_sharp,
    0xea24: Symbols.emoji_objects_sharp,
    0xea1d: Symbols.emoji_people_sharp,
    0xea1e: Symbols.emoji_symbols_sharp,
    0xe87e: Symbols.favorite_sharp,
    0xe5dc: Symbols.first_page_sharp,
    0xe167: Symbols.font_download_sharp,
    0xe9b0: Symbols.grid_view_sharp,
    0xe313: Symbols.keyboard_arrow_down_sharp,
    0xe316: Symbols.keyboard_arrow_up_sharp,
    0xe31a: Symbols.keyboard_hide_sharp,
    0xe31b: Symbols.keyboard_return_sharp,
    0xea07: Symbols.language_sharp,
    0xe5dd: Symbols.last_page_sharp,
    0xf218: Symbols.masks_sharp,
    0xe31d: Symbols.mic_sharp,
    0xe40a: Symbols.palette_sharp,
    0xf10d: Symbols.push_pin_sharp,
    0xe15a: Symbols.redo_sharp,
    0xefd6: Symbols.schedule_sharp,
    0xef7a: Symbols.search_sharp,
    0xe163: Symbols.send_sharp,
    0xe256: Symbols.space_bar_sharp,
    0xe8d4: Symbols.swap_horiz_sharp,
    0xe262: Symbols.text_fields_sharp,
    0xe9f5: Symbols.toggle_off_sharp,
    0xe9f6: Symbols.toggle_on_sharp,
    0xe166: Symbols.undo_sharp,
  };
}
