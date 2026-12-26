import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/l10n/inline_text.dart';
import '../../../../core/l10n/l10n.dart';
import '../../../../design/theme/halo_ring_cache.dart';
import '../../../../design/tokens/app_icons.dart';
import '../../../../design/widgets/docked_panel.dart';
import '../../../../design/widgets/page_app_bar.dart';
import '../../../../design/widgets/page_metrics.dart';
import '../../../../design/widgets/page_parts.dart';
import '../../../../design/widgets/profile_parts.dart';
import '../../../../design/widgets/row_parts.dart';
import '../../../../design/widgets/skeleton.dart';
import '../../../../domain/models/bot.dart';
import '../../../../shared/app_dependencies.dart';
import '../../../../shared/profile/profile_commands.dart';
import '../../../../shared/profile/profile_page.dart';
import '../../../../shared/profile/profile_view.dart';
import '../../../../shared/widgets/avatar.dart';
import '../../../posts/presentation/author_posts.dart';
import 'account_profile_model.dart';
import 'direct_chat.dart';

/// A person of Decillion.
class AccountProfilePage extends StatelessWidget {
  const AccountProfilePage({
    super.key,
    required this.dependencies,
    this.accountId = '',
    this.handle = '',
  });
  final AppDependencies dependencies;
  final String accountId;
  final String handle;

  @override
  Widget build(BuildContext context) => ProfilePage<AccountProfileModel>(
    create: () => AccountProfileModel(
      service: dependencies.service,
      me: dependencies.sessionController.session?.accountId ?? '',
      accountId: accountId,
      handle: handle,
    ),
    view: _view,
  );

  ProfileView _view(BuildContext context, AccountProfileModel model) {
    final u = model.user!;
    final idle = !model.busy;
    return ProfileView(
      avatar: AppAvatar(
        u.name,
        size: profileAvatarSize,
        avatar: u.avatar,
        identity: HaloRingCache.person(u.id),
      ),
      name: u.name,
      status: [
        '\u200E@${u.handle}',
        if (u.kind != 'user') context.l10n.dataLoose(u.kind),
        if (u.status != 'active') context.l10n.dataLoose(u.status),
      ].join(' · '),
      actions: [
        if (!model.isMe) ...[
          ProfileCommands.message(
            context,
            idle
                ? () => messageFromProfile(context, model, dependencies, u.id)
                : null,
          ),
          ProfileCommands.join(
            context,
            label: u.amFollowing
                ? inlineText(context, 'Following', 'دنبال می‌کنید')
                : inlineText(context, 'Follow', 'دنبال کردن'),
            done: u.amFollowing,
            onTap: idle ? () => _follow(context, model) : null,
          ),
        ],
        ...model.muteCommands(context),
        ProfileCommands.share(
          context,
          context.l10n.onBuddy(u.name, u.handle),
          about: u.bio,
        ),
      ],
      menu: [
        ...model.pinCommands(context),
        ProfileCommands.copyName(context, u.handle),
      ],
      modules: [
        ProfileModule(
          ProfilePlace.facts,
          ProfileFacts([
            (
              value: '${u.followers}',
              label: context.l10n.followers,
              onTap: () => _accounts(context, u.id, following: false),
            ),
            (
              value: '${u.following}',
              label: context.l10n.following2,
              onTap: () => _accounts(context, u.id, following: true),
            ),
            (
              value: '${model.posts?.length ?? '–'}',
              label: context.l10n.posts,
              onTap: null,
            ),
          ]),
        ),
        if (u.bio.isNotEmpty)
          ProfileModule(
            ProfilePlace.about,
            ProfileSection(
              title: inlineText(context, 'About', 'درباره'),
              children: [
                ProfileRow(
                  key: const ValueKey('profile-about'),
                  label: context.l10n.bio,
                  value: u.bio,
                ),
              ],
            ),
          ),
        ProfileModule(
          ProfilePlace.posts,
          AuthorPostList(
            model: model,
            dependencies: dependencies,
            title: context.l10n.recentPosts,
            none: context.l10n.noPostsYet2,
          ),
        ),
      ],
    );
  }

  Future<void> _follow(BuildContext context, AccountProfileModel model) {
    final l10n = context.l10n, u = model.user!;
    return context.change(model, () async {
      await model.follow(!u.amFollowing);
      return u.amFollowing ? l10n.unfollowed(u.handle) : l10n.following(u.handle);
    }, failed: l10n.actionFailed);
  }

  void _accounts(
    BuildContext context,
    String accountId, {
    required bool following,
  }) => unawaited(
    showPageOrDock<void>(
      context,
      (_) => _AccountList(
        dependencies: dependencies,
        title: following ? context.l10n.following2 : context.l10n.followers,
        accounts: following
            ? dependencies.service.fetchFollowing(accountId: accountId)
            : dependencies.service.fetchFollowers(accountId: accountId),
      ),
    ),
  );
}

/// Who follows someone, or whom they follow.
class _AccountList extends StatelessWidget {
  const _AccountList({
    required this.dependencies,
    required this.title,
    required this.accounts,
  });
  final AppDependencies dependencies;
  final String title;
  final Future<List<AccountSummary>> accounts;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: PageAppBar(title: Text(title)),
    body: FutureBuilder(
      future: accounts,
      builder: (context, read) => ListView(
        padding: EdgeInsets.symmetric(horizontal: context.metrics.gutter),
        children: [
          switch (read.data) {
            null when !read.hasError => const SkeletonList(itemCount: 4),
            null || [] => NothingHere(
              icon: AppIcons.usersRound,
              title: context.l10n.noneYet,
            ),
            final list => ListCard(
              children: [
                for (final a in list)
                  AppRow(
                    leading: AppAvatar(
                      a.handle,
                      avatar: a.avatar,
                      identity: HaloRingCache.person(a.id),
                    ),
                    title: '@${a.handle}',
                    titleDirection: TextDirection.ltr,
                    end: const RowArrow(),
                    onTap: () => openProfile<void>(
                      context,
                      (_) => AccountProfilePage(
                        dependencies: dependencies,
                        accountId: a.id,
                        handle: a.handle,
                      ),
                    ),
                  ),
              ],
            ),
          },
        ],
      ),
    ),
  );
}
