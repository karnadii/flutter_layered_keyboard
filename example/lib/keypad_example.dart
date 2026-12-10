import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:material_ui/material_ui.dart';

/// A phone keypad that types words by multi-tap.
///
/// Press a letter key again within a second to cycle its letters. The right
/// arrow and waiting settle the letter, as does any other key. Holding a key
/// types its digit. This page uses the app-wide keyboard, so the password
/// field gets the same keypad with its letters hidden as they are typed.
class PhoneKeypadExample extends StatelessWidget {
  const PhoneKeypadExample({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          'Press a key again to cycle its letters, then press another key or '
          'the right arrow to settle the letter. Try 44 33 555, then the right '
          'arrow, then 555 666 for "hello".',
        ),
        const SizedBox(height: 16),
        const Text('Message'),
        LayeredKeyboardInputOptions(
          keymap: KeypadTextKeymap.defaultKeymap,
          child: const TextField(
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              labelText: 'Message',
              border: OutlineInputBorder(),
            ),
          ),
        ),
        const SizedBox(height: 16),
        const Text('Password'),
        LayeredKeyboardInputOptions(
          keymap: KeypadTextKeymap.defaultKeymap,
          child: const TextField(
            obscureText: true,
            enableIMEPersonalizedLearning: false,
            autofillHints: [AutofillHints.password],
            decoration: InputDecoration(
              labelText: 'Password',
              border: OutlineInputBorder(),
            ),
          ),
        ),
      ],
    );
  }
}
