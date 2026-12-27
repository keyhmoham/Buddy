import 'package:flutter/material.dart';
import '../../../core/l10n/l10n.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/widgets/app_form.dart';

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
        icon: AppIcons.pencil,
        title: context.l10n.editApp,
        subtitle: context.l10n.itsNameAndWhatPeopleAnd,
        submit: context.l10n.saveChanges,
        onSubmit: () {
          if (name.text.trim().isEmpty) {
            ScaffoldMessenger.maybeOf(context)
                ?.showSnackBar(SnackBar(content: Text(context.l10n.nameTheApp)));
            return;
          }
          Navigator.pop(context, (name.text.trim(), description.text.trim()));
        },
        children: [
          TextField(
              controller: name,
              autofocus: true,
              decoration: InputDecoration(labelText: context.l10n.name)),
          TextField(
              controller: description,
              minLines: 2,
              maxLines: 2,
              decoration: InputDecoration(
                  labelText: context.l10n.description, alignLabelWithHint: true)),
        ],
      );
}
