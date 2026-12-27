import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/providers.dart';
import '../../../data/services/buddy_service.dart';
import '../../../domain/models/post.dart';
import '../../../domain/models/profile.dart';

/// Who the account with this id is; null when the node does not say.
final accountProvider = FutureProvider.autoDispose.family<UserProfile?, String>((ref, id) async {
  if (id.isEmpty) return null;
  try {
    return await ref.watch(buddyServiceProvider).fetchUserProfile(id);
  } catch (_) {
    return null;
  }
});

/// The comments of a post, oldest first, and what a reader does with them.
final commentsProvider = AsyncNotifierProvider.autoDispose.family<Comments, List<SocialPost>, String>(Comments.new);

class Comments extends AsyncNotifier<List<SocialPost>> {
  Comments(this._post);
  final String _post;

  /// Comments whose like is on its way to the node.
  final _liking = <String>{};

  BuddyService get _service => ref.read(buddyServiceProvider);
  String get _me => ref.read(accountIdProvider);
  List<SocialPost> get _all => state.value ?? const [];

  @override
  Future<List<SocialPost>> build() async {
    final comments = await ref.watch(buddyServiceProvider).fetchComments(_post);
    // The list is there first, then the names it came without.
    unawaited(Future(_nameAuthors));
    return comments;
  }

  void _put(List<SocialPost> comments) {
    if (ref.mounted) state = AsyncData(comments);
  }

  void _replace(String id, SocialPost Function(SocialPost) change) =>
      _put([for (final c in _all) c.id == id ? change(c) : c]);

  /// Fills in the name, handle and picture of every author the node sent
  /// without them.
  Future<void> _nameAuthors() async {
    if (!ref.mounted) return;
    final unnamed = {
      for (final c in _all)
        if ((c.authorName.isEmpty && c.authorHandle.isEmpty) || (c.authorAvatar.isEmpty && c.authorId == _me)) c.authorId,
    }..remove('');
    if (unnamed.isEmpty) return;
    // Held until all are read, so that none is asked for twice.
    final held = [for (final id in unnamed) ref.listen(accountProvider(id), (_, _) {})];
    final known = <String, UserProfile>{
      for (final p in await Future.wait([for (final id in unnamed) ref.read(accountProvider(id).future)])) ?p?.id: ?p,
    };
    for (final h in held) {
      h.close();
    }
    if (!ref.mounted || known.isEmpty) return;
    _put([for (final c in _all) known[c.authorId] == null ? c : _signed(c, known[c.authorId]!)]);
  }

  static SocialPost _signed(SocialPost c, UserProfile by) => c.copyWith(
    authorName: c.authorName.isNotEmpty ? c.authorName : by.name,
    authorHandle: c.authorHandle.isNotEmpty ? c.authorHandle : by.handle,
    authorAvatar: c.authorAvatar.isNotEmpty ? c.authorAvatar : by.avatar,
  );

  Future<void> add(String body) async {
    final id = await _service.commentPost(_post, body);
    if (!ref.mounted) return;
    final handle = ref.read(sessionProvider).session?.handle ?? '';
    _put([
      ..._all,
      SocialPost(
        id: id,
        authorId: _me,
        parentId: _post,
        authorName: handle,
        authorHandle: handle,
        body: body,
        createdAt: DateTime.now(),
      ),
    ]);
    await _nameAuthors();
  }

  /// Shows a like at once; the comment is put back when the node refuses.
  Future<void> toggleLike(SocialPost comment) async {
    if (!_liking.add(comment.id)) return;
    final like = !comment.likedByMe;
    _replace(comment.id, (c) => c.withLike(likes: like ? c.likes + 1 : (c.likes > 0 ? c.likes - 1 : 0), likedByMe: like));
    try {
      await (like ? _service.likePost(comment.id) : _service.unlikePost(comment.id));
    } catch (_) {
      _replace(comment.id, (_) => comment);
    } finally {
      _liking.remove(comment.id);
    }
  }

  Future<void> delete(SocialPost comment) async {
    await _service.deletePost(comment.id);
    if (ref.mounted) _put([for (final c in _all) if (c.id != comment.id) c]);
  }

  Future<void> report(SocialPost comment, {required String reason, required String note}) =>
      _service.reportPost(comment.id, reason: reason, note: note);
}
