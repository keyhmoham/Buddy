import 'dart:async';
import 'dart:convert';
import '../../../domain/models/post.dart';
import 'tooti_api.dart';

/// Posts and their comments.
mixin PostsApi on TootiApi {
  Future<SocialPost> fetchPost(String id) async =>
      _seen((await client.call('posts', 'post_get', body: {'post': id})).body as Map<String, dynamic>);

  Future<List<SocialPost>> fetchFeed({bool following = false, String? spaceId, int limit = 30, int offset = 0}) async {
    final resp = await client.call(
      'posts',
      'post_feed',
      body: {
        'following': following,
        if (spaceId != null && spaceId.isNotEmpty) 'space': spaceId,
        'limit': limit,
        if (offset > 0) 'offset': offset,
      },
    );
    final list = (resp.body as Map?)?['posts'] as List? ?? [];
    return [for (final j in list.whereType<Map<String, dynamic>>()) _seen(j)];
  }

  /// A post as this person sees it.
  SocialPost _seen(Map<String, dynamic> json) {
    final p = SocialPost.fromJson(json);
    final liked = p.likedByMe || _likedBy(json['liked_by']).contains(session?.accountId ?? '');
    return p.withLike(likes: p.likes, likedByMe: liked);
  }

  /// Decode the JSON-encoded `liked_by` column. The backend stores it as a
  /// JSON string (e.g. `"[\"id\"]"`), but some responses may carry a real
  /// list; both forms are accepted.
  static List<String> _likedBy(dynamic raw) {
    if (raw is List) return raw.whereType<String>().toList();
    if (raw is String && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is List) return decoded.map((e) => e.toString()).toList();
      } catch (_) {}
    }
    return const [];
  }

  Future<SocialPost> createPost(String body, {String? spaceId, List<String> tags = const []}) async {
    final resp = await client.call(
      'posts',
      'post_create',
      body: {
        'body': body,
        if (spaceId != null && spaceId.isNotEmpty) 'space': spaceId,
        if (tags.isNotEmpty) 'tags': tags,
      },
    );
    final m = resp.body as Map<String, dynamic>;
    return SocialPost(
      id: m['post_id'] as String? ?? '',
      authorId: session?.accountId ?? '',
      body: body,
      createdAt: DateTime.now(),
      tags: tags,
    );
  }

  /// Edits one of the signed-in user's posts.
  Future<void> updatePost(String postId, String body) async {
    await client.call('posts', 'post_update', body: {'post': postId, 'body': body});
  }

  /// Deletes one of the signed-in user's posts.
  Future<void> deletePost(String postId) async {
    await client.call('posts', 'post_delete', body: {'post': postId});
  }

  /// Shares [postId] into the global feed or, with [spaceId], the feed of a
  /// space the user is a member of; the shared post names its original
  /// author. Returns the new post's id.
  Future<String> forwardPost(String postId, {String? spaceId}) async {
    final resp = await client.call(
      'posts',
      'post_create',
      body: {'forward': postId, if (spaceId != null && spaceId.isNotEmpty) 'space': spaceId},
    );
    return (resp.body as Map?)?['post_id'] as String? ?? '';
  }

  /// Reports a post to the node's admins. [reason] is spam, harassment,
  /// abuse, scam, inappropriate or other.
  Future<void> reportPost(String postId, {required String reason, String note = ''}) async {
    await client.call(
      'posts',
      'post_report',
      body: {'post': postId, 'reason': reason, if (note.trim().isNotEmpty) 'note': note.trim()},
    );
  }

  Future<void> likePost(String postId) async {
    await client.call('posts', 'post_like', body: {'post': postId});
  }

  Future<void> unlikePost(String postId) async {
    await client.call('posts', 'post_unlike', body: {'post': postId});
  }

  Future<List<SocialPost>> fetchComments(String postId, {int limit = 200}) async {
    final resp = await client.call('posts', 'post_comments', body: {'post': postId, 'limit': limit});
    final list = (resp.body as Map?)?['comments'] as List? ?? [];
    return list.whereType<Map<String, dynamic>>().map(SocialPost.fromJson).toList();
  }

  /// Comments [body] on a post; returns the new comment's id.
  Future<String> commentPost(String postId, String body) async {
    final resp = await client.call('posts', 'post_comment', body: {'post': postId, 'body': body});
    return '${(resp.body as Map?)?['comment_id'] ?? ''}';
  }

  Future<List<SocialPost>> fetchUserPosts(String userId, {int limit = 50, int offset = 0}) async {
    final resp = await client.call(
      'posts',
      'post_user_posts',
      body: {'user': userId, 'limit': limit, if (offset > 0) 'offset': offset},
    );
    final list = (resp.body as Map?)?['posts'] as List? ?? [];
    return list.whereType<Map<String, dynamic>>().map(SocialPost.fromJson).toList();
  }

  /// Aggregate the private posts of every workspace the signed-in user is a
  /// member of (the "Spaces" feed).
  Future<List<SocialPost>> fetchSpacesFeed({int limit = 30, int offset = 0}) async {
    final resp = await client.call('posts', 'spaces_feed', body: {'limit': limit, if (offset > 0) 'offset': offset});
    final list = (resp.body as Map?)?['posts'] as List? ?? [];
    return list.whereType<Map<String, dynamic>>().map(SocialPost.fromJson).toList();
  }
}
