import 'package:material_ui/material_ui.dart';

import 'app_keyboard.dart';
import 'behaviours_example.dart';
import 'devices_example.dart';
import 'editor/keymap_editor_page.dart';
import 'fields_example.dart';
import 'free_form_geometry_example.dart';
import 'gamepad_example.dart';
import 'host_typing_example.dart';
import 'import_example.dart';
import 'key_groups_example.dart';
import 'keypad_example.dart';
import 'layers_example.dart';
import 'math_example.dart';
import 'panels_persistence_example.dart';
import 'pointing_stick_example.dart';
import 'radial_menu_example.dart';
import 'sensors_example.dart';
import 'tester/keyboard_tester_page.dart';
import 'touchpad_example.dart';
import 'tv_example.dart';
import 'typing_example.dart';
import 'virtual_boards_example.dart';

/// The section of the showcase a page belongs to.
enum ShowcaseSection {
  /// Fields, typing pipelines and layers.
  typing('Typing'),

  /// Keymaps, placement and geometry.
  layouts('Layouts'),

  /// Gamepads, pointers, touchpads and sensors.
  inputDevices('Input devices'),

  /// Behaviours, layout import and development tools.
  extensions('Extensions & tools');

  const ShowcaseSection(this.label);

  /// The heading shown above the section's pages.
  final String label;
}

/// One page of the showcase and its navigation entry.
class ShowcasePage {
  const ShowcasePage({
    required this.label,
    required this.section,
    required this.icon,
    required this.builder,
  });

  /// The page name shown in the navigation and README.
  final String label;

  /// The section the page is listed under.
  final ShowcaseSection section;

  /// The navigation icon.
  final IconData icon;

  /// Builds the page's body.
  final WidgetBuilder builder;
}

/// Every showcase page, in navigation order.
///
/// The navigation, the README table and the page smoke test all read this
/// list, so a new page is in one place.
List<ShowcasePage> showcasePages(AppKeyboardSettings settings) => [
  ShowcasePage(
    label: 'Fields',
    section: ShowcaseSection.typing,
    icon: Icons.edit_note,
    builder: (_) => FieldsExampleView(settings: settings),
  ),
  ShowcasePage(
    label: 'Typing',
    section: ShowcaseSection.typing,
    icon: Icons.keyboard_alt_outlined,
    builder: (_) => const TypingExample(),
  ),
  ShowcasePage(
    label: 'PC typing',
    section: ShowcaseSection.typing,
    icon: Icons.computer,
    builder: (_) => const HostTypingExample(),
  ),
  ShowcasePage(
    label: 'Layers',
    section: ShowcaseSection.typing,
    icon: Icons.layers_outlined,
    builder: (_) => const LayersExampleView(),
  ),
  ShowcasePage(
    label: 'Phone keypad',
    section: ShowcaseSection.typing,
    icon: Icons.dialpad,
    builder: (_) => const PhoneKeypadExample(),
  ),
  ShowcasePage(
    label: 'Panels and persistence',
    section: ShowcaseSection.typing,
    icon: Icons.apps_outlined,
    builder: (_) => const PanelsPersistenceExample(),
  ),
  ShowcasePage(
    label: 'Virtual keyboards',
    section: ShowcaseSection.layouts,
    icon: Icons.keyboard,
    builder: (_) => const VirtualBoardsExample(),
  ),
  ShowcasePage(
    label: 'Free-form geometry',
    section: ShowcaseSection.layouts,
    icon: Icons.category_outlined,
    builder: (_) => const FreeFormGeometryExample(),
  ),
  ShowcasePage(
    label: 'Key groups',
    section: ShowcaseSection.layouts,
    icon: Icons.group_work_outlined,
    builder: (_) => const KeyGroupsExample(),
  ),
  ShowcasePage(
    label: 'Radial menu',
    section: ShowcaseSection.layouts,
    icon: Icons.donut_large,
    builder: (_) => const RadialMenuExample(),
  ),
  ShowcasePage(
    label: 'Math',
    section: ShowcaseSection.layouts,
    icon: Icons.functions,
    builder: (_) => const MathExampleView(),
  ),
  ShowcasePage(
    label: 'Gamepad',
    section: ShowcaseSection.inputDevices,
    icon: Icons.sports_esports,
    builder: (_) => const GamepadExample(),
  ),
  ShowcasePage(
    label: 'D-pad',
    section: ShowcaseSection.inputDevices,
    icon: Icons.tv_outlined,
    builder: (_) => const TVExampleView(),
  ),
  ShowcasePage(
    label: 'Devices',
    section: ShowcaseSection.inputDevices,
    icon: Icons.usb_outlined,
    builder: (_) => const DevicesExample(),
  ),
  ShowcasePage(
    label: 'Touchpad',
    section: ShowcaseSection.inputDevices,
    icon: Icons.touch_app_outlined,
    builder: (_) => const TouchpadExample(),
  ),
  ShowcasePage(
    label: 'Pointing stick',
    section: ShowcaseSection.inputDevices,
    icon: Icons.gps_fixed,
    builder: (_) => const PointingStickExample(),
  ),
  ShowcasePage(
    label: 'Knob, slider, XY pad',
    section: ShowcaseSection.inputDevices,
    icon: Icons.tune,
    builder: (_) => const SensorsExample(),
  ),
  ShowcasePage(
    label: 'Behaviours',
    section: ShowcaseSection.extensions,
    icon: Icons.gesture,
    builder: (_) => const BehavioursExample(),
  ),
  ShowcasePage(
    label: 'Import',
    section: ShowcaseSection.extensions,
    icon: Icons.content_paste_outlined,
    builder: (_) => const ImportExample(),
  ),
  ShowcasePage(
    label: 'Tester',
    section: ShowcaseSection.extensions,
    icon: Icons.check_circle_outline,
    builder: (_) => const KeyboardTesterPage(),
  ),
  ShowcasePage(
    label: 'Editor',
    section: ShowcaseSection.extensions,
    icon: Icons.edit_outlined,
    builder: (_) => const KeymapEditorPage(),
  ),
];
