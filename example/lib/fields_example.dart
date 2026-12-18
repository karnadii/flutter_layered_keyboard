import 'package:flutter/services.dart';
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:material_ui/material_ui.dart';

import 'app_keyboard.dart';
import 'programmer_keymap.dart';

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
    final colorScheme = Theme.of(context).colorScheme;
    final boxBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: colorScheme.outline),
    );
    // Material 3 outlined boxes instead of the default underline.
    return Theme(
      data: Theme.of(context).copyWith(
        inputDecorationTheme: InputDecorationTheme(
          border: boxBorder,
          enabledBorder: boxBorder,
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: colorScheme.primary, width: 2),
          ),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 14,
          ),
        ),
      ),
      child: ListView(
        padding:
            const EdgeInsets.all(16) +
            EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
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
          const _Field(
            label: 'Website',
            child: TextField(
              keyboardType: TextInputType.url,
              textInputAction: TextInputAction.next,
            ),
          ),
          const _Field(
            label: 'Phone',
            child: TextField(
              keyboardType: TextInputType.phone,
              textInputAction: TextInputAction.next,
            ),
          ),
          const _Field(
            label: 'Date and time',
            child: TextField(
              keyboardType: TextInputType.datetime,
              textInputAction: TextInputAction.next,
            ),
          ),
          const _Field(
            label: 'Amount, with decimals',
            child: TextField(
              keyboardType: TextInputType.numberWithOptions(decimal: true),
              textInputAction: TextInputAction.next,
            ),
          ),
          const _Field(
            label: 'Temperature, with a sign',
            child: TextField(
              keyboardType: TextInputType.numberWithOptions(signed: true),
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
                  onPressed: () =>
                      setState(() => _hidePassword = !_hidePassword),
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
          _Field(
            label: 'Code, with its own keymap',
            child: LayeredKeyboardInputOptions(
              keymap: ProgrammerKeymap.standard,
              child: TextField(),
            ),
          ),
          const _Field(
            label: 'Always the device keyboard',
            child: LayeredKeyboardInputOptions.system(child: TextField()),
          ),
        ],
      ),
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
