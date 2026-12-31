import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/l10n/inline_text.dart';
import '../../../../core/l10n/l10n.dart';
import '../../../../data/providers.dart';
import '../../../../data/repositories/chats.dart';
import '../../../../design/theme/halo_ring_cache.dart';
import '../../../../design/tokens/app_icons.dart';
import '../../../../design/widgets/page_app_bar.dart';
import '../../../../design/widgets/page_metrics.dart';
import '../../../../design/widgets/page_parts.dart';
import '../../../../design/widgets/profile_parts.dart';
import '../../../../design/widgets/row_parts.dart';
import '../../../../design/widgets/skeleton.dart';
import '../../../../shared/navigation/app_paths.dart';
import '../../../../shared/navigation/app_routes.dart';
import '../../../../shared/profile/profile_commands.dart';
import '../../../../shared/profile/profile_page.dart';
import '../../../../shared/profile/profile_view.dart';
import '../../../../shared/widgets/avatar.dart';
import '../../../posts/presentation/author_posts.dart';
import '../../data/account_follows.dart';
import 'account_profile_model.dart';
import 'direct_chat.dart';
import 'listed_chat.dart';

/// A person of Decillion.
class AccountProfilePage extends ConsumerWidget {
  const AccountProfilePage({super.key, this.accountId = '', this.handle = ''});
  final String accountId;
  final String handle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Its commands follow the reader's chat with it.
    ref.watch(chatsProvider);
    return ProfilePage<AccountProfileModel>(
      create: () => AccountProfileModel(
        service: ref.read(tootiServiceProvider),
        me: ref.read(sessionProvider).session?.accountId ?? '',
        accountId: accountId,
        handle: handle,
      ),
      view: (context, model) => _view(context, ref, model),
    );
  }

  ProfileView _view(BuildContext context, WidgetRef ref, AccountProfileModel model) {
    final u = model.user!;
    final idle = !model.busy;
    final own = listedChatCommands(context, ref, model, u.id);
    return ProfileView(
      avatar: AppAvatar(u.name, size: profileAvatarSize, avatar: u.avatar, identity: HaloRingCache.person(u.id)),
      name: u.name,
      status: [
        atName(u.handle),
        if (u.kind != 'user') context.l10n.dataLoose(u.kind),
        if (u.status != 'active') context.l10n.dataLoose(u.status),
      ].join(' · '),
      actions: [
        if (!model.isMe) ...[
          ProfileCommands.message(context, idle ? () => messageFromProfile(context, model, u.id) : null),
          ProfileCommands.join(
            context,
            label: u.amFollowing
                ? inlineText(context, 'Following', 'دنبال می‌کنید')
                : inlineText(context, 'Follow', 'دنبال کردن'),
            done: u.amFollowing,
            onTap: idle ? () => _follow(context, model) : null,
          ),
        ],
        ...own.mute,
        ProfileCommands.share(context, context.l10n.onTooti(u.name, u.handle), about: u.bio),
      ],
      menu: [...own.pin, ProfileCommands.copyName(context, u.handle)],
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
            (value: '${model.posts?.length ?? '–'}', label: context.l10n.posts, onTap: null),
          ]),
        ),
        if (u.bio.isNotEmpty)
          ProfileModule(
            ProfilePlace.about,
            ProfileSection(
              title: inlineText(context, 'About', 'درباره'),
              children: [ProfileRow(key: const ValueKey('profile-about'), label: context.l10n.bio, value: u.bio)],
            ),
          ),
        ProfileModule(
          ProfilePlace.posts,
          AuthorPostList(model: model, title: context.l10n.recentPosts, none: context.l10n.noPostsYet2),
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

  void _accounts(BuildContext context, String accountId, {required bool following}) =>
      unawaited(AppRoutes.current.open(context, AppPaths.follows(accountId, following: following)));
}

/// Who follows someone, or whom they follow.
class AccountFollows extends ConsumerWidget {
  const AccountFollows({super.key, required this.accountId, required this.following});
  final String accountId;
  final bool following;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: PageAppBar(title: Text(following ? context.l10n.following2 : context.l10n.followers)),
    body: ListView(
      padding: EdgeInsets.symmetric(horizontal: context.metrics.gutter),
      children: [
        switch (ref.watch(followsProvider((account: accountId, following: following)))) {
          AsyncLoading() => const SkeletonList(itemCount: 4),
          AsyncError() || AsyncData(value: []) => NothingHere(icon: AppIcons.usersRound, title: context.l10n.noneYet),
          AsyncData(value: final list) => ListCard(
            children: [
              for (final a in list)
                AppRow(
                  leading: AppAvatar(a.handle, avatar: a.avatar, identity: HaloRingCache.person(a.id)),
                  title: '@${a.handle}',
                  titleDirection: TextDirection.ltr,
                  end: const RowArrow(),
                  onTap: () => unawaited(
                    AppRoutes.current.open(context, AppPaths.person(a.id, handle: a.handle), known: a.handle),
                  ),
                ),
            ],
          ),
        },
      ],
    ),
  );
}
