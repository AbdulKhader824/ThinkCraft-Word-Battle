import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_text.dart';
import '../../core/widgets/game_button.dart';
import '../../core/widgets/game_text_field.dart';
import '../../services/rules/room_input_rules.dart';

/// Asks for the player's name, for joining a room before one is saved.
/// Returns the cleaned name, or null if they backed out.
Future<String?> showNameDialog(BuildContext context) {
  return showDialog<String>(
    context: context,
    builder: (dialogContext) => const _NameDialog(),
  );
}

class _NameDialog extends StatefulWidget {
  const _NameDialog();

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _done() {
    if (!_form.currentState!.validate()) return;
    Navigator.of(context).pop(RoomInputRules.cleanName(_name.text));
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                "What's your name?",
                textAlign: TextAlign.center,
                style: AppText.heading,
              ),
              const SizedBox(height: AppSpacing.md),
              GameTextField(
                key: const ValueKey('name-dialog'),
                hint: 'Type your name',
                controller: _name,
                validator: RoomInputRules.validateName,
                textInputAction: TextInputAction.done,
                autofocus: true,
                inputFormatters: [
                  LengthLimitingTextInputFormatter(
                    RoomInputRules.maxNameLength,
                  ),
                ],
                onSubmitted: (_) => _done(),
              ),
              const SizedBox(height: AppSpacing.lg),
              GameButton(label: 'Join', onPressed: _done),
            ],
          ),
        ),
      ),
    );
  }
}
