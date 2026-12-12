import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'layerboy_shell.dart';

/// Runs the LayerBoy handheld, edge to edge: the device is the whole
/// screen, in portrait, with the system bars hidden.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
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
      home: const LayerBoyShell(),
    );
  }
}
