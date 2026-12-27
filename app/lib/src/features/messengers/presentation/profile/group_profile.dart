import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/l10n/inline_text.dart';
import '../../../../core/l10n/l10n.dart';
import '../../../../data/repositories/messenger_repository.dart';
import '../../../../data/services/messenger_api.dart';
import '../../../../design/tokens/app_icons.dart';
import '../../../../design/widgets/app_form.dart';
import '../../../../design/widgets/page_metrics.dart';
import '../../../../design/widgets/quiet_list.dart';
import '../../../../design/widgets/settings_kit.dart';
import '../../../../domain/models/messenger_group.dart';
import '../../../../shared/profile/profile_commands.dart';
import '../../../../shared/profile/profile_members.dart';
import '../../../../shared/profile/profile_page.dart';
import '../../../../shared/profile/profile_view.dart';
import '../groups/new_group_page.dart' show AvatarPicker, pickGroupPicture;
import '../groups/people_picker.dart';
import '../row_avatar.dart';
import 'chat_profile_parts.dart';
import 'group_edit_form.dart';
import 'group_profile_model.dart';
import 'person_profile.dart';
import 'profile_words.dart';
import 'shared_media.dart';

/// What the group page returns when the person left the group, so the chat under it closes too.
const leftGroup = 'left';

/// A group or channel of a messenger. Nothing is offered that the person cannot do; a change goes to the network and
/// the page says what the network answered.
class GroupProfilePage extends StatelessWidget {
  const GroupProfilePage({
    super.key,
    required this.repo,
    required this.api,
    required this.chatId,
    this.pickPicture = pickGroupPicture,
    this.onMessage,
  });
  final MessengerRepository repo;
  final MessengerApi api;
  final String chatId;
  final AvatarPicker pickPicture;

  /// Opens the direct chat a member's profile made ("Message").
  final OpenDirect? onMessage;

  @override
  Widget build(BuildContext context) => ProfilePage<GroupProfileModel>(
    create: () => GroupProfileModel(repo: repo, api: api, chatId: chatId),
    view: _view,
  );

  String _network(BuildContext context, GroupProfileModel model) => model.platform?.name ?? context.l10n.theNetwork;

  ProfileView _view(BuildContext context, GroupProfileModel model) {
    final g = model.group!, p = model.profile, chat = model.chat;
    final rich = p?.rich ?? false;
    final idle = !model.busy;
    final network = _network(context, model);
    final avatar = p?.avatar ?? '';
    return ProfileView(
      avatar: RowAvatar(
        name: g.name,
        url: api.mediaUrl(avatar.isEmpty ? g.avatar : avatar) ?? api.mediaUrl(chat?.avatar ?? ''),
        network: chat?.platform ?? '',
        size: profileAvatarSize,
      ),
      name: g.name,
      nameKey: const ValueKey('group-title'),
      status: [?_count(context, model), network].join(' · '),
      verified: p?.verified ?? false,
      warning: (p?.warning ?? '').isEmpty ? '' : warningText(context, p!.warning),
      actions: [
        if (chat != null) ...[model.searchCommand(context), model.muteCommand(context)],
        if (g.can.edit) ProfileCommands.edit(context, idle ? () => _edit(context, model, g) : null),
        if (g.can.invite) ProfileCommands.addPeople(context, idle ? () => _add(context, model, g) : null),
      ],
      menu: [if (chat != null) model.pinCommand(context)],
      modules: [
        if (rich) ...model.about(context),
        if (!rich && g.topic.isNotEmpty)
          ProfileModule(
            ProfilePlace.about,
            ProfileSection(
              title: inlineText(context, 'About', 'درباره'),
              children: [
                ProfileRow(
                  key: const ValueKey('group-topic-text'),
                  label: inlineText(context, 'Description', 'توضیحات'),
                  value: g.topic,
                ),
              ],
            ),
          ),
        if (chat != null) ProfileModule(ProfilePlace.media, SharedMedia(api: api, chat: chat)),
        if (g.members.isNotEmpty) ProfileModule(ProfilePlace.members, _members(context, model, g)),
        if (!rich && p != null)
          ProfileModule(
            ProfilePlace.note,
            ProfileNote(
              inlineText(
                context,
                '$network shares only the name, picture and topic of a group here.',
                '$network فقط نام، تصویر و موضوع گروه را می‌دهد.',
              ),
              key: const ValueKey('profile-thin'),
            ),
          ),
        if (g.can.leave)
          ProfileModule(
            ProfilePlace.leave,
            SettingsGroup(
              children: [
                QuietTile(
                  key: const ValueKey('leave-group'),
                  icon: AppIcons.logOut,
                  label: context.l10n.leaveGroup,
                  danger: true,
                  onTap: idle ? () => _leave(context, model, g) : null,
                ),
              ],
            ),
          ),
      ],
    );
  }

  /// How many are in it, and how many of them are here now; null when the
  /// network does not tell.
  String? _count(BuildContext context, GroupProfileModel model) {
    final p = model.profile;
    final joined = model.group!.members.where((m) => !m.pending).length;
    final count = p != null && p.members > 0 ? p.members : joined;
    if (count == 0) return null;
    final noun = (p?.rich ?? false) && p!.isChannel
        ? inlineText(context, count == 1 ? 'subscriber' : 'subscribers', 'مشترک')
        : inlineText(context, count == 1 ? 'member' : 'members', 'عضو');
    final online = p != null && p.online > 0 ? inlineText(context, ', ${p.online} online', '، ${p.online} آنلاین') : '';
    return localDigits(context, '$count $noun$online');
  }

  Widget _members(BuildContext context, GroupProfileModel model, GroupDetails g) {
    final searching = model.search.text.trim().isNotEmpty;
    final shown = model.members;
    final waits = model.canAsk && !model.asked;
    return ProfileMembers(
      members: [for (final m in shown) _member(context, model, m)],
      search: model.searchable ? model.search : null,
      onSearch: (_) => model.searchChanged(),
      onSubmit: () => unawaited(model.ask()),
      searching: model.finding,
      note: model.findError.isNotEmpty
          ? model.findError
          : searching
          ? (model.finding || shown.isNotEmpty || waits
                ? ''
                : inlineText(context, 'No member with that name.', 'عضوی با این نام نیست.'))
          : g.partial
          ? inlineText(
              context,
              'Only ${g.members.length} members are listed here. Search to find the others.',
              'اینجا فقط ${g.members.length} عضو دیده می‌شود. برای یافتن بقیه جستجو کنید.',
            )
          : '',
      more: !model.asked
          ? inlineText(context, 'Search all members', 'جستجو در همه‌ی اعضا')
          : model.findError.isNotEmpty
          ? context.l10n.tryAgain
          : inlineText(context, 'Show more', 'بیشتر'),
      onMore: !model.finding && searching && model.canAsk && (waits || model.hasMore || model.findError.isNotEmpty)
          ? () => unawaited(model.ask())
          : null,
    );
  }

  ProfileMember _member(BuildContext context, GroupProfileModel model, GroupMember m) {
    final idle = !model.busy;
    return ProfileMember(
      id: m.id,
      name: m.name,
      avatar: RowAvatar(name: m.name, url: m.avatar.isEmpty ? null : api.mediaUrl(m.avatar)),
      me: m.me,
      pending: m.pending,
      role: m.admin ? context.l10n.admin : '',
      onTap: m.me
          ? null
          : () => unawaited(
              openProfile<void>(
                context,
                (_) => PersonProfilePage(repo: repo, api: api, chatId: chatId, userId: m.id, onMessage: onMessage),
              ),
            ),
      commands: [
        if (m.canSetRole)
          ProfileCommand(
            id: 'member-role',
            icon: m.admin ? AppIcons.shieldOff : AppIcons.shieldUser,
            label: m.admin ? context.l10n.removeAsAdmin : context.l10n.makeAdmin,
            onTap: idle
                ? (_) => _apply(
                    context,
                    model,
                    () => model.setAdmin(m, !m.admin),
                    done: m.admin ? context.l10n.isNoLongerAnAdmin(m.name) : context.l10n.isAnAdminNow(m.name),
                  )
                : null,
          ),
        if (m.canRemove)
          ProfileCommand(
            id: 'member-remove',
            icon: AppIcons.userRoundMinus,
            label: m.pending ? context.l10n.cancelInvitation : context.l10n.removeFromGroup,
            danger: true,
            onTap: idle ? (_) => _remove(context, model, m) : null,
          ),
      ],
    );
  }

  /// Runs a change, then says what the network answered.
  Future<bool> _apply(
    BuildContext context,
    GroupProfileModel model,
    Future<GroupOutcome> Function() change, {
    required String done,
  }) {
    final waiting = context.l10n.sentHasNotConfirmedItYet(_network(context, model));
    return context.change(model, () async => (await change()).pending ? waiting : done);
  }

  Future<void> _edit(BuildContext context, GroupProfileModel model, GroupDetails g) async {
    final edit = await showAppForm<GroupEdit>(context, GroupEditForm(group: g, pick: pickPicture));
    if (edit == null || !context.mounted) return;
    await _apply(
      context,
      model,
      () => model.edit(name: edit.name, topic: edit.topic, picture: edit.picture),
      done: context.l10n.saved,
    );
  }

  Future<void> _add(BuildContext context, GroupProfileModel model, GroupDetails g) async {
    final platform = model.platform, chat = model.chat;
    if (platform == null || chat == null) return;
    final l10n = context.l10n;
    final picked = await showPeoplePicker(
      context,
      api: api,
      platform: platform,
      login: chat.loginId,
      exclude: {for (final m in g.members) m.id},
      title: l10n.addPeople,
      action: l10n.add2,
      needMxid: true,
    );
    if (picked == null || picked.isEmpty || !context.mounted) return;
    await context.change(model, () async {
      final (:added, :pending) = await model.add(picked);
      if (pending) return l10n.sentHasNotConfirmedItYet(platform.name);
      return switch (added) {
        0 => null,
        1 => l10n.added(picked.first.label),
        _ => l10n.addedPeople(added),
      };
    });
  }

  Future<void> _remove(BuildContext context, GroupProfileModel model, GroupMember m) async {
    final l10n = context.l10n;
    final ok = await confirmAppAction(
      context,
      icon: AppIcons.userRoundMinus,
      title: l10n.remove3(m.name),
      message: l10n.theyWillBeTakenOutOf(_network(context, model)),
      action: l10n.remove,
      destructive: false,
    );
    if (ok && context.mounted) await _apply(context, model, () => model.remove(m), done: l10n.wasRemoved(m.name));
  }

  Future<void> _leave(BuildContext context, GroupProfileModel model, GroupDetails g) async {
    final l10n = context.l10n, network = _network(context, model);
    final ok = await confirmAppAction(
      context,
      icon: AppIcons.logOut,
      title: l10n.leave2(g.name),
      message: l10n.youWillLeaveTheGroupOn(network),
      action: l10n.leave,
      destructive: false,
    );
    if (!ok || !context.mounted) return;
    var left = false;
    await context.change(model, () async {
      left = !(await model.leave()).pending;
      return left ? l10n.youLeft(g.name) : l10n.sentHasNotConfirmedThatYou(network);
    });
    if (left && context.mounted) Navigator.of(context).pop(leftGroup);
  }
}
