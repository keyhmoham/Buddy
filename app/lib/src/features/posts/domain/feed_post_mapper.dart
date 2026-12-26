import '../../../core/l10n/l10n.dart';
import '../../../core/utils/counts.dart';
import '../../../domain/models/feed_post.dart';
import '../../../domain/models/post.dart';

/// A server post as the feed's card shows it; [workspace] names the space
/// it was posted in.
FeedPost feedPostFromServer(SocialPost p, {String? workspace}) => FeedPost(
      initials: _initialsOf(p.authorId),
      name: p.authorName.isNotEmpty
          ? p.authorName
          : p.authorHandle.isNotEmpty
              ? '@${p.authorHandle}'
              : '@${p.authorId.substring(0, 8)}',
      handle: p.authorHandle.isNotEmpty
          ? '@${p.authorHandle}'
          : '@${p.authorId.substring(0, 12)}',
      time: _timeAgo(p.createdAt),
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

String _initialsOf(String id) {
  if (id.length < 4) return 'OC';
  final h = id.hashCode;
  return '${_upper((h & 0xff).toRadixString(16))}${_upper(((h >> 8) & 0xff).toRadixString(16))}';
}

String _upper(String s) => s.toUpperCase();

String _timeAgo(DateTime t) =>
    appDigits(_timeAgoText(t));

String _timeAgoText(DateTime t) {
  final d = DateTime.now().difference(t);
  if (d.inMinutes < 1) return 'now';
  if (d.inMinutes < 60) return '${d.inMinutes}m';
  if (d.inHours < 24) return '${d.inHours}h';
  return '${d.inDays}d';
}
