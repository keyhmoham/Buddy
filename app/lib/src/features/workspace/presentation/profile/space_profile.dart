import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/l10n/inline_text.dart';
import '../../../../core/l10n/l10n.dart';
import '../../../../design/theme/halo_ring_cache.dart';
import '../../../../design/tokens/app_icons.dart';
import '../../../../design/widgets/app_dialog.dart';
import '../../../../design/widgets/app_form.dart';
import '../../../../design/widgets/profile_parts.dart';
import '../../../../design/widgets/quiet_list.dart';
import '../../../../design/widgets/settings_kit.dart';
import '../../../../domain/models/profile.dart';
import '../../../../domain/models/space.dart';
import '../../../../shared/app_dependencies.dart';
import '../../../../shared/navigation/app_routes.dart';
import '../../../../shared/profile/profile_commands.dart';
import '../../../../shared/profile/profile_members.dart';
import '../../../../shared/profile/profile_page.dart';
import '../../../../shared/profile/profile_view.dart';
import '../../../../shared/widgets/avatar.dart';
import '../../../../shared/widgets/avatar_editor.dart';
import '../../../../shared/widgets/backend_action_ui.dart';
import '../../../../shared/widgets/bot_avatar.dart';
import '../../../conversation/presentation/widgets/new_room_dialog.dart';
import 'space_forms.dart';
import 'space_profile_model.dart';
import 'space_rooms.dart';
import 'space_usage.dart';

/// What the space's page returns when the person left or deleted it, so what
/// was open of it closes too.
const leftSpace = 'left';

/// A space: the same page for whoever looks at it, with what they may change.
/// It is also the space's settings.
class SpaceProfilePage extends StatelessWidget {
  const SpaceProfilePage({
    super.key,
    required this.dependencies,
    this.spaceId = '',
    this.name = '',
    this.onSearch,
    this.onChanged,
  });
  final AppDependencies dependencies;
  final String spaceId;
  final String name;

  /// Searches the space, where the page it was opened from can.
  final VoidCallback? onSearch;

  /// The space has another name, picture or room now.
  final ValueChanged<SpaceProfile>? onChanged;

  @override
  Widget build(BuildContext context) => ProfilePage<SpaceProfileModel>(
    create: () => SpaceProfileModel(
      service: dependencies.service,
      me: dependencies.sessionController.session?.accountId ?? '',
      spaceId: spaceId,
      name: name,
    ),
    view: _view,
  );

  ProfileView _view(BuildContext context, SpaceProfileModel model) {
    final s = model.space!;
    final idle = !model.busy;
    return ProfileView(
      avatar: AvatarEditor(
        service: dependencies.service,
        avatar: s.avatar,
        name: s.name,
        size: profileAvatarSize,
        subject: context.l10n.workspacePicture,
        enabled: model.canManage,
        onChanged: (file) async {
          await model.setAvatar(file);
          _tell(model);
        },
      ),
      name: s.name,
      nameKey: const ValueKey('group-title'),
      status: [
        memberCount(context, s.memberCount),
        s.public
            ? inlineText(context, 'public space', 'فضای عمومی')
            : inlineText(context, 'private space', 'فضای خصوصی'),
      ].join(' · '),
      actions: [
        if (!model.isMember)
          ProfileCommands.join(
            context,
            label: inlineText(context, 'Join space', 'پیوستن به فضا'),
            done: false,
            onTap: idle ? () => _join(context, model) : null,
          ),
        if (model.isMember && onSearch != null)
          ProfileCommands.search(context, onSearch),
        ...model.muteCommands(context),
        if (model.canManage)
          ProfileCommands.edit(
            context,
            idle ? () => _edit(context, model, s) : null,
          ),
        if (model.isMember)
          ProfileCommands.addPeople(
            context,
            idle ? () => _invite(context, model) : null,
          ),
        ProfileCommands.share(
          context,
          context.l10n.onBuddy2(context.l10n.workspace, s.name),
          about: s.description,
        ),
      ],
      menu: model.pinCommands(context),
      modules: [
        ProfileModule(
          ProfilePlace.facts,
          ProfileFacts([
            (value: '${s.roomCount}', label: context.l10n.rooms, onTap: null),
            (value: '${s.agentCount}', label: context.l10n.agents, onTap: null),
            (value: '${s.postCount}', label: context.l10n.posts, onTap: null),
            (value: '${s.fileCount}', label: context.l10n.files, onTap: null),
          ]),
        ),
        ProfileModule(ProfilePlace.about, _about(context, s)),
        ProfileModule(
          ProfilePlace.rooms,
          SpaceRooms(
            // Someone who is not in it gets their names only.
            rooms: model.isMember
                ? model.rooms
                : [
                    for (final r in s.rooms)
                      WorkspaceRoom(id: '', spaceId: s.id, name: r),
                  ],
            onOpen: model.isMember ? (r) => _openRoom(context, r) : null,
            onCreate: model.canManage && idle
                ? () => _addRoom(context, model)
                : null,
            onDelete: model.canManage && idle
                ? (r) => _deleteRoom(context, model, r)
                : null,
          ),
        ),
        if (model.members.isNotEmpty)
          ProfileModule(
            ProfilePlace.members,
            ProfileMembers(members: _members(context, model)),
          ),
        if (model.usage.isNotEmpty)
          ProfileModule(
            ProfilePlace.details,
            SpaceUsage(
              usage: model.usage,
              onSetBudget: model.canManage && idle
                  ? () => _setBudget(context, model)
                  : null,
            ),
          ),
        if (model.isMember)
          ProfileModule(ProfilePlace.leave, _leave(context, model, s)),
      ],
    );
  }

  Widget _about(BuildContext context, SpaceProfile s) => ProfileSection(
    title: inlineText(context, 'About', 'درباره'),
    children: [
      if (s.description.isNotEmpty)
        ProfileRow(
          key: const ValueKey('group-topic-text'),
          label: inlineText(context, 'Description', 'توضیحات'),
          value: s.description,
        ),
      if (s.ownerHandle.isNotEmpty)
        ProfileRow(
          icon: AppIcons.person,
          label: context.l10n.owner,
          value: '\u200E@${s.ownerHandle}',
          onTap: s.ownerId.isEmpty
              ? null
              : () => _openAccount(context, s.ownerId, s.ownerHandle),
        ),
    ],
  );

  /// Its people, then its agents.
  List<ProfileMember> _members(BuildContext context, SpaceProfileModel model) {
    final l10n = context.l10n;
    return [
      for (final m in model.members)
        if (m.isPerson)
          ProfileMember(
            id: m.id,
            name: '@${m.handle}',
            avatar: AppAvatar(
              m.handle,
              avatar: m.avatar,
              identity: HaloRingCache.person(m.id),
            ),
            me: m.id == model.me,
            role: switch (m.role) {
              'owner' => l10n.owner,
              'admin' => l10n.admin,
              'guest' => l10n.dataLoose('guest'),
              _ => '',
            },
            onTap: m.id == model.me
                ? null
                : () => _openAccount(context, m.id, m.handle),
            commands: model.canManage && !m.isOwner && m.id != model.me
                ? _memberCommands(context, model, m)
                : const [],
          ),
      for (final b in model.agents)
        ProfileMember(
          id: b.id,
          name: b.name,
          avatar: BotAvatar(bot: b, size: 44),
          role: l10n.agent,
          onTap: () => unawaited(
            AppRoutes.current.openEntityProfile(
              context,
              dependencies,
              section: 'Agents',
              title: b.name,
              id: b.id,
            ),
          ),
        ),
    ];
  }

  List<ProfileCommand> _memberCommands(
    BuildContext context,
    SpaceProfileModel model,
    SpaceMember m,
  ) {
    final l10n = context.l10n;
    final idle = !model.busy;
    return [
      for (final (role, icon, label) in [
        ('admin', AppIcons.shieldUser, l10n.setAsAdmin),
        ('member', AppIcons.person, l10n.setAsMember),
        ('guest', AppIcons.shieldOff, l10n.setAsGuest),
      ])
        if (role != m.role)
          ProfileCommand(
            id: 'member-role-$role',
            icon: icon,
            label: label,
            onTap: idle
                ? (_) => context.change(model, () async {
                    await model.setRole(m, role);
                    return l10n.roleUpdated;
                  }, failed: l10n.roleUpdateFailed)
                : null,
          ),
      ProfileCommand(
        id: 'member-remove',
        icon: AppIcons.userRoundMinus,
        label: l10n.removeFromWorkspace,
        danger: true,
        onTap: idle ? (_) => _removeMember(context, model, m) : null,
      ),
    ];
  }

  Widget _leave(BuildContext context, SpaceProfileModel model, SpaceProfile s) {
    final l10n = context.l10n;
    final owner = model.isOwner;
    return SettingsGroup(
      footer: owner
          ? l10n.deleteThisWorkspaceForeverAllRooms
          : l10n.leaveThisWorkspaceYouWillLose,
      children: [
        QuietTile(
          key: const ValueKey('leave-group'),
          icon: owner ? AppIcons.trash2 : AppIcons.logOut,
          label: owner ? l10n.deleteWorkspace : l10n.leaveWorkspace,
          danger: true,
          onTap: model.busy
              ? null
              : owner
              ? () => _exit(
                  context,
                  model,
                  title: l10n.delete(s.name),
                  message: l10n.thisPermanentlyDeletesTheWorkspaceIts,
                  action: l10n.deleteWorkspace,
                  change: model.delete,
                  done: l10n.wasDeleted(s.name),
                  failed: l10n.deleteFailed,
                )
              : () => _exit(
                  context,
                  model,
                  title: l10n.leave2(s.name),
                  message: l10n.youWillLoseAccessToThis,
                  action: l10n.leaveWorkspace,
                  change: model.leave,
                  done: l10n.youLeft(s.name),
                  failed: l10n.leaveFailed,
                ),
        ),
      ],
    );
  }

  // ── what can be done ─────────────────────────────────────────────────────

  void _tell(SpaceProfileModel model) => onChanged?.call(model.space!);

  void _openAccount(BuildContext context, String id, String handle) =>
      unawaited(
        AppRoutes.current.openAccountProfile(
          context,
          dependencies,
          accountId: id,
          handle: handle,
        ),
      );

  void _openRoom(BuildContext context, WorkspaceRoom room) => unawaited(
    AppRoutes.current.openEntityProfile(
      context,
      dependencies,
      section: 'Rooms',
      title: room.name,
      id: room.id,
    ),
  );

  Future<void> _join(BuildContext context, SpaceProfileModel model) {
    final l10n = context.l10n;
    return context.change(model, () async {
      await model.join();
      _tell(model);
      return l10n.joined2(model.space!.name);
    }, failed: l10n.actionFailed);
  }

  Future<void> _edit(
    BuildContext context,
    SpaceProfileModel model,
    SpaceProfile s,
  ) async {
    final edit = await showAppForm<SpaceEdit>(
      context,
      SpaceEditForm(space: s, isOwner: model.isOwner),
    );
    if (edit == null || !context.mounted) return;
    final l10n = context.l10n;
    await context.change(model, () async {
      await model.edit(
        name: edit.name,
        description: edit.description,
        public: edit.public,
      );
      _tell(model);
      return l10n.saved;
    }, failed: l10n.saveFailed);
  }

  Future<void> _invite(BuildContext context, SpaceProfileModel model) async {
    final who = await showAppForm<SpaceInvite>(
      context,
      SpaceInviteForm(service: dependencies.service),
    );
    if (who == null || !context.mounted) return;
    final l10n = context.l10n;
    await context.change(model, () async {
      await model.invite(who.account.id, who.role);
      return l10n.invitedTo(who.account.handle, model.space!.name);
    }, failed: l10n.inviteFailed);
  }

  Future<void> _addRoom(BuildContext context, SpaceProfileModel model) async {
    final room = await showAppDialog<NewRoom>(
      context: context,
      builder: (_) => const NewRoomDialog(),
    );
    if (room == null || !context.mounted) return;
    await context.change(model, () async {
      await model.addRoom(room);
      _tell(model);
      return null;
    }, failed: context.l10n.createRoomFailed);
  }

  Future<void> _deleteRoom(
    BuildContext context,
    SpaceProfileModel model,
    WorkspaceRoom room,
  ) async {
    final l10n = context.l10n;
    final sure = await confirmAppAction(
      context,
      icon: AppIcons.warning,
      title: l10n.delete5(room.name),
      message: l10n.thisDeletesTheRoomAndIts,
      action: l10n.deleteRoom,
      destructive: true,
    );
    if (!sure || !context.mounted) return;
    await context.change(model, () async {
      await model.deleteRoom(room);
      _tell(model);
      return l10n.roomDeleted;
    }, failed: l10n.deleteFailed);
  }

  Future<void> _removeMember(
    BuildContext context,
    SpaceProfileModel model,
    SpaceMember m,
  ) async {
    final l10n = context.l10n;
    final sure = await confirmAppAction(
      context,
      icon: AppIcons.warning,
      title: l10n.remove4(m.handle),
      message: l10n.theyWillLoseAccessToAnd(model.space!.name),
      action: l10n.removeMember,
      destructive: true,
    );
    if (!sure || !context.mounted) return;
    await context.change(model, () async {
      await model.remove(m);
      return l10n.removed(m.handle);
    }, failed: l10n.removeFailed);
  }

  Future<void> _setBudget(BuildContext context, SpaceProfileModel model) async {
    final l10n = context.l10n;
    final body = await showBackendActionForm(
      context,
      namespace: 'finance',
      action: 'budget_set',
      initialBody: {'space': model.space!.id, 'cap': 0},
    );
    if (body == null || !context.mounted) return;
    await context.change(model, () async {
      await model.setBudget(body);
      return l10n.budgetSaved2;
    }, failed: l10n.budgetFailed);
  }

  /// Leaves or deletes the space, then closes the page.
  Future<void> _exit(
    BuildContext context,
    SpaceProfileModel model, {
    required String title,
    required String message,
    required String action,
    required Future<void> Function() change,
    required String done,
    required String Function(Object) failed,
  }) async {
    final sure = await confirmAppAction(
      context,
      icon: AppIcons.warning,
      title: title,
      message: message,
      action: action,
      destructive: true,
    );
    if (!sure || !context.mounted) return;
    final gone = await context.change(model, () async {
      await change();
      return done;
    }, failed: failed);
    if (gone && context.mounted) Navigator.of(context).pop(leftSpace);
  }
}
