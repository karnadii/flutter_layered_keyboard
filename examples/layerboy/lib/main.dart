import 'package:flutter/foundation.dart'
    show LicenseEntryWithLineBreaks, LicenseRegistry;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'layerboy_shell.dart';

/// Runs the LayerBoy handheld, edge to edge: the device is the whole
/// screen, in portrait, with the system bars hidden.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // The bundled pixel font's license, shown in About dialogs.
  LicenseRegistry.addLicense(() async* {
    final license = await rootBundle.loadString('assets/fonts/OFL.txt');
    yield LicenseEntryWithLineBreaks(['layerboy'], license);
  });
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  // No orientation lock: the shell lays out portrait or landscape
  // (FN+Start flips between them) from the window's own shape.
  runApp(const LayerBoyApp());
}

/// The LayerBoy app: a modern Game Boy-style handheld in a phone.
class LayerBoyApp extends StatelessWidget {
  /// Creates the app.
  const LayerBoyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'LayerBoy',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark(useMaterial3: true),
      // The shell is a fixed-size device: honor larger text, but not so
      // far that the screen or deck overflows its frame.
      builder: (context, child) => MediaQuery.withClampedTextScaling(
        minScaleFactor: 0.8,
        maxScaleFactor: 1.3,
        child: child!,
      ),
      home: const LayerBoyShell(),
    );
  }
}
