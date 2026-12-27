import 'package:flutter/material.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../design/theme/style_context.dart';
import '../../../../design/tokens/app_icons.dart';
import '../../../../design/widgets/app_form.dart';
import '../../../../design/widgets/app_inputs.dart';
import '../../../../design/widgets/picture_pick.dart';
import '../../../../domain/models/messenger_group.dart';
import '../chat/attachments.dart';
import '../groups/new_group_page.dart' show AvatarPicker;

/// What the person changed about a group; null is unchanged.
class GroupEdit {
  const GroupEdit({this.name, this.topic, this.picture});
  final String? name;
  final String? topic;
  final PickedAttachment? picture;
}

/// Edits what the person may edit: a field they may not change is not on the form.
class GroupEditForm extends StatefulWidget {
  const GroupEditForm({super.key, required this.group, required this.pick});
  final GroupDetails group;
  final AvatarPicker pick;

  @override
  State<GroupEditForm> createState() => _GroupEditFormState();
}

class _GroupEditFormState extends State<GroupEditForm> {
  late final _name = TextEditingController(text: widget.group.name);
  late final _topic = TextEditingController(text: widget.group.topic);
  PickedAttachment? _picture;

  @override
  void dispose() {
    _name.dispose();
    _topic.dispose();
    super.dispose();
  }

  void _changed(String _) => setState(() {});

  Future<void> _pick() async {
    final f = await widget.pick();
    if (f != null && mounted) setState(() => _picture = f);
  }

  /// What was changed, or null when it cannot be saved.
  GroupEdit? get _edit {
    final can = widget.group.can;
    final name = _name.text.trim(), topic = _topic.text.trim();
    final edit = GroupEdit(
      name: can.rename && name != widget.group.name ? name : null,
      topic: can.topic && topic != widget.group.topic ? topic : null,
      picture: _picture,
    );
    final same = edit.name == null && edit.topic == null && edit.picture == null;
    return same || can.rename && name.isEmpty ? null : edit;
  }

  @override
  Widget build(BuildContext context) {
    final can = widget.group.can, edit = _edit;
    return AppFormFrame(
      icon: AppIcons.pencil,
      title: context.l10n.editGroup,
      submit: context.l10n.save,
      onSubmit: edit == null ? null : () => Navigator.pop(context, edit),
      children: [
        if (can.avatar)
          Row(
            children: [
              PicturePick(
                key: const ValueKey('edit-picture'),
                picture: _picture == null ? null : MemoryImage(_picture!.bytes),
                label: context.l10n.changePicture,
                onTap: _pick,
              ),
              SizedBox(width: context.space(8)),
              Text(_picture == null ? context.l10n.changePicture : context.l10n.newPictureChosen),
            ],
          ),
        if (can.rename)
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppFieldLabel(context.l10n.name),
              TextField(
                key: const ValueKey('edit-name'),
                controller: _name,
                onChanged: _changed,
                textCapitalization: TextCapitalization.sentences,
              ),
            ],
          ),
        if (can.topic)
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppFieldLabel(context.l10n.topic),
              TextField(
                key: const ValueKey('edit-topic'),
                controller: _topic,
                onChanged: _changed,
                minLines: 1,
                maxLines: 4,
              ),
            ],
          ),
      ],
    );
  }
}
