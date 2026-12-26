import '../../../../data/services/buddy_service.dart';
import '../../../../domain/models/profile.dart';
import '../../../../shared/profile/profile_model.dart';
import '../../../posts/presentation/author_posts.dart';
import 'listed_chat.dart';

/// An account of Decillion: who they are, what they wrote, and whether the
/// reader ([me]) follows them.
class AccountProfileModel extends ProfileModel with AuthorPosts, ListedChat {
  AccountProfileModel({
    required this.service,
    required this.me,
    required this.accountId,
    this.handle = '',
  });

  @override
  final BuddyService service;
  final String me;

  /// Empty when only the [handle] is known.
  final String accountId;
  final String handle;

  UserProfile? user;
  bool get isMe => user?.id == me;

  @override
  bool get ready => user != null;

  @override
  Future<void> read() async {
    var id = accountId;
    if (id.isEmpty) {
      final found = await service.searchUsers(handle, limit: 10);
      id = (found.where((u) => u.handle == handle).firstOrNull ??
              found.where((u) => u.handle.contains(handle)).firstOrNull ??
              (throw const ProfileNotFound()))
          .id;
    }
    user = await service.fetchUserProfile(id);
    notifyListeners();
    await Future.wait([
      readAlso(() => readPosts(id)),
      if (id != me)
        readListed(service.fetchChats, (c) => c.direct && c.peer?.id == id),
    ]);
  }

  Future<void> follow(bool on) async {
    final id = user!.id;
    await (on ? service.followUser(id) : service.unfollowUser(id));
    user = await service.fetchUserProfile(id);
  }
}
