import 'package:flutter/material.dart';

import '../../../core/l10n/inline_text.dart';
import '../../../data/services/buddy_service.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/widgets/page_parts.dart';
import '../../../design/widgets/panel_empty.dart';
import '../../../design/widgets/skeleton.dart';
import '../../../domain/models/post.dart';
import '../../../shared/app_dependencies.dart';
import '../../../shared/profile/profile_model.dart';
import '../domain/feed_post_mapper.dart';
import 'feed_post_card.dart';

/// What the person of a profile wrote.
mixin AuthorPosts on ProfileModel {
  BuddyService get service;

  /// Null while they are read.
  List<SocialPost>? posts;

  /// How many are drawn; the rest come when asked for.
  int _shown = _page;
  static const _page = 5;

  List<SocialPost> get shownPosts => [...?posts?.take(_shown)];
  bool get hasMorePosts => (posts?.length ?? 0) > _shown;

  void showMorePosts() {
    _shown += _page * 2;
    notifyListeners();
  }

  Future<void> readPosts(String accountId) async {
    try {
      posts = await service.fetchUserPosts(accountId);
    } finally {
      posts ??= const [];
      notifyListeners();
    }
  }

  void _replace(String id, SocialPost? Function(SocialPost) change) {
    posts = [
      for (final p in posts ?? const <SocialPost>[])
        ?p.id == id ? change(p) : p,
    ];
    notifyListeners();
  }

  void postEdited(String id, String body) => _replace(
    id,
    (p) => p.copyWith(body: body, editedAt: DateTime.now()),
  );

  void postDeleted(String id) => _replace(id, (_) => null);

  /// Shows a like at once; the post is put back when the node refuses.
  Future<void> toggleLike(SocialPost post) async {
    final liked = !post.likedByMe;
    _replace(
      post.id,
      (p) => p.withLike(
        likes: liked ? p.likes + 1 : (p.likes > 0 ? p.likes - 1 : 0),
        likedByMe: liked,
      ),
    );
    try {
      await (liked ? service.likePost(post.id) : service.unlikePost(post.id));
    } catch (_) {
      _replace(post.id, (_) => post);
    }
  }
}

/// The posts of a profile, under [title].
class AuthorPostList extends StatelessWidget {
  const AuthorPostList({
    super.key,
    required this.model,
    required this.dependencies,
    required this.title,
    required this.none,
    this.hint = '',
    this.above,
  });
  final AuthorPosts model;
  final AppDependencies dependencies;
  final String title;

  /// What it says when nothing was written, and [hint] what to do about it.
  final String none, hint;

  /// Between the title and the posts: where the person writes one.
  final Widget? above;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SectionTitle(title),
      if (above != null) ...[above!, SizedBox(height: context.space(12))],
      if (model.posts == null)
        const SkeletonList(itemCount: 2, item: SkeletonPost())
      else if (model.posts!.isEmpty)
        Padding(
          padding: context.insets(const EdgeInsets.symmetric(vertical: 24)),
          child: PanelEmpty(
            compact: true,
            icon: AppIcons.notebookPen,
            title: none,
            message: hint,
          ),
        )
      else
        for (final p in model.shownPosts)
          FeedPostCard(
            key: ValueKey('profile-post-${p.id}'),
            post: feedPostFromServer(p),
            dependencies: dependencies,
            onToggleLike: () => model.toggleLike(p),
            onEdited: (body) => model.postEdited(p.id, body),
            onDeleted: () => model.postDeleted(p.id),
            onShared: model.load,
          ),
      if (model.hasMorePosts)
        Center(
          child: TextButton(
            onPressed: model.showMorePosts,
            child: Text(inlineText(context, 'Show more', 'بیشتر')),
          ),
        ),
    ],
  );
}
