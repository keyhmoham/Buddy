import '../../../../data/services/messenger_api.dart';
import 'chat_profile_model.dart';

/// A person of a messenger: the other side of a direct chat, or one of a group
/// ([userId]).
class PersonProfileModel extends ChatProfileModel {
  PersonProfileModel({
    required super.repo,
    required super.api,
    required super.chatId,
    this.userId = '',
  });

  final String userId;

  /// The chat the profile was opened from is the chat with this person.
  bool get ownChat => userId.isEmpty;

  @override
  bool get ready => profile != null;

  @override
  Future<void> read() async =>
      profile = await api.profile(chatId, userId: userId);

  /// The direct chat with the person, made when there is none yet.
  Future<String> openChat() async {
    final from = chat!, api = this.api, to = profile?.messageTo ?? '';
    // The node says how the network addresses the person; an older one takes
    // the id the person has in the chat.
    final id = to.isNotEmpty && api is MessengerFinder
        ? await (api as MessengerFinder).startFound(
            from.platform,
            from.loginId,
            to,
          )
        : await api.startDm(from.platform, from.loginId, userId);
    await repo.refreshChats();
    return id;
  }
}
