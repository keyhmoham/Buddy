import '../../../core/utils/counts.dart';
import '../../../domain/models/feed_post.dart';
import '../../../domain/models/post.dart';

String _start(String id, int letters) => id.length <= letters ? id : id.substring(0, letters);

/// A server post as the feed's card shows it; [workspace] names the space
/// it was posted in.
FeedPost feedPostFromServer(SocialPost p, {String? workspace}) => FeedPost(
  name: p.authorName.isNotEmpty
      ? p.authorName
      : p.authorHandle.isNotEmpty
      ? '@${p.authorHandle}'
      : '@${_start(p.authorId, 8)}',
  handle: p.authorHandle.isNotEmpty ? '@${p.authorHandle}' : '@${_start(p.authorId, 12)}',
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
