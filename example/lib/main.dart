import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'app_keyboard.dart';
import 'nusantara_fonts.dart';
import 'showcase_pages.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // The keyboard's footer sits beside the home indicator, as that of a device
  // keyboard does, so the app has to draw behind the system bars.
  unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
  runApp(const MyApp());
}

/// The example app for `flutter_layered_keyboard`.
class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  ThemeMode _themeMode = ThemeMode.system;
  final AppKeyboardSettings _keyboardSettings = AppKeyboardSettings();

  @override
  void dispose() {
    _keyboardSettings.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Layered keyboard example',
      debugShowCheckedModeBanner: false,
      themeMode: _themeMode,
      builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: const SystemUiOverlayStyle(
          systemNavigationBarColor: Color(0x00000000),
          systemNavigationBarContrastEnforced: false,
        ),
        child: AppKeyboard(settings: _keyboardSettings, child: child!),
      ),
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF1A73E8)),
        fontFamilyFallback: nusantaraFontFallback,
        useMaterial3: true,
      ),
      darkTheme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF1A73E8),
          brightness: Brightness.dark,
        ),
        fontFamilyFallback: nusantaraFontFallback,
        useMaterial3: true,
      ),
      home: KeyboardShowcaseHome(
        keyboardSettings: _keyboardSettings,
        themeMode: _themeMode,
        onToggleThemeMode: () {
          setState(() {
            _themeMode = _themeMode == ThemeMode.dark
                ? ThemeMode.light
                : ThemeMode.dark;
          });
        },
      ),
    );
  }
}

/// The showcase home: a sectioned navigation rail on wide screens or a drawer
/// on narrow ones, beside one of the example pages.
class KeyboardShowcaseHome extends StatefulWidget {
  const KeyboardShowcaseHome({
    super.key,
    required this.themeMode,
    required this.onToggleThemeMode,
    required this.keyboardSettings,
  });

  final ThemeMode themeMode;
  final VoidCallback onToggleThemeMode;
  final AppKeyboardSettings keyboardSettings;

  @override
  State<KeyboardShowcaseHome> createState() => _KeyboardShowcaseHomeState();
}

class _KeyboardShowcaseHomeState extends State<KeyboardShowcaseHome> {
  int _pageIndex = 0;

  late final List<ShowcasePage> _pages = showcasePages(widget.keyboardSettings);

  void _select(int index) {
    // Only the fields page uses the app-wide keyboard.
    final label = _pages[index].label;
    widget.keyboardSettings.isFieldsTabOpen = label == 'Fields';
    setState(() => _pageIndex = index);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final page = _pages[_pageIndex.clamp(0, _pages.length - 1)];
    // A bottom bar stops scaling after a handful of pages, so the pages move
    // to a side rail on wide screens and a drawer on narrow ones.
    final isWide = MediaQuery.sizeOf(context).width >= 700;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Flutter Layered Keyboard'),
        actions: [
          IconButton(
            onPressed: widget.onToggleThemeMode,
            tooltip: 'Toggle light and dark mode',
            icon: Icon(isDark ? Icons.light_mode : Icons.dark_mode),
          ),
        ],
      ),
      drawer: isWide
          ? null
          : Drawer(
              child: _PageList(
                pages: _pages,
                selectedIndex: _pageIndex,
                closeDrawerFirst: true,
                onSelected: _select,
              ),
            ),
      body: isWide
          ? Row(
              children: [
                SizedBox(
                  width: 220,
                  child: _PageList(
                    pages: _pages,
                    selectedIndex: _pageIndex,
                    onSelected: _select,
                  ),
                ),
                const VerticalDivider(width: 1),
                Expanded(child: Builder(builder: page.builder)),
              ],
            )
          : Builder(builder: page.builder),
    );
  }
}

/// The page list shared by the wide rail and the narrow drawer, with a
/// heading for each section.
class _PageList extends StatelessWidget {
  const _PageList({
    required this.pages,
    required this.selectedIndex,
    required this.onSelected,
    this.closeDrawerFirst = false,
  });

  final List<ShowcasePage> pages;
  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final bool closeDrawerFirst;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Text('Examples', style: theme.textTheme.titleSmall),
          ),
          for (var i = 0; i < pages.length; i++) ...[
            if (i == 0 || pages[i].section != pages[i - 1].section)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                child: Text(
                  pages[i].section.label,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ListTile(
              leading: Icon(pages[i].icon),
              title: Text(pages[i].label),
              selected: i == selectedIndex,
              onTap: () {
                if (closeDrawerFirst) Navigator.pop(context);
                onSelected(i);
              },
            ),
          ],
        ],
      ),
    );
  }
}
