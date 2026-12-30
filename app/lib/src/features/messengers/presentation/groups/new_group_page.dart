import 'dart:async';
import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';

import '../../../../core/brand/brand.dart';
import '../../../../core/l10n/l10n.dart';
import '../../../../core/utils/context_extensions.dart';
import '../../../../data/providers.dart';
import '../../../../data/repositories/messenger_repository.dart';
import '../../../../data/repositories/messengers.dart';
import '../../../../data/services/messenger_api.dart';
import '../../../../design/theme/style_context.dart';
import '../../../../design/tokens/app_icons.dart';
import '../../../../design/tokens/app_spacing.dart';
import '../../../../design/widgets/app_chip.dart';
import '../../../../design/widgets/app_form.dart';
import '../../../../design/widgets/app_inputs.dart';
import '../../../../design/widgets/app_text_field.dart';
import '../../../../design/widgets/picture_pick.dart';
import '../../../../design/widgets/row_parts.dart';
import '../../../../design/widgets/settings_kit.dart';
import '../../../../domain/models/chat_summary.dart';
import '../../../../domain/models/gateway_exception.dart';
import '../../../../domain/models/messenger.dart';
import '../../../../domain/models/messenger_group.dart';
import '../../../../domain/models/messenger_login.dart';
import '../bridged_summary.dart';
import '../chat/attachments.dart';
import 'people_picker.dart';

/// Reads a picture for a group: from the system dialog; a test gives its own.
typedef AvatarPicker = Future<PickedAttachment?> Function();

Future<PickedAttachment?> pickGroupPicture() async {
  final f = await openFile(
    acceptedTypeGroups: [
      XTypeGroup(
        label: appL10n.pictures,
        extensions: ['jpg', 'jpeg', 'png', 'webp', 'gif'],
        mimeTypes: ['image/*'],
        uniformTypeIdentifiers: ['public.image'],
      ),
    ],
  );
  if (f == null) return null;
  final bytes = await f.readAsBytes();
  final mime = (f.mimeType != null && f.mimeType!.startsWith('image/')) ? f.mimeType! : mimeOfName(f.name);
  return PickedAttachment(bytes: bytes, name: f.name, mime: mime);
}

/// Makes a group on one of the person's connected messengers. Returns the new chat as a row of the
/// Chats list, or null when none was made.
///
/// With [onCreateSpace] the form is also where a Decillion room is made (the first choice of "where"): one form for a room
/// and for a group on a network. The callback gets the name and does the creating; the page then closes with no chat.
Future<ChatSummary?> promptNewGroup(
  BuildContext context, {
  AvatarPicker? pickPicture,
  Future<bool> Function(String name)? onCreateSpace,
}) async {
  final repo = context.read(messengersProvider);
  final api = context.read(messengerApiProvider);
  if (repo == null || api == null) return null;
  await repo.refreshPlatforms();
  if (!context.mounted) return null;
  // Only a network whose bridge says it can create a group is offered; asking is cheap (the gateway keeps the answer).
  final offers = <GroupOffer>[];
  await Future.wait([
    for (final p in repo.platforms.where((p) => p.logins.isNotEmpty))
      () async {
        try {
          final t = await api.groupTypes(p.id);
          if (t.canCreate) offers.add(GroupOffer(p, t));
        } catch (_) {}
      }(),
  ]);
  offers.sort((a, b) => a.platform.name.compareTo(b.platform.name));
  if (!context.mounted) return null;
  if (offers.isEmpty && onCreateSpace == null) {
    context.showMessage(context.l10n.noneOfYourConnectedMessengersCan2);
    return null;
  }
  final chat = await showAppForm<BridgedChat>(
    context,
    NewGroupForm(
      repo: repo,
      api: api,
      offers: offers,
      pickPicture: pickPicture ?? pickGroupPicture,
      onCreateSpace: onCreateSpace,
    ),
  );
  if (chat == null) return null;
  return summaryOfBridged(chat, imageUrl: api.mediaUrl(chat.avatar) ?? '');
}

/// A network that can make groups, with what its bridge says about them.
class GroupOffer {
  const GroupOffer(this.platform, this.types);
  final MessengerPlatform platform;
  final GroupTypes types;
}

/// "24 hours", "7 days": a disappearing-messages timer in words.
String timerLabel(int ms) => appDigits(_timerLabelText(ms));

String _timerLabelText(int ms) {
  final h = ms / 3600000;
  if (h < 1) return '${(ms / 60000).round()} minutes';
  if (h < 48) return '${h.round()} hour${h.round() == 1 ? '' : 's'}';
  final d = (h / 24).round();
  return '$d days';
}

class NewGroupForm extends StatefulWidget {
  const NewGroupForm({
    super.key,
    required this.repo,
    required this.api,
    required this.offers,
    required this.pickPicture,
    this.onCreateSpace,
  });
  final MessengerRepository repo;
  final MessengerApi api;
  final List<GroupOffer> offers;
  final AvatarPicker pickPicture;
  final Future<bool> Function(String name)? onCreateSpace;

  @override
  State<NewGroupForm> createState() => _NewGroupFormState();
}

class _NewGroupFormState extends State<NewGroupForm> {
  // Room first when this page can make one; the networks follow.
  late bool _decillion = widget.onCreateSpace != null;
  late GroupOffer _offer = widget.offers.isNotEmpty
      ? widget.offers.first
      : const GroupOffer(MessengerPlatform(id: '', name: '', state: '', support: ''), GroupTypes());
  late String _login = _offer.platform.logins.isEmpty ? '' : _offer.platform.logins.first.id;
  late GroupType _type = _offer.types.types.isEmpty ? const GroupType(id: '') : _offer.types.types.first;
  final _name = TextEditingController();
  final _topic = TextEditingController();
  final _username = TextEditingController();
  final List<PersonRef> _people = [];
  PickedAttachment? _picture;
  int _disappear = 0;
  bool _busy = false;
  String _error = '';

  @override
  void initState() {
    super.initState();
    for (final c in [_name, _topic, _username]) {
      c.addListener(() => setState(() {}));
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _topic.dispose();
    _username.dispose();
    super.dispose();
  }

  void _chooseNetwork(String id) => setState(() {
    _decillion = id == _decillionId;
    if (_decillion) return;
    _offer = widget.offers.firstWhere((o) => o.platform.id == id);
    _login = _offer.platform.logins.first.id;
    _type = _offer.types.types.first;
    _people.clear();
    _picture = null;
    _disappear = 0;
  });

  static const _decillionId = 'decillion';

  Future<void> _createSpace() async {
    final name = _name.text.trim();
    if (_busy || name.isEmpty) return;
    setState(() {
      _busy = true;
      _error = '';
    });
    try {
      if (await widget.onCreateSpace!(name) && mounted) Navigator.of(context).pop();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Why the form cannot be sent yet, in words; empty when it can.
  String get _problem {
    final n = _name.text.trim();
    final nr = _type.name;
    if (nr.required && n.isEmpty) return context.l10n.giveTheGroupAName;
    if (n.isNotEmpty && n.length < nr.minLength) return context.l10n.theNameNeedsAtLeastCharacters(nr.minLength);
    if (nr.maxLength > 0 && n.length > nr.maxLength) return context.l10n.theNameCanHaveCharactersAt(nr.maxLength);
    final pr = _type.participants;
    if (_people.length < pr.minLength) {
      return context.l10n.addAtLeast(pr.minLength, pr.minLength == 1 ? 'person' : 'people');
    }
    if (pr.required && _people.isEmpty) return context.l10n.addAtLeastOnePerson;
    if (pr.maxLength > 0 && _people.length > pr.maxLength) return context.l10n.aGroupHereCanHavePeople(pr.maxLength);
    final tr = _type.topic;
    if (tr.required && _topic.text.trim().isEmpty) return context.l10n.thisKindOfGroupNeedsA;
    if (tr.maxLength > 0 && _topic.text.trim().length > tr.maxLength) {
      return context.l10n.theTopicCanHaveCharactersAt(tr.maxLength);
    }
    if (_type.username.required && _username.text.trim().isEmpty) return context.l10n.thisKindOfGroupNeedsA2;
    if (_type.avatar.required && _picture == null) return context.l10n.thisKindOfGroupNeedsA3;
    return '';
  }

  Future<void> _addPeople() async {
    final picked = await showPeoplePicker(
      context,
      api: widget.api,
      platform: _offer.platform,
      login: _login,
      exclude: {for (final p in _people) p.id},
      title: context.l10n.addPeople,
      action: context.l10n.add2,
    );
    if (picked != null && mounted) setState(() => _people.addAll(picked));
  }

  Future<void> _pickPicture() async {
    final f = await widget.pickPicture();
    if (f == null || !mounted) return;
    if (f.bytes.length > 5 << 20) {
      setState(() => _error = appL10n.data('That picture is too large (5 MB at most).'));
      return;
    }
    setState(() {
      _picture = f;
      _error = '';
    });
  }

  Future<void> _create() async {
    if (_busy || _problem.isNotEmpty) return;
    setState(() {
      _busy = true;
      _error = '';
    });
    try {
      var mxc = '';
      if (_picture != null && _type.avatar.allowed) {
        mxc = await widget.api.uploadAvatar(_picture!.bytes, _picture!.mime);
      }
      final made = await widget.api.createGroup(
        platform: _offer.platform.id,
        login: _login,
        type: _type.id,
        name: _name.text.trim(),
        topic: _type.topic.allowed ? _topic.text.trim() : '',
        username: _type.username.allowed ? _username.text.trim() : '',
        avatarMxc: mxc,
        participants: [for (final p in _people) p.id],
        disappearMs: _type.disappear.allowed ? _disappear : 0,
      );
      final chat = await widget.repo.openCreated(made);
      if (!mounted) return;
      if (made.failed.isNotEmpty) {
        final names = {for (final p in _people) p.id: p.label};
        final lines = [
          for (final e in made.failed.entries)
            '${names[e.key] ?? e.key}: ${e.value.isEmpty ? 'could not be added' : e.value}',
        ];
        context.showMessage(context.l10n.theGroupWasMadeButNot(lines.join('\n')));
      }
      if (chat == null) {
        context.showMessage(context.l10n.theGroupWasMadeItWill);
        Navigator.of(context).pop();
        return;
      }
      Navigator.of(context).pop(chat);
    } on GatewayException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final type = _type;
    final problem = _problem;
    final withRoom = widget.onCreateSpace != null;
    final multiNet = widget.offers.length > 1 || withRoom;
    final title = withRoom ? context.l10n.newRoomOrGroup : context.l10n.newGroup;
    final where = multiNet
        ? AppChoiceField<String>(
            label: context.l10n.messenger,
            value: _decillion ? _decillionId : _offer.platform.id,
            choices: [
              if (withRoom) AppChoice(_decillionId, Brand.shown),
              for (final o in widget.offers) AppChoice(o.platform.id, o.platform.name),
            ],
            onChanged: _chooseNetwork,
          )
        : null;
    if (_decillion) {
      return AppFormFrame(
        title: title,
        submitKey: const ValueKey('create-room'),
        submit: context.l10n.create,
        busy: _busy,
        error: _error,
        onSubmit: _name.text.trim().isEmpty ? null : _createSpace,
        children: [
          ?where,
          AppTextField(
            key: const ValueKey('room-name'),
            label: context.l10n.roomName,
            controller: _name,
            autofocus: true,
            capitals: TextCapitalization.sentences,
            action: TextInputAction.done,
            onSubmitted: (_) => _createSpace(),
          ),
        ],
      );
    }
    return AppFormFrame(
      title: title,
      subtitle: _offer.platform.name,
      submitKey: const ValueKey('create-group'),
      submit: context.l10n.createGroupOn(_offer.platform.name),
      busy: _busy,
      // What is still missing shows once the person has started, so an empty form is not a row of complaints.
      error: _error.isNotEmpty
          ? _error
          : (problem.isNotEmpty && (_name.text.isNotEmpty || _people.isNotEmpty) ? problem : ''),
      onSubmit: problem.isNotEmpty ? null : _create,
      children: [
        ?where,
        if (_offer.platform.logins.length > 1)
          AppChoiceField<String>(
            label: context.l10n.account,
            value: _login,
            choices: [for (final l in _offer.platform.logins) AppChoice(l.id, l.label)],
            onChanged: (v) => setState(() {
              _login = v;
              _people.clear();
            }),
          ),
        if (_offer.types.types.length > 1)
          AppChoiceField<String>(
            label: context.l10n.kindOfGroup,
            value: type.id,
            choices: [
              for (final t in _offer.types.types) AppChoice(t.id, t.description.isEmpty ? t.id : t.description),
            ],
            onChanged: (v) => setState(() => _type = _offer.types.types.firstWhere((t) => t.id == v)),
          ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            if (type.avatar.allowed) ...[
              PicturePick(
                key: const ValueKey('group-picture'),
                size: 68,
                label: context.l10n.groupPicture,
                picture: _picture == null ? null : MemoryImage(Uint8List.fromList(_picture!.bytes)),
                onTap: _pickPicture,
                onClear: _picture == null ? null : () => setState(() => _picture = null),
              ),
              SizedBox(width: context.space(AppSpacing.md)),
            ],
            Expanded(
              child: AppTextField(
                key: const ValueKey('group-name'),
                label: type.name.required ? context.l10n.name : context.l10n.nameOptional,
                controller: _name,
                autofocus: true,
                capitals: TextCapitalization.sentences,
                maxLength: type.name.maxLength > 0 ? type.name.maxLength : null,
              ),
            ),
          ],
        ),
        if (type.topic.allowed)
          AppTextField(
            key: const ValueKey('group-topic'),
            label: type.topic.required ? context.l10n.topic : context.l10n.topicOptional,
            controller: _topic,
            maxLength: type.topic.maxLength > 0 ? type.topic.maxLength : null,
          ),
        if (type.username.allowed)
          AppTextField(
            key: const ValueKey('group-username'),
            label: type.username.required ? context.l10n.username : context.l10n.usernameOptional,
            controller: _username,
            maxLength: type.username.maxLength > 0 ? type.username.maxLength : null,
          ),
        if (type.disappear.allowed && type.disappear.timers.isNotEmpty)
          AppChoiceField<int>(
            label: context.l10n.disappearingMessages,
            value: _disappear,
            choices: [
              AppChoice(0, context.l10n.off),
              for (final t in type.disappear.timers) AppChoice(t, timerLabel(t)),
            ],
            onChanged: (v) => setState(() => _disappear = v),
          ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(child: AppFieldLabel(_peopleLabel(type.participants))),
                TextButton.icon(
                  key: const ValueKey('add-people'),
                  onPressed: _addPeople,
                  icon: Icon(AppIcons.userRoundPlus, size: context.iconSize(18)),
                  label: Text(context.l10n.add2),
                ),
              ],
            ),
            if (_people.isEmpty)
              Text(
                type.participants.allowed ? context.l10n.noOneYet : context.l10n.thisKindOfGroupStartsWith,
                style: AppRow.subtitleStyle(context),
              )
            else
              AppChips(
                children: [
                  for (final p in _people)
                    AppChip(
                      key: ValueKey('member-${p.id}'),
                      label: p.label,
                      onRemove: () => setState(() => _people.remove(p)),
                    ),
                ],
              ),
          ],
        ),
      ],
    );
  }

  String _peopleLabel(GroupFieldRule r) {
    final parts = <String>[];
    if (r.minLength > 0) parts.add(inLanguage('at least ${r.minLength}', 'دست‌کم ${appDigits('${r.minLength}')}'));
    if (r.maxLength > 0) parts.add(inLanguage('up to ${r.maxLength}', 'تا ${appDigits('${r.maxLength}')}'));
    return parts.isEmpty ? context.l10n.people : context.l10n.people2(parts.join(', '));
  }
}
