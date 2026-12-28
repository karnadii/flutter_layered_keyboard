/// An on-screen keyboard built from layers, in the way keyboard firmware such as
/// ZMK describes them.
///
/// Give a [LayeredKeyboardController] a [Keymap] and show it with a
/// [LayeredKeyboard]. The controller reports key presses as
/// [LayeredKeyboardEvent]s; `attachTarget` types them into a text field
/// through an [InputComposer].
library;

import 'src/composer/input_composer.dart';
import 'src/controller/layered_keyboard_controller.dart';
import 'src/models/keymap.dart';
import 'src/models/layered_keyboard_event.dart';
import 'src/widgets/layered_keyboard.dart';

export 'package:material_symbols_icons/symbols.dart' show Symbols;

export 'src/behaviors/key_behavior.dart';
export 'src/behaviors/mod_morph_behavior.dart';
export 'src/behaviors/tap_dance_behavior.dart';
export 'src/clipboard/clipboard_history.dart';
export 'src/controller/keyboard_panel_controller.dart';
export 'src/controller/layered_keyboard_controller.dart';
export 'src/composer/input_composer.dart';
export 'src/composer/input_stage.dart';
export 'src/composer/multi_tap_stage.dart';
export 'src/devices/device_output.dart';
export 'src/devices/emulated_key.dart';
export 'src/devices/gamepad_button.dart';
export 'src/devices/target_keyboard_layout.dart';
export 'src/devices/keyboard_leds.dart';
export 'src/devices/mouse_button.dart';
export 'src/devices/engines/hat_switch_composer.dart'
    show DPadDirection, HatSwitchPosition;
export 'src/devices/engines/pointing_stick_transfer.dart'
    show PointingStickCurve;
export 'src/devices/engines/stick_response.dart'
    show DeadZoneShape, StickResponse;
export 'src/feedback/keyboard_feedback.dart';
export 'src/icons/keyboard_icons.dart';
export 'src/input/input_types.dart';
export 'src/input/layered_keyboard_input.dart';
export 'src/input/text_editing_controller_target.dart';
export 'src/input/text_input_client_target.dart';
export 'src/input/text_target.dart';
export 'src/input/text_target_editing.dart';
export 'src/keymaps/date_time_keymap.dart';
export 'src/keymaps/default_keymap_resolver.dart';
export 'src/keymaps/digit_pad_keymap.dart';
export 'src/keymaps/email_keymap.dart';
export 'src/keymaps/letter_keymap.dart';
export 'src/keymaps/numeric_keymap.dart';
export 'src/keymaps/password_keymap.dart';
export 'src/keymaps/phone_keymap.dart';
export 'src/keymaps/url_keymap.dart';
export 'src/keymaps/us_en_keymap.dart';
export 'src/layout/floating_sensor.dart' hide bindFloatingSensor;
export 'src/layout/key_cutout.dart' show KeyCutout;
export 'src/layout/key_geometry.dart' hide selectionBoundsOf;
export 'src/layout/key_group.dart' show KeyGroups;
export 'src/layout/key_shape.dart' hide UnlistedKeyShape;
export 'src/layout/keyboard_layout.dart';
export 'src/layout/layout_node.dart'
    hide
        UnlistedLayoutNode,
        UnlistedKeyGroupOutline,
        fixedKeyIds,
        walkLayout,
        rotateClockwise,
        canvasChildCenter,
        canvasChildRotatedCenter,
        canvasChildRotatedBounds,
        groupMemberIsCentreCandidate,
        groupAngleDegrees,
        groupNarrowestGap;
export 'src/layout/sensor_geometry.dart';
export 'src/layout/tessellations.dart';
export 'src/models/conditional_layer.dart';
export 'src/models/key_alternate.dart'
    hide
        isUppercaseableAlternate,
        resolveAlternateDisplayLabel,
        resolveAlternateSemanticLabel;
export 'src/models/key_binding.dart' hide UnlistedRowItem;
export 'src/models/key_combo.dart';
export 'src/models/key_label_builder.dart' hide leftRightLabel;
export 'src/models/key_legend.dart';
export 'src/models/key_role.dart';
export 'src/models/keyboard_action.dart' hide UnlistedKeyboardAction;
export 'src/models/key_mark.dart';
export 'src/models/key_selection.dart';
export 'src/models/keyboard_interaction.dart';
export 'src/models/keymap.dart';
export 'src/models/keyboard_language.dart';
export 'src/models/keyboard_layer.dart';
export 'src/models/keyboard_output.dart';
export 'src/models/keyboard_panel.dart';
export 'src/models/keyboard_sensor.dart'
    hide UnlistedKeyboardSensor, UnlistedValueSensor;
export 'src/models/keyboard_strings.dart';
export 'src/models/keyboard_repeat_config.dart';
export 'src/models/layered_keyboard_event.dart';
export 'src/models/radial_menu_item.dart';
export 'src/models/sensor_binding.dart'
    hide UnlistedSensorBinding, UnlistedMotionBinding, LayerSensorBinding;
export 'src/models/sensor_event.dart' hide UnlistedSensorEvent;
export 'src/models/touchpad_options.dart' hide UnlistedTouchpadZoom;
export 'src/popup/popup_overlay_manager.dart' show LayeredKeyboardOverlay;
export 'src/popup/popup_types.dart';
export 'src/storage/keyboard_data_store.dart';
export 'src/suggestions/suggestion.dart';
export 'src/theme/key_style.dart';
export 'src/theme/key_legend_layout.dart';
export 'src/theme/keyboard_theme.dart';
export 'src/theme/keycap_style.dart' hide UnlistedKeycapStyle;
export 'src/widgets/keyboard_bar.dart'
    show KeyboardBarButton, KeyboardPanelHeader;
export 'src/widgets/keyboard_footer.dart';
export 'src/widgets/keyboard_options.dart' hide UnlistedKeyboardSizing;
export 'src/widgets/hardware_key_mirror.dart';
export 'src/widgets/keyboard_toolbar.dart' hide KeyboardToolbarButton;
export 'src/widgets/keymap_view.dart';
export 'src/widgets/layered_keyboard.dart';
export 'src/widgets/layered_keyboard_key.dart' show LayeredKeyboardKey;
export 'src/widgets/layered_keyboard_scope.dart';
export 'src/widgets/suggestion_strip.dart';
