import 'package:flutter/material.dart';

import '../../../core/l10n/inline_text.dart' show inlineText;
import '../../../core/l10n/l10n.dart';
import '../../../core/l10n/when.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/widgets/page_parts.dart';
import '../../../design/widgets/page_tiles.dart';
import '../../../design/widgets/profile_parts.dart';
import '../../../design/widgets/row_parts.dart';
import '../../../design/widgets/sky_ui.dart';
import '../../../domain/models/post.dart';
import '../../../domain/models/profile.dart';
import '../../../shared/app_dependencies.dart';
import '../../../shared/rich_text/rich_post_content.dart';
import 'workspace_format.dart';
import 'workspace_profile.dart';

/// A few numbers side by side, each over what it counts.
class FactsRow extends StatelessWidget {
  const FactsRow(this.facts);
  final List<(String, String, VoidCallback?)> facts;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      for (final (value, label, onTap) in facts)
        Expanded(
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: context.insets(const EdgeInsets.symmetric(vertical: 12)),
              child: Column(
                children: [
                  Text(
                    localDigits(context, appL10n.data(value)),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  Text(
                    appL10n.data(label),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppRow.subtitleStyle(context),
                  ),
                ],
              ),
            ),
          ),
        ),
    ],
  );
}

class _EmptyNote extends StatelessWidget {
  const _EmptyNote(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => SizedBox(
    height: context.metrics.row,
    child: Center(child: Text(text, style: AppRow.subtitleStyle(context))),
  );
}

class PersonProfileDetail extends StatelessWidget {
  const PersonProfileDetail({
    required this.user,
    required this.posts,
    this.dependencies,
  });
  final UserProfile user;
  final List<SocialPost> posts;
  final AppDependencies? dependencies;
  @override
  Widget build(BuildContext context) => ProfileSection(
    title: context.l10n.recentPosts,
    children: [
      if (posts.isEmpty) _EmptyNote(context.l10n.noPostsYet2),
      for (final p in posts.take(5))
        Padding(
          padding: context.insets(const EdgeInsets.all(12)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              RichPostContent(
                p.body,
                headers: dependencies?.service.authHeaders() ?? const {},
                resolveUrl: dependencies?.service.resolveContentUrl,
              ),
              SizedBox(height: context.space(4)),
              Text(
                agoOf(context, p.createdAt),
                style: AppRow.subtitleStyle(context),
              ),
            ],
          ),
        ),
    ],
  );
}

/// The detail of an agent or an app (tool): both are bots on a VM.
class BotProfileDetail extends StatelessWidget {
  const BotProfileDetail({required this.bot, this.dependencies});
  final BotProfile bot;
  final AppDependencies? dependencies;
  @override
  Widget build(BuildContext context) {
    final deps = dependencies;
    final cpu = bot.resources['cpu'] as num?;
    final ram = bot.resources['memory_mb'] as num?;
    final disk = bot.resources['disk_mb'] as num?;
    final costPerMinute = bot.cost['per_minute'] as num?;
    final category = bot.listing['category'] as String? ?? '';
    Widget row(IconData icon, String label, String value) => ProfileRow(
      icon: icon,
      label: label,
      value: localDigits(context, value),
      copy: false,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ProfileSection(
          title: context.l10n.runtime,
          children: [
            if (bot.vmType.isNotEmpty)
              row(AppIcons.activity, 'VM', bot.vmType.toUpperCase()),
            row(
              AppIcons.layoutGrid,
              context.l10n.frontend,
              bot.hasFrontend ? 'Elpian' : appL10n.data('None'),
            ),
            if (bot.imageRef.isNotEmpty)
              ProfileRow(
                icon: AppIcons.layers,
                label: context.l10n.image,
                value: bot.imageRef,
              ),
            if (cpu != null) row(AppIcons.brain, 'CPU', '$cpu vCPU'),
            if (ram != null) row(AppIcons.brain, 'RAM', '$ram MB'),
            if (disk != null)
              row(AppIcons.brain, context.l10n.disk, '$disk MB'),
          ],
        ),
        ProfileSection(
          title: context.l10n.usage,
          children: [
            row(AppIcons.chartColumn, context.l10n.tokens, '${bot.tokens}'),
            if (costPerMinute != null)
              row(
                AppIcons.wallet,
                inlineText(context, 'Cost per minute', 'هزینه‌ی هر دقیقه'),
                '$costPerMinute',
              ),
          ],
        ),
        if (bot.listing.isNotEmpty)
          ProfileSection(
            title: context.l10n.marketplace,
            children: [
              row(
                AppIcons.store,
                context.l10n.price,
                bot.price == 0 ? appL10n.data('Free') : '${bot.price}',
              ),
              if (category.isNotEmpty)
                row(
                  AppIcons.shapes,
                  context.l10n.category,
                  appL10n.dataLoose(category),
                ),
            ],
          ),
        if (bot.entities.isNotEmpty)
          ProfileSection(
            title: context.l10n.entities,
            children: [
              Padding(
                padding: context.insets(const EdgeInsets.symmetric(vertical: 12)),
                child: Wrap(
                  spacing: context.space(8),
                  runSpacing: context.space(8),
                  children: [
                    for (final key in bot.entities) SoftMetaChip(label: key),
                  ],
                ),
              ),
            ],
          ),
        if (bot.ownerHandle.isNotEmpty)
          ProfileSection(
            children: [
              ProfileRow(
                icon: AppIcons.person,
                label: context.l10n.owner,
                value: '@${bot.ownerHandle}',
                onTap: deps == null || bot.ownerId.isEmpty
                    ? null
                    : () => showAccountProfile(
                        context,
                        deps,
                        accountId: bot.ownerId,
                        handle: bot.ownerHandle,
                      ),
              ),
            ],
          ),
      ],
    );
  }
}

class WorkspaceProfileDetail extends StatelessWidget {
  const WorkspaceProfileDetail({required this.space, this.dependencies});
  final SpaceProfile space;
  final AppDependencies? dependencies;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      ProfileSection(
        title: context.l10n.community,
        children: [
          FactsRow([
            ('${space.agentCount}', context.l10n.agents, null),
            ('${space.fileCount}', context.l10n.files, null),
          ]),
        ],
      ),
      ProfileSection(
        title: context.l10n.rooms,
        children: [
          if (space.rooms.isEmpty) _EmptyNote(context.l10n.noRoomsYet),
          for (final r in space.rooms)
            AppRow(
              leading: const IconTile(AppIcons.messagesSquare),
              title: r,
              titleDirection: scriptDirectionOf(r),
              end: const RowArrow(),
              onTap: () => openEntityProfile(
                context,
                'Rooms',
                r,
                dependencies,
                space.id,
              ),
            ),
        ],
      ),
    ],
  );
}

class RoomProfileDetail extends StatelessWidget {
  const RoomProfileDetail({required this.room, this.dependencies});
  final RoomProfile room;
  final AppDependencies? dependencies;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      ProfileSection(
        children: [
          ProfileRow(
            icon: AppIcons.hub,
            label: context.l10n.workspace,
            value: room.spaceName.isEmpty ? '—' : room.spaceName,
            copy: false,
            onTap: room.spaceId.isEmpty
                ? null
                : () => openEntityProfile(
                    context,
                    'Workspaces',
                    room.spaceName,
                    dependencies,
                    '',
                    room.spaceId,
                  ),
          ),
          ProfileRow(
            icon: AppIcons.folders,
            label: context.l10n.files,
            value: localDigits(context, '${room.fileCount}'),
            copy: false,
          ),
        ],
      ),
      ProfileSection(
        title: context.l10n.recentRoomActivity,
        children: [
          if (room.recentMessages.isEmpty)
            _EmptyNote(context.l10n.noMessagesYet2),
          for (final m in room.recentMessages)
            AppRow(
              leading: LetterTile(_sender(m)),
              title: _sender(m),
              titleDirection: TextDirection.ltr,
              subtitle: Text(
                m['body'] as String? ?? '',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textDirection: scriptDirectionOf(m['body'] as String? ?? ''),
                style: AppRow.subtitleStyle(context),
              ),
              time: agoOf(
                context,
                DateTime.tryParse(m['created_at'] as String? ?? ''),
              ),
            ),
        ],
      ),
    ],
  );

  static String _sender(Map<String, dynamic> m) {
    final handle = m['sender_handle'] as String? ?? '';
    return handle.isNotEmpty
        ? '@$handle'
        : short(m['sender_id'] as String? ?? '?', 8);
  }
}
