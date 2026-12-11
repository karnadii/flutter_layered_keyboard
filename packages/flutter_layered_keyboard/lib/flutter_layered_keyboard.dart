/// An on-screen keyboard built from layers, in the way keyboard firmware such as
/// ZMK describes them.
///
/// Give a [LayeredKeyboardController] a [KeyboardKeymap] and show it with a
/// [LayeredKeyboard]. The controller reports key presses as
/// [LayeredKeyboardEvent]s; [TextInputHandler] types them into a text field.
library;

import 'src/controller/layered_keyboard_controller.dart';
import 'src/controller/text_input_handler.dart';
import 'src/models/keyboard_keymap.dart';
import 'src/models/layered_keyboard_event.dart';
import 'src/widgets/layered_keyboard.dart';

export 'package:material_symbols_icons/symbols.dart' show Symbols;

export 'src/clipboard/clipboard_panel.dart';
export 'src/clipboard/clipboard_panel_controller.dart';
export 'src/text_editing/text_editing_panel.dart';
export 'src/menu/menu_panel.dart';
export 'src/controller/layered_keyboard_controller.dart';
export 'src/controller/text_input_handler.dart';
export 'src/composer/input_composer.dart';
export 'src/composer/word_composer.dart';
export 'src/devices/emulated_device_event.dart';
export 'src/devices/emulated_devices.dart';
export 'src/devices/emulated_gamepad.dart';
export 'src/devices/emulated_key.dart';
export 'src/devices/emulated_keyboard.dart';
export 'src/devices/emulated_mouse.dart';
export 'src/devices/emulated_touchpad.dart';
export 'src/devices/emulation_time.dart';
export 'src/devices/host_keyboard_layout.dart';
export 'src/devices/engines/hat_switch_composer.dart'
    show DPadDirection, HatSwitchPosition;
export 'src/devices/engines/pointing_stick_transfer.dart'
    show PointingStickCurve;
export 'src/devices/engines/stick_response.dart'
    show DeadZoneShape, StickResponse;
export 'src/emoji/emoji_data.dart';
export 'src/emoji/emoji_panel.dart';
export 'src/emoji/emoji_panel_controller.dart';
export 'src/emoji/emoji_search_panel.dart';
export 'src/feedback/keyboard_feedback.dart';
export 'src/icons/keyboard_icons.dart';
export 'src/input/input_types.dart';
export 'src/input/layered_keyboard_input.dart';
export 'src/input/text_editing_controller_target.dart';
export 'src/input/text_input_client_target.dart';
export 'src/input/text_target.dart';
export 'src/language/language_panel.dart';
export 'src/keymaps/arabic_keymap.dart';
export 'src/keymaps/calculator_keymap.dart';
export 'src/keymaps/date_time_keymap.dart';
export 'src/keymaps/default_keymap_resolver.dart';
export 'src/keymaps/digit_pad_keymap.dart';
export 'src/keymaps/email_keymap.dart';
export 'src/keymaps/french_keymap.dart';
export 'src/keymaps/german_keymap.dart';
export 'src/keymaps/indonesian_keymap.dart';
export 'src/keymaps/korean_keymap.dart';
export 'src/keymaps/keypad_text_keymap.dart';
export 'src/keymaps/navigation_keymap.dart';
export 'src/keymaps/numeric_keymap.dart';
export 'src/keymaps/password_keymap.dart';
export 'src/keymaps/phone_keymap.dart';
export 'src/keymaps/portuguese_keymap.dart';
export 'src/keymaps/programmer_keymap.dart';
export 'src/keymaps/spanish_keymap.dart';
export 'src/keymaps/url_keymap.dart';
export 'src/keymaps/us_en_keymap.dart';
export 'src/layout/floating_region.dart' hide bindFloatingRegion;
export 'src/layout/key_cutout.dart' show KeyCutout;
export 'src/layout/key_geometry.dart';
export 'src/layout/key_shape.dart';
export 'src/layout/keyboard_layout.dart';
export 'src/layout/layout_node.dart' hide fixedKeyIds;
export 'src/layout/region_geometry.dart';
export 'src/models/conditional_layer.dart';
export 'src/models/key_alternate.dart'
    hide
        isUppercaseableAlternate,
        resolveAlternateDisplayLabel,
        resolveAlternateSemanticLabel;
export 'src/models/key_binding.dart';
export 'src/models/key_hint_alignment.dart';
export 'src/models/key_id.dart';
export 'src/models/key_label_builder.dart' hide leftRightLabel;
export 'src/models/key_role.dart';
export 'src/models/keyboard_action.dart';
export 'src/models/keyboard_keymap.dart';
export 'src/models/keyboard_language.dart';
export 'src/models/keyboard_layer.dart';
export 'src/models/keyboard_output.dart';
export 'src/models/keyboard_panel.dart';
export 'src/models/keyboard_sensor.dart';
export 'src/models/keyboard_strings.dart';
export 'src/models/keyboard_repeat_config.dart';
export 'src/models/layered_keyboard_event.dart';
export 'src/models/radial_menu_item.dart';
export 'src/models/sensor_binding.dart' hide LayerSensorBinding;
export 'src/models/sensor_event.dart';
export 'src/models/touchpad_options.dart';
export 'src/popup/popup_overlay_manager.dart' show LayeredKeyboardHost;
export 'src/popup/popup_types.dart';
export 'src/storage/keyboard_data_store.dart';
export 'src/suggestions/suggestion.dart';
export 'src/theme/keyboard_theme.dart';
export 'src/theme/theme_panel.dart';
export 'src/theme/keyboard_themes.dart';
export 'src/widgets/keyboard_bar.dart'
    show KeyboardBarButton, KeyboardPanelHeader;
export 'src/widgets/keyboard_footer.dart';
export 'src/widgets/keyboard_toolbar.dart' hide KeyboardToolbarButton;
export 'src/widgets/layered_keyboard.dart';
export 'src/widgets/layered_keyboard_key.dart' show LayeredKeyboardKey;
export 'src/widgets/layered_keyboard_scope.dart';
export 'src/widgets/suggestion_strip.dart';
