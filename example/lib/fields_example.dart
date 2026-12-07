import 'package:flutter/services.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:material_ui/material_ui.dart';

/// When the app-wide keyboard is in use.
///
/// The other tabs drive keyboards of their own, so it is only active while the
/// fields tab is open.
class AppKeyboardSettings extends ChangeNotifier {
  bool _isFieldsTabOpen = true;
  bool _useAppKeyboard = true;

  bool get isFieldsTabOpen => _isFieldsTabOpen;

  set isFieldsTabOpen(bool value) {
    if (value == _isFieldsTabOpen) return;
    _isFieldsTabOpen = value;
    notifyListeners();
  }

  bool get useAppKeyboard => _useAppKeyboard;

  set useAppKeyboard(bool value) {
    if (value == _useAppKeyboard) return;
    _useAppKeyboard = value;
    notifyListeners();
  }
}

/// Wraps the whole app in a [LayeredKeyboardInput].
class AppKeyboard extends StatelessWidget {
  const AppKeyboard({super.key, required this.settings, required this.child});

  final AppKeyboardSettings settings;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: settings,
      child: child,
      builder: (context, child) => LayeredKeyboardInput(
        enabled: settings.isFieldsTabOpen && settings.useAppKeyboard,
        onEnabledChanged: settings.isFieldsTabOpen
            ? (value) => settings.useAppKeyboard = value
            : null,
        child: child!,
      ),
    );
  }
}

/// Ordinary text fields that open the app's keyboard by themselves.
class FieldsExampleView extends StatefulWidget {
  const FieldsExampleView({super.key, required this.settings});

  final AppKeyboardSettings settings;

  @override
  State<FieldsExampleView> createState() => _FieldsExampleViewState();
}

class _FieldsExampleViewState extends State<FieldsExampleView> {
  bool _hidePassword = true;

  void _showSearch(String query) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text('Searched for "$query"')));
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        ListenableBuilder(
          listenable: widget.settings,
          builder: (context, _) => SwitchListTile(
            title: const Text('Use the app keyboard'),
            subtitle: const Text('Off opens the device keyboard'),
            value: widget.settings.useAppKeyboard,
            onChanged: (value) => widget.settings.useAppKeyboard = value,
          ),
        ),
        const _Field(
          label: 'Name',
          child: TextField(
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.next,
          ),
        ),
        const _Field(
          label: 'Email',
          child: TextField(
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
          ),
        ),
        _Field(
          label: 'Digits only',
          child: TextField(
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          ),
        ),
        _Field(
          label: 'Password',
          child: TextField(
            obscureText: _hidePassword,
            decoration: InputDecoration(
              suffixIcon: IconButton(
                tooltip: _hidePassword ? 'Show password' : 'Hide password',
                icon: Icon(
                  _hidePassword ? Icons.visibility : Icons.visibility_off,
                ),
                onPressed: () => setState(() => _hidePassword = !_hidePassword),
              ),
            ),
          ),
        ),
        _Field(
          label: 'Search',
          child: TextField(
            textInputAction: TextInputAction.search,
            onSubmitted: _showSearch,
          ),
        ),
        const _Field(
          label: 'Notes',
          child: TextField(
            maxLines: 4,
            textCapitalization: TextCapitalization.sentences,
          ),
        ),
        const _Field(
          label: 'Code, with its own keymap',
          child: LayeredKeyboardInputOptions(
            keymap: ProgrammerKeymap.defaultKeymap,
            child: TextField(),
          ),
        ),
        const _Field(
          label: 'Always the device keyboard',
          child: LayeredKeyboardInputOptions.system(child: TextField()),
        ),
      ],
    );
  }
}

class _Field extends StatelessWidget {
  const _Field({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: Theme.of(context).textTheme.titleSmall),
          child,
        ],
      ),
    );
  }
}
