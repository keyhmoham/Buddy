import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/l10n/inline_text.dart';
import '../../../../core/l10n/l10n.dart';
import '../../../../core/l10n/when.dart';
import '../../../../design/tokens/app_icons.dart';
import '../../../../design/widgets/profile_parts.dart';
import '../../../../design/widgets/row_parts.dart';
import '../../../../domain/models/profile.dart';
import '../../../../shared/app_dependencies.dart';
import '../../../../shared/navigation/app_routes.dart';
import '../../../../shared/profile/profile_commands.dart';
import '../../../../shared/profile/profile_members.dart';
import '../../../../shared/profile/profile_page.dart';
import '../../../../shared/profile/profile_view.dart';
import '../../../../shared/widgets/avatar.dart';
import '../workspace_format.dart';
import 'room_profile_model.dart';

/// A room of a space.
class RoomProfilePage extends StatelessWidget {
  const RoomProfilePage({
    super.key,
    required this.dependencies,
    this.roomId = '',
    this.name = '',
    this.spaceId = '',
  });
  final AppDependencies dependencies;
  final String roomId;
  final String name;
  final String spaceId;

  @override
  Widget build(BuildContext context) => ProfilePage<RoomProfileModel>(
    create: () => RoomProfileModel(
      service: dependencies.service,
      roomId: roomId,
      name: name,
      spaceId: spaceId,
    ),
    view: _view,
  );

  ProfileView _view(BuildContext context, RoomProfileModel model) {
    final r = model.room!;
    return ProfileView(
      avatar: AppAvatar(
        r.name,
        size: profileAvatarSize,
        icon: AppIcons.messagesSquare,
      ),
      name: r.name,
      nameKey: const ValueKey('group-title'),
      status: [
        memberCount(context, r.memberCount),
        if (r.spaceName.isNotEmpty) r.spaceName,
      ].join(' · '),
      actions: [
        if (!r.amMember && r.spaceId.isNotEmpty)
          ProfileCommands.join(
            context,
            label: inlineText(context, 'Join room', 'پیوستن به اتاق'),
            done: false,
            onTap: model.busy ? null : () => _join(context, model),
          ),
        ProfileCommands.share(
          context,
          context.l10n.onBuddy2(context.l10n.room2, r.name),
          about: r.topic,
        ),
      ],
      modules: [
        ProfileModule(
          ProfilePlace.facts,
          ProfileFacts([
            (value: '${r.agentCount}', label: context.l10n.agents, onTap: null),
            (
              value: '${r.messageCount}',
              label: context.l10n.messages,
              onTap: null,
            ),
            (value: '${r.fileCount}', label: context.l10n.files, onTap: null),
          ]),
        ),
        ProfileModule(ProfilePlace.about, _about(context, r)),
        ProfileModule(
          ProfilePlace.posts,
          r.recentMessages.isEmpty
              ? ProfileNote(context.l10n.noMessagesYet2)
              : ProfileSection(
                  title: context.l10n.recentRoomActivity,
                  children: [
                    for (final m in r.recentMessages) _message(context, m),
                  ],
                ),
        ),
      ],
    );
  }

  Widget _about(BuildContext context, RoomProfile r) => ProfileSection(
    title: inlineText(context, 'About', 'درباره'),
    children: [
      if (r.topic.isNotEmpty)
        ProfileRow(
          key: const ValueKey('group-topic-text'),
          label: inlineText(context, 'Description', 'توضیحات'),
          value: r.topic,
        ),
      if (r.spaceId.isNotEmpty)
        ProfileRow(
          icon: AppIcons.hub,
          label: context.l10n.workspace,
          value: r.spaceName,
          onTap: () => unawaited(
            AppRoutes.current.openEntityProfile(
              context,
              dependencies,
              section: 'Spaces',
              title: r.spaceName,
              id: r.spaceId,
            ),
          ),
        ),
    ],
  );

  Widget _message(BuildContext context, Map<String, dynamic> m) {
    final handle = m['sender_handle'] as String? ?? '';
    final sender = handle.isNotEmpty
        ? '@$handle'
        : short(m['sender_id'] as String? ?? '?', 8);
    final body = m['body'] as String? ?? '';
    return AppRow(
      leading: AppAvatar(sender),
      title: sender,
      titleDirection: TextDirection.ltr,
      subtitle: Text(
        body,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        textDirection: scriptDirectionOf(body),
        style: AppRow.subtitleStyle(context),
      ),
      time: agoOf(context, DateTime.tryParse(m['created_at'] as String? ?? '')),
    );
  }

  Future<void> _join(BuildContext context, RoomProfileModel model) {
    final l10n = context.l10n, space = model.room!.spaceName;
    return context.change(model, () async {
      await model.join();
      return l10n.joined3(space);
    }, failed: l10n.actionFailed);
  }
}
