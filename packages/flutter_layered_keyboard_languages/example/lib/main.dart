import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard_languages/flutter_layered_keyboard_languages.dart';
import 'package:material_ui/material_ui.dart';

/// Runs the languages example.
void main() => runApp(const LanguagesExampleApp());

/// A text field typed into with the language catalog's keyboard.
///
/// The dropdown picks the language; `LayeredKeyboardInput` resolves the same
/// language for both the keyboard's letters and its UI strings, and the
/// spacebar long press opens the language panel when one is registered.
class LanguagesExampleApp extends StatefulWidget {
  /// Creates the example.
  const LanguagesExampleApp({super.key});

  @override
  State<LanguagesExampleApp> createState() => _LanguagesExampleAppState();
}

class _LanguagesExampleAppState extends State<LanguagesExampleApp> {
  KeyboardLanguage _language = KeyboardLanguages.french;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        appBar: AppBar(
          title: DropdownButton<KeyboardLanguage>(
            value: _language,
            underline: const SizedBox.shrink(),
            items: [
              for (final language in KeyboardLanguages.all)
                DropdownMenuItem(
                  value: language,
                  child: Text(language.nativeName ?? language.name),
                ),
            ],
            onChanged: (language) {
              if (language != null) setState(() => _language = language);
            },
          ),
        ),
        body: LayeredKeyboardInput(
          languages: KeyboardLanguages.registry,
          language: _language,
          child: const Padding(
            padding: EdgeInsets.all(16),
            child: TextField(
              decoration: InputDecoration(
                border: OutlineInputBorder(),
                hintText: 'Type here',
              ),
            ),
          ),
        ),
      ),
    );
  }
}
