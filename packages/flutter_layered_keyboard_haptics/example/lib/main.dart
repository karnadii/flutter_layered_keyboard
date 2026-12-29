import 'package:material_ui/material_ui.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard_haptics/flutter_layered_keyboard_haptics.dart';

/// Runs the haptics example.
void main() => runApp(const ExampleApp());

/// The example: a keyboard whose pulses follow these settings.
class ExampleApp extends StatefulWidget {
  /// Creates the example.
  const ExampleApp({super.key});

  @override
  State<ExampleApp> createState() => _ExampleAppState();
}

class _ExampleAppState extends State<ExampleApp> {
  KeyboardVibrationMode _mode = KeyboardVibrationMode.followSystem;
  double _strength = 0.5;
  late Future<KeyboardVibrationCapabilities> _capabilities;

  @override
  void initState() {
    super.initState();
    _capabilities = KeyboardVibrationCapabilities.load();
  }

  void _reloadCapabilities() {
    setState(() => _capabilities = KeyboardVibrationCapabilities.load());
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Haptics example',
      builder: (context, child) => LayeredKeyboardInput(
        feedback: KeyboardVibrationFeedback(mode: _mode, strength: _strength),
        child: child!,
      ),
      home: Scaffold(
        appBar: AppBar(title: const Text('Haptics example')),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const TextField(
              decoration: InputDecoration(
                border: OutlineInputBorder(),
                hintText: 'Tap here and type — the keys answer',
              ),
            ),
            const SizedBox(height: 24),
            const Text('Mode', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            SegmentedButton<KeyboardVibrationMode>(
              segments: const [
                ButtonSegment(
                  value: KeyboardVibrationMode.followSystem,
                  label: Text('Follow system'),
                ),
                ButtonSegment(
                  value: KeyboardVibrationMode.always,
                  label: Text('Always'),
                ),
                ButtonSegment(
                  value: KeyboardVibrationMode.off,
                  label: Text('Off'),
                ),
              ],
              selected: {_mode},
              onSelectionChanged: (selected) =>
                  setState(() => _mode = selected.single),
            ),
            const SizedBox(height: 24),
            Text(
              'Strength: ${(_strength * 100).round()}%',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            Slider(
              value: _strength,
              max: 1,
              divisions: 20,
              label: '${(_strength * 100).round()}%',
              onChanged: (value) => setState(() => _strength = value),
            ),
            const SizedBox(height: 8),
            const Text(
              'Try this: turn off touch vibration in the phone settings, '
              'pick Always, and type. On Android the keys still vibrate.',
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                const Text(
                  'This phone',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                const Spacer(),
                TextButton(
                  onPressed: _reloadCapabilities,
                  child: const Text('Refresh'),
                ),
              ],
            ),
            FutureBuilder<KeyboardVibrationCapabilities>(
              future: _capabilities,
              builder: (context, snapshot) {
                final capabilities = snapshot.data;
                if (capabilities == null) {
                  return const Text('Reading the phone…');
                }
                final touch = capabilities.isTouchVibrationEnabled;
                return Text(
                  'Has vibrator: ${capabilities.hasVibrator ? 'yes' : 'no'}\n'
                  'Amplitude control: '
                  '${capabilities.hasAmplitudeControl ? 'yes' : 'no'}\n'
                  'Touch vibration: '
                  '${touch == null
                      ? 'unknown'
                      : touch
                      ? 'on'
                      : 'off'}',
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
