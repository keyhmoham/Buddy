import 'package:flutter/material.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/utils/context_extensions.dart';
import '../../../design/widgets/app_form.dart';
import '../../../design/widgets/app_text_field.dart';

/// The name and description of a bot that has no form of its own (a tool
/// made before tools had one form).
class ProfileForm extends StatefulWidget {
  const ProfileForm({super.key, required this.name, required this.description});

  final String name;
  final String description;

  @override
  State<ProfileForm> createState() => _ProfileFormState();
}

class _ProfileFormState extends State<ProfileForm> {
  late final name = TextEditingController(text: widget.name);
  late final description = TextEditingController(text: widget.description);

  @override
  void dispose() {
    name.dispose();
    description.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AppFormFrame(
    title: context.l10n.editApp,
    subtitle: context.l10n.itsNameAndWhatPeopleAnd,
    submit: context.l10n.saveChanges,
    onSubmit: () {
      if (name.text.trim().isEmpty) {
        context.showMessage(context.l10n.nameTheApp);
        return;
      }
      Navigator.pop(context, (name.text.trim(), description.text.trim()));
    },
    children: [
      AppTextField(controller: name, label: context.l10n.name, autofocus: true),
      AppTextField(controller: description, label: context.l10n.description, lines: 2, maxLines: 2),
    ],
  );
}
