import 'package:flutter/widgets.dart';

/// Maps a key's icon to the glyph to draw for it.
///
/// A keymap's keys carry the icons their author chose — the rounded
/// Material Symbols glyphs of [KeyboardIcons] in the built-in
/// keymaps. The keyboard asks this resolver for every key icon it
/// draws, the Enter key's action icons included, and draws what it
/// returns. Return [icon] unchanged for glyphs it does not remap.
///
/// ```dart
/// iconResolver: (icon) => icon.codePoint == KeyboardIcons.backspace.codePoint
///     ? const IconData(0xe001, fontFamily: 'MyPack')
///     : icon,
/// ```
///
/// [KeyboardIcons.inStyle] restyles the keyboard's own glyphs, and
/// `KeyboardIconPack.resolveIcon` of the panels package is the resolver
/// of a pack.
typedef KeyboardIconResolver = IconData Function(IconData icon);

/// A style that every glyph of [KeyboardIcons] comes in.
///
/// A minor release may add values: end a `switch` with a default case.
enum KeyboardIconStyle {
  /// Round line ends and corners, as [KeyboardIcons] draws them.
  rounded,

  /// Square line ends and slightly rounded corners.
  outlined,

  /// Square line ends and corners.
  sharp,
}

/// The keyboard's glyphs, in the rounded style of Material Symbols.
///
/// The names match the symbols they show. For another style of them use
/// [inStyle]. For any other glyph pass an [IconData] of your own, such as
/// `Symbols.keyboard_tab_rounded` of `package:material_symbols_icons`.
abstract final class KeyboardIcons {
  /// Backspace outline glyph matching Material Symbols' `Symbols.backspace_rounded`.
  static const IconData backspace = IconData(
    0xe14a,
    fontFamily: _rounded,
    fontPackage: _package,
    matchTextDirection: true,
  );

  /// Return/Enter glyph matching Material Symbols' `Symbols.keyboard_return_rounded`.
  static const IconData enter = IconData(
    0xe31b,
    fontFamily: _rounded,
    fontPackage: _package,
    matchTextDirection: true,
  );

  /// Search glyph matching Material Symbols' `Symbols.search_rounded`.
  static const IconData search = IconData(
    0xef7a,
    fontFamily: _rounded,
    fontPackage: _package,
  );

  /// Send glyph matching Material Symbols' `Symbols.send_rounded`.
  static const IconData send = IconData(
    0xe163,
    fontFamily: _rounded,
    fontPackage: _package,
    matchTextDirection: true,
  );

  /// Done checkmark glyph matching Material Symbols' `Symbols.done_rounded`.
  static const IconData done = IconData(
    0xe876,
    fontFamily: _rounded,
    fontPackage: _package,
  );

  /// Go forward arrow glyph matching Material Symbols' `Symbols.arrow_forward_rounded`.
  static const IconData go = IconData(
    0xe5c8,
    fontFamily: _rounded,
    fontPackage: _package,
    matchTextDirection: true,
  );

  /// Next field arrow glyph matching Material Symbols' `Symbols.arrow_forward_rounded`.
  static const IconData next = go;

  /// Drag handle / equals glyph matching Material Symbols' `Symbols.drag_handle_rounded`.
  static const IconData dragHandle = IconData(
    0xe25d,
    fontFamily: _rounded,
    fontPackage: _package,
  );

  /// Horizontal swap glyph matching Material Symbols' `Symbols.swap_horiz_rounded`.
  static const IconData swapHoriz = IconData(
    0xe8d4,
    fontFamily: _rounded,
    fontPackage: _package,
  );

  /// Downward chevron matching Material Symbols' `Symbols.keyboard_arrow_down_rounded`, with
  /// which Android closes its keyboard.
  static const IconData arrowDown = IconData(
    0xe313,
    fontFamily: _rounded,
    fontPackage: _package,
  );

  /// Keyboard hide glyph matching Material Symbols' `Symbols.keyboard_hide_rounded`.
  static const IconData hideKeyboard = IconData(
    0xe31a,
    fontFamily: _rounded,
    fontPackage: _package,
  );

  /// Globe / language glyph matching Material Symbols' `Symbols.language_rounded`.
  static const IconData language = IconData(
    0xea07,
    fontFamily: _rounded,
    fontPackage: _package,
  );

  /// Chevron left glyph matching Material Symbols' `Symbols.chevron_left_rounded`.
  static const IconData chevronLeft = IconData(
    0xe5cb,
    fontFamily: _rounded,
    fontPackage: _package,
    matchTextDirection: true,
  );

  /// Chevron right glyph matching Material Symbols' `Symbols.chevron_right_rounded`.
  static const IconData chevronRight = IconData(
    0xe5cc,
    fontFamily: _rounded,
    fontPackage: _package,
    matchTextDirection: true,
  );

  /// Chevron up glyph matching Material Symbols' `Symbols.keyboard_arrow_up_rounded`.
  static const IconData chevronUp = IconData(
    0xe316,
    fontFamily: _rounded,
    fontPackage: _package,
  );

  /// Chevron down, the glyph of [arrowDown] under this name.
  static const IconData chevronDown = arrowDown;

  /// First page glyph matching Material Symbols' `Symbols.first_page_rounded`.
  static const IconData firstPage = IconData(
    0xe5dc,
    fontFamily: _rounded,
    fontPackage: _package,
  );

  /// Last page glyph matching Material Symbols' `Symbols.last_page_rounded`.
  static const IconData lastPage = IconData(
    0xe5dd,
    fontFamily: _rounded,
    fontPackage: _package,
    matchTextDirection: true,
  );

  /// Text fields glyph matching Material Symbols' `Symbols.text_fields_rounded`: a T over
  /// editing lines, for a panel that edits text.
  static const IconData textFields = IconData(
    0xe262,
    fontFamily: _rounded,
    fontPackage: _package,
  );

  /// Undo glyph matching Material Symbols' `Symbols.undo_rounded`.
  static const IconData undo = IconData(
    0xe166,
    fontFamily: _rounded,
    fontPackage: _package,
    matchTextDirection: true,
  );

  /// Redo glyph matching Material Symbols' `Symbols.redo_rounded`.
  static const IconData redo = IconData(
    0xe15a,
    fontFamily: _rounded,
    fontPackage: _package,
    matchTextDirection: true,
  );

  /// Microphone glyph matching Material Symbols' `Symbols.mic_rounded`.
  static const IconData mic = IconData(
    0xe31d,
    fontFamily: _rounded,
    fontPackage: _package,
  );

  /// Calculator glyph matching Material Symbols' `Symbols.calculate_rounded`.
  static const IconData calculator = IconData(
    0xea5f,
    fontFamily: _rounded,
    fontPackage: _package,
  );

  /// Upward arrow glyph matching Material Symbols' `Symbols.arrow_upward_rounded`.
  static const IconData arrowUp = IconData(
    0xe5d8,
    fontFamily: _rounded,
    fontPackage: _package,
  );

  /// Space bar glyph matching Material Symbols' `Symbols.space_bar_rounded`.
  static const IconData spaceBar = IconData(
    0xe256,
    fontFamily: _rounded,
    fontPackage: _package,
  );

  /// Back arrow glyph matching Material Symbols' `Symbols.arrow_back_rounded`.
  static const IconData arrowBack = IconData(
    0xe5c4,
    fontFamily: _rounded,
    fontPackage: _package,
    matchTextDirection: true,
  );

  /// Close glyph matching Material Symbols' `Symbols.close_rounded`.
  static const IconData close = IconData(
    0xe5cd,
    fontFamily: _rounded,
    fontPackage: _package,
  );

  /// Clock glyph matching Material Symbols' `Symbols.schedule_rounded`, used for recent emojis.
  static const IconData schedule = IconData(
    0xefd6,
    fontFamily: _rounded,
    fontPackage: _package,
  );

  /// Smiley glyph matching Material Symbols' `Symbols.emoji_emotions_rounded`.
  static const IconData emojiEmotions = IconData(
    0xea22,
    fontFamily: _rounded,
    fontPackage: _package,
  );

  /// People glyph matching Material Symbols' `Symbols.emoji_people_rounded`.
  static const IconData emojiPeople = IconData(
    0xea1d,
    fontFamily: _rounded,
    fontPackage: _package,
  );

  /// Nature glyph matching Material Symbols' `Symbols.emoji_nature_rounded`.
  static const IconData emojiNature = IconData(
    0xea1c,
    fontFamily: _rounded,
    fontPackage: _package,
  );

  /// Food and drink glyph matching Material Symbols' `Symbols.emoji_food_beverage_rounded`.
  static const IconData emojiFoodBeverage = IconData(
    0xea1b,
    fontFamily: _rounded,
    fontPackage: _package,
  );

  /// Travel and places glyph matching Material Symbols' `Symbols.emoji_transportation_rounded`.
  static const IconData emojiTransportation = IconData(
    0xea1f,
    fontFamily: _rounded,
    fontPackage: _package,
  );

  /// Activities glyph matching Material Symbols' `Symbols.emoji_events_rounded`.
  static const IconData emojiEvents = IconData(
    0xea23,
    fontFamily: _rounded,
    fontPackage: _package,
  );

  /// Objects glyph matching Material Symbols' `Symbols.emoji_objects_rounded`.
  static const IconData emojiObjects = IconData(
    0xea24,
    fontFamily: _rounded,
    fontPackage: _package,
  );

  /// Symbols glyph matching Material Symbols' `Symbols.emoji_symbols_rounded`.
  static const IconData emojiSymbols = IconData(
    0xea1e,
    fontFamily: _rounded,
    fontPackage: _package,
  );

  /// Flags glyph matching Material Symbols' `Symbols.emoji_flags_rounded`.
  static const IconData emojiFlags = IconData(
    0xf0c6,
    fontFamily: _rounded,
    fontPackage: _package,
  );

  /// Outlined smiley glyph matching Material Symbols' `Symbols.sentiment_satisfied_rounded`.
  static const IconData sentimentSatisfied = IconData(
    0xe813,
    fontFamily: _rounded,
    fontPackage: _package,
  );

  /// Masks glyph matching Material Symbols' `Symbols.masks_rounded`: a pair of theater
  /// masks.
  static const IconData masks = IconData(
    0xf218,
    fontFamily: _rounded,
    fontPackage: _package,
  );

  /// Domino mask glyph matching Material Symbols'
  /// `Symbols.domino_mask_rounded`: a carnival eye mask.
  static const IconData dominoMask = IconData(
    0xf5e4,
    fontFamily: _rounded,
    fontPackage: _package,
  );

  /// Glyph for private mode: the [dominoMask] above, so private reads
  /// as disguised.
  static const IconData privateMode = dominoMask;

  /// Scissors glyph matching Material Symbols' `Symbols.content_cut_rounded`.
  static const IconData contentCut = IconData(
    0xe14e,
    fontFamily: _rounded,
    fontPackage: _package,
  );

  /// Two pages glyph matching Material Symbols' `Symbols.content_copy_rounded`.
  static const IconData contentCopy = IconData(
    0xe14d,
    fontFamily: _rounded,
    fontPackage: _package,
  );

  /// Clipboard glyph matching Material Symbols' `Symbols.content_paste_rounded`.
  static const IconData contentPaste = IconData(
    0xe14f,
    fontFamily: _rounded,
    fontPackage: _package,
  );

  /// Assignment glyph matching Material Symbols' `Symbols.assignment_rounded`: a clipboard
  /// page with lines, for a panel of kept texts.
  static const IconData assignment = IconData(
    0xe85d,
    fontFamily: _rounded,
    fontPackage: _package,
    matchTextDirection: true,
  );

  /// Pin glyph matching Material Symbols' `Symbols.push_pin_rounded`.
  static const IconData pushPin = IconData(
    0xf10d,
    fontFamily: _rounded,
    fontPackage: _package,
  );

  /// Edit glyph matching Material Symbols' `Symbols.edit_rounded`.
  static const IconData edit = IconData(
    0xf097,
    fontFamily: _rounded,
    fontPackage: _package,
  );

  /// Delete glyph matching Material Symbols' `Symbols.delete_rounded`.
  static const IconData delete = IconData(
    0xe92e,
    fontFamily: _rounded,
    fontPackage: _package,
  );

  /// Add glyph matching Material Symbols' `Symbols.add_rounded`.
  static const IconData add = IconData(
    0xe145,
    fontFamily: _rounded,
    fontPackage: _package,
  );

  /// Toggle-on glyph matching Material Symbols' `Symbols.toggle_on_rounded`.
  static const IconData toggleOn = IconData(
    0xe9f6,
    fontFamily: _rounded,
    fontPackage: _package,
  );

  /// Toggle-off glyph matching Material Symbols' `Symbols.toggle_off_rounded`.
  static const IconData toggleOff = IconData(
    0xe9f5,
    fontFamily: _rounded,
    fontPackage: _package,
  );

  /// Favorite glyph matching Material Symbols' `Symbols.favorite_rounded`: a heart.
  static const IconData favorite = IconData(
    0xe87e,
    fontFamily: _rounded,
    fontPackage: _package,
  );

  /// Apps glyph matching Material Symbols' `Symbols.apps_rounded`: four squares, for a
  /// menu of panels.
  static const IconData apps = IconData(
    0xe5c3,
    fontFamily: _rounded,
    fontPackage: _package,
  );

  /// Grid-view glyph matching Material Symbols' `Symbols.grid_view_rounded`: four filled
  /// rounded squares, for a menu of panels.
  static const IconData gridView = IconData(
    0xe9b0,
    fontFamily: _rounded,
    fontPackage: _package,
  );

  /// Stay-current-portrait glyph matching Material Symbols'
  /// `Symbols.stay_current_portrait_rounded`: a phone outline, for one-handed use.
  static const IconData stayCurrentPortrait = IconData(
    0xe7ba,
    fontFamily: _rounded,
    fontPackage: _package,
  );

  /// Crop-free glyph matching Material Symbols' `Symbols.crop_free_rounded`: corner
  /// brackets, for resizing.
  static const IconData cropFree = IconData(
    0xe3c2,
    fontFamily: _rounded,
    fontPackage: _package,
  );

  /// Picture-in-picture glyph matching Material Symbols'
  /// `Symbols.picture_in_picture_alt_rounded`: a window in a window, for a
  /// floating keyboard.
  static const IconData pictureInPictureAlt = IconData(
    0xe911,
    fontFamily: _rounded,
    fontPackage: _package,
  );

  /// Palette glyph matching Material Symbols' `Symbols.palette_rounded`, for themes.
  static const IconData palette = IconData(
    0xe40a,
    fontFamily: _rounded,
    fontPackage: _package,
  );

  /// Font-download glyph matching Material Symbols' `Symbols.font_download_rounded`: a
  /// letter being fetched, for the keyboard's font.
  static const IconData fontDownload = IconData(
    0xe167,
    fontFamily: _rounded,
    fontPackage: _package,
  );

  /// [icon] in another [style].
  ///
  /// The glyphs this class names exist in every style. Any other icon is
  /// returned unchanged. Give it to the keyboard as its `iconResolver` to
  /// restyle every key at once:
  ///
  /// ```dart
  /// iconResolver: (icon) =>
  ///     KeyboardIcons.inStyle(icon, KeyboardIconStyle.outlined),
  /// ```
  static IconData inStyle(IconData icon, KeyboardIconStyle style) {
    // Another icon font may use the same codepoint for another glyph.
    if (icon.fontPackage != _package) return icon;
    final glyphs = switch (style) {
      KeyboardIconStyle.rounded => _roundedByCodePoint,
      KeyboardIconStyle.outlined => _outlinedByCodePoint,
      KeyboardIconStyle.sharp => _sharpByCodePoint,
    };
    return glyphs[icon.codePoint] ?? icon;
  }

  // The glyphs are spelled out here, because `Symbols` may rename a constant in
  // any release and this package would stop compiling. They are constants, so an
  // app built for the web keeps only the glyphs it uses.
  static const String _package = 'material_symbols_icons';
  static const String _rounded = 'MaterialSymbolsRounded';
  static const String _outlined = 'MaterialSymbolsOutlined';
  static const String _sharp = 'MaterialSymbolsSharp';

  static const Map<int, IconData> _roundedByCodePoint = {
    0xe145: add,
    0xe5c3: apps,
    0xe5c4: arrowBack,
    0xe5c8: go,
    0xe5d8: arrowUp,
    0xe85d: assignment,
    0xe14a: backspace,
    0xea5f: calculator,
    0xe5cb: chevronLeft,
    0xe5cc: chevronRight,
    0xe5cd: close,
    0xe14d: contentCopy,
    0xe14e: contentCut,
    0xe14f: contentPaste,
    0xe3c2: cropFree,
    0xe92e: delete,
    0xf5e4: dominoMask,
    0xe876: done,
    0xe25d: dragHandle,
    0xf097: edit,
    0xea22: emojiEmotions,
    0xea23: emojiEvents,
    0xf0c6: emojiFlags,
    0xea1b: emojiFoodBeverage,
    0xea1c: emojiNature,
    0xea24: emojiObjects,
    0xea1d: emojiPeople,
    0xea1e: emojiSymbols,
    0xea1f: emojiTransportation,
    0xe87e: favorite,
    0xe5dc: firstPage,
    0xe167: fontDownload,
    0xe9b0: gridView,
    0xe313: arrowDown,
    0xe316: chevronUp,
    0xe31a: hideKeyboard,
    0xe31b: enter,
    0xea07: language,
    0xe5dd: lastPage,
    0xf218: masks,
    0xe31d: mic,
    0xe40a: palette,
    0xe911: pictureInPictureAlt,
    0xf10d: pushPin,
    0xe15a: redo,
    0xefd6: schedule,
    0xef7a: search,
    0xe163: send,
    0xe813: sentimentSatisfied,
    0xe256: spaceBar,
    0xe7ba: stayCurrentPortrait,
    0xe8d4: swapHoriz,
    0xe262: textFields,
    0xe9f5: toggleOff,
    0xe9f6: toggleOn,
    0xe166: undo,
  };

  static const Map<int, IconData> _outlinedByCodePoint = {
    0xe145: IconData(0xe145, fontFamily: _outlined, fontPackage: _package),
    0xe5c3: IconData(0xe5c3, fontFamily: _outlined, fontPackage: _package),
    0xe5c4: IconData(
      0xe5c4,
      fontFamily: _outlined,
      fontPackage: _package,
      matchTextDirection: true,
    ),
    0xe5c8: IconData(
      0xe5c8,
      fontFamily: _outlined,
      fontPackage: _package,
      matchTextDirection: true,
    ),
    0xe5d8: IconData(0xe5d8, fontFamily: _outlined, fontPackage: _package),
    0xe85d: IconData(
      0xe85d,
      fontFamily: _outlined,
      fontPackage: _package,
      matchTextDirection: true,
    ),
    0xe14a: IconData(
      0xe14a,
      fontFamily: _outlined,
      fontPackage: _package,
      matchTextDirection: true,
    ),
    0xea5f: IconData(0xea5f, fontFamily: _outlined, fontPackage: _package),
    0xe5cb: IconData(
      0xe5cb,
      fontFamily: _outlined,
      fontPackage: _package,
      matchTextDirection: true,
    ),
    0xe5cc: IconData(
      0xe5cc,
      fontFamily: _outlined,
      fontPackage: _package,
      matchTextDirection: true,
    ),
    0xe5cd: IconData(0xe5cd, fontFamily: _outlined, fontPackage: _package),
    0xe14d: IconData(0xe14d, fontFamily: _outlined, fontPackage: _package),
    0xe14e: IconData(0xe14e, fontFamily: _outlined, fontPackage: _package),
    0xe14f: IconData(0xe14f, fontFamily: _outlined, fontPackage: _package),
    0xe3c2: IconData(0xe3c2, fontFamily: _outlined, fontPackage: _package),
    0xe92e: IconData(0xe92e, fontFamily: _outlined, fontPackage: _package),
    0xf5e4: IconData(0xf5e4, fontFamily: _outlined, fontPackage: _package),
    0xe876: IconData(0xe876, fontFamily: _outlined, fontPackage: _package),
    0xe25d: IconData(0xe25d, fontFamily: _outlined, fontPackage: _package),
    0xf097: IconData(0xf097, fontFamily: _outlined, fontPackage: _package),
    0xea22: IconData(0xea22, fontFamily: _outlined, fontPackage: _package),
    0xea23: IconData(0xea23, fontFamily: _outlined, fontPackage: _package),
    0xf0c6: IconData(0xf0c6, fontFamily: _outlined, fontPackage: _package),
    0xea1b: IconData(0xea1b, fontFamily: _outlined, fontPackage: _package),
    0xea1c: IconData(0xea1c, fontFamily: _outlined, fontPackage: _package),
    0xea24: IconData(0xea24, fontFamily: _outlined, fontPackage: _package),
    0xea1d: IconData(0xea1d, fontFamily: _outlined, fontPackage: _package),
    0xea1e: IconData(0xea1e, fontFamily: _outlined, fontPackage: _package),
    0xea1f: IconData(0xea1f, fontFamily: _outlined, fontPackage: _package),
    0xe87e: IconData(0xe87e, fontFamily: _outlined, fontPackage: _package),
    0xe5dc: IconData(0xe5dc, fontFamily: _outlined, fontPackage: _package),
    0xe167: IconData(0xe167, fontFamily: _outlined, fontPackage: _package),
    0xe9b0: IconData(0xe9b0, fontFamily: _outlined, fontPackage: _package),
    0xe313: IconData(0xe313, fontFamily: _outlined, fontPackage: _package),
    0xe316: IconData(0xe316, fontFamily: _outlined, fontPackage: _package),
    0xe31a: IconData(0xe31a, fontFamily: _outlined, fontPackage: _package),
    0xe31b: IconData(
      0xe31b,
      fontFamily: _outlined,
      fontPackage: _package,
      matchTextDirection: true,
    ),
    0xea07: IconData(0xea07, fontFamily: _outlined, fontPackage: _package),
    0xe5dd: IconData(
      0xe5dd,
      fontFamily: _outlined,
      fontPackage: _package,
      matchTextDirection: true,
    ),
    0xf218: IconData(0xf218, fontFamily: _outlined, fontPackage: _package),
    0xe31d: IconData(0xe31d, fontFamily: _outlined, fontPackage: _package),
    0xe40a: IconData(0xe40a, fontFamily: _outlined, fontPackage: _package),
    0xe911: IconData(0xe911, fontFamily: _outlined, fontPackage: _package),
    0xf10d: IconData(0xf10d, fontFamily: _outlined, fontPackage: _package),
    0xe15a: IconData(
      0xe15a,
      fontFamily: _outlined,
      fontPackage: _package,
      matchTextDirection: true,
    ),
    0xefd6: IconData(0xefd6, fontFamily: _outlined, fontPackage: _package),
    0xef7a: IconData(0xef7a, fontFamily: _outlined, fontPackage: _package),
    0xe163: IconData(
      0xe163,
      fontFamily: _outlined,
      fontPackage: _package,
      matchTextDirection: true,
    ),
    0xe813: IconData(0xe813, fontFamily: _outlined, fontPackage: _package),
    0xe256: IconData(0xe256, fontFamily: _outlined, fontPackage: _package),
    0xe7ba: IconData(0xe7ba, fontFamily: _outlined, fontPackage: _package),
    0xe8d4: IconData(0xe8d4, fontFamily: _outlined, fontPackage: _package),
    0xe262: IconData(0xe262, fontFamily: _outlined, fontPackage: _package),
    0xe9f5: IconData(0xe9f5, fontFamily: _outlined, fontPackage: _package),
    0xe9f6: IconData(0xe9f6, fontFamily: _outlined, fontPackage: _package),
    0xe166: IconData(
      0xe166,
      fontFamily: _outlined,
      fontPackage: _package,
      matchTextDirection: true,
    ),
  };

  static const Map<int, IconData> _sharpByCodePoint = {
    0xe145: IconData(0xe145, fontFamily: _sharp, fontPackage: _package),
    0xe5c3: IconData(0xe5c3, fontFamily: _sharp, fontPackage: _package),
    0xe5c4: IconData(
      0xe5c4,
      fontFamily: _sharp,
      fontPackage: _package,
      matchTextDirection: true,
    ),
    0xe5c8: IconData(
      0xe5c8,
      fontFamily: _sharp,
      fontPackage: _package,
      matchTextDirection: true,
    ),
    0xe5d8: IconData(0xe5d8, fontFamily: _sharp, fontPackage: _package),
    0xe85d: IconData(
      0xe85d,
      fontFamily: _sharp,
      fontPackage: _package,
      matchTextDirection: true,
    ),
    0xe14a: IconData(
      0xe14a,
      fontFamily: _sharp,
      fontPackage: _package,
      matchTextDirection: true,
    ),
    0xea5f: IconData(0xea5f, fontFamily: _sharp, fontPackage: _package),
    0xe5cb: IconData(
      0xe5cb,
      fontFamily: _sharp,
      fontPackage: _package,
      matchTextDirection: true,
    ),
    0xe5cc: IconData(
      0xe5cc,
      fontFamily: _sharp,
      fontPackage: _package,
      matchTextDirection: true,
    ),
    0xe5cd: IconData(0xe5cd, fontFamily: _sharp, fontPackage: _package),
    0xe14d: IconData(0xe14d, fontFamily: _sharp, fontPackage: _package),
    0xe14e: IconData(0xe14e, fontFamily: _sharp, fontPackage: _package),
    0xe14f: IconData(0xe14f, fontFamily: _sharp, fontPackage: _package),
    0xe3c2: IconData(0xe3c2, fontFamily: _sharp, fontPackage: _package),
    0xe92e: IconData(0xe92e, fontFamily: _sharp, fontPackage: _package),
    0xf5e4: IconData(0xf5e4, fontFamily: _sharp, fontPackage: _package),
    0xe876: IconData(0xe876, fontFamily: _sharp, fontPackage: _package),
    0xe25d: IconData(0xe25d, fontFamily: _sharp, fontPackage: _package),
    0xf097: IconData(0xf097, fontFamily: _sharp, fontPackage: _package),
    0xea22: IconData(0xea22, fontFamily: _sharp, fontPackage: _package),
    0xea23: IconData(0xea23, fontFamily: _sharp, fontPackage: _package),
    0xf0c6: IconData(0xf0c6, fontFamily: _sharp, fontPackage: _package),
    0xea1b: IconData(0xea1b, fontFamily: _sharp, fontPackage: _package),
    0xea1c: IconData(0xea1c, fontFamily: _sharp, fontPackage: _package),
    0xea24: IconData(0xea24, fontFamily: _sharp, fontPackage: _package),
    0xea1d: IconData(0xea1d, fontFamily: _sharp, fontPackage: _package),
    0xea1e: IconData(0xea1e, fontFamily: _sharp, fontPackage: _package),
    0xea1f: IconData(0xea1f, fontFamily: _sharp, fontPackage: _package),
    0xe87e: IconData(0xe87e, fontFamily: _sharp, fontPackage: _package),
    0xe5dc: IconData(0xe5dc, fontFamily: _sharp, fontPackage: _package),
    0xe167: IconData(0xe167, fontFamily: _sharp, fontPackage: _package),
    0xe9b0: IconData(0xe9b0, fontFamily: _sharp, fontPackage: _package),
    0xe313: IconData(0xe313, fontFamily: _sharp, fontPackage: _package),
    0xe316: IconData(0xe316, fontFamily: _sharp, fontPackage: _package),
    0xe31a: IconData(0xe31a, fontFamily: _sharp, fontPackage: _package),
    0xe31b: IconData(
      0xe31b,
      fontFamily: _sharp,
      fontPackage: _package,
      matchTextDirection: true,
    ),
    0xea07: IconData(0xea07, fontFamily: _sharp, fontPackage: _package),
    0xe5dd: IconData(
      0xe5dd,
      fontFamily: _sharp,
      fontPackage: _package,
      matchTextDirection: true,
    ),
    0xf218: IconData(0xf218, fontFamily: _sharp, fontPackage: _package),
    0xe31d: IconData(0xe31d, fontFamily: _sharp, fontPackage: _package),
    0xe40a: IconData(0xe40a, fontFamily: _sharp, fontPackage: _package),
    0xe911: IconData(0xe911, fontFamily: _sharp, fontPackage: _package),
    0xf10d: IconData(0xf10d, fontFamily: _sharp, fontPackage: _package),
    0xe15a: IconData(
      0xe15a,
      fontFamily: _sharp,
      fontPackage: _package,
      matchTextDirection: true,
    ),
    0xefd6: IconData(0xefd6, fontFamily: _sharp, fontPackage: _package),
    0xef7a: IconData(0xef7a, fontFamily: _sharp, fontPackage: _package),
    0xe163: IconData(
      0xe163,
      fontFamily: _sharp,
      fontPackage: _package,
      matchTextDirection: true,
    ),
    0xe813: IconData(0xe813, fontFamily: _sharp, fontPackage: _package),
    0xe256: IconData(0xe256, fontFamily: _sharp, fontPackage: _package),
    0xe7ba: IconData(0xe7ba, fontFamily: _sharp, fontPackage: _package),
    0xe8d4: IconData(0xe8d4, fontFamily: _sharp, fontPackage: _package),
    0xe262: IconData(0xe262, fontFamily: _sharp, fontPackage: _package),
    0xe9f5: IconData(0xe9f5, fontFamily: _sharp, fontPackage: _package),
    0xe9f6: IconData(0xe9f6, fontFamily: _sharp, fontPackage: _package),
    0xe166: IconData(
      0xe166,
      fontFamily: _sharp,
      fontPackage: _package,
      matchTextDirection: true,
    ),
  };
}
