import '../../../core/utils/counts.dart';
import '../../../domain/models/feed_post.dart';
import '../../../domain/models/post.dart';

/// A server post as the feed's card shows it; [workspace] names the space
/// it was posted in.
FeedPost feedPostFromServer(SocialPost p, {String? workspace}) => FeedPost(
      name: p.authorName.isNotEmpty
          ? p.authorName
          : p.authorHandle.isNotEmpty
              ? '@${p.authorHandle}'
              : '@${p.authorId.substring(0, 8)}',
      handle: p.authorHandle.isNotEmpty
          ? '@${p.authorHandle}'
          : '@${p.authorId.substring(0, 12)}',
      at: p.createdAt,
      body: p.body,
      tag: p.tags.isEmpty ? 'POST' : p.tags.first.toUpperCase(),
      likes: compactCount(p.likes),
      comments: compactCount(p.comments),
      liked: p.likedByMe,
      serverId: p.id,
      workspace: workspace,
      media: p.attachments,
      source: p.source,
      avatar: p.authorAvatar,
      authorId: p.authorId,
      spaceId: p.spaceId,
      edited: p.editedAt != null,
      forwardOf: p.forwardOf,
      forwardAuthorId: p.forwardAuthorId,
      forwardName: p.forwardAuthorName.isNotEmpty
          ? p.forwardAuthorName
          : p.forwardAuthorHandle.isNotEmpty
              ? '@${p.forwardAuthorHandle}'
              : 'a post',
      forwardHandle: p.forwardAuthorHandle,
      forwardAvatar: p.forwardAuthorAvatar,
    );
