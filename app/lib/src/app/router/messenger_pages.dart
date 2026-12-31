import '../../features/messengers/presentation/chat_panel.dart';
import '../../features/messengers/presentation/chat_search_screen.dart';
import '../../features/messengers/presentation/profile/chat_profile.dart';
import '../../features/messengers/presentation/profile/shared_media.dart';
import 'over_page.dart';

/// The pages about a chat of a messenger. They open over the chat, which is
/// under them also when a link leads there.
List<OverPage> messengerChatPages() => [
  OverPage(
    'profile',
    (at) => ChatPanel(id: at['chat'], builder: chatProfilePage),
    closeLabel: (l) => l.closeProfile,
  ),
  OverPage(
    'people/:person',
    (at) => ChatPanel(
      id: at['chat'],
      builder: (repo, api, chat) => chatProfilePage(repo, api, chat, userId: at['person']),
    ),
    closeLabel: (l) => l.closeProfile,
  ),
  OverPage(
    'search',
    (at) => ChatPanel(
      id: at['chat'],
      builder: (repo, api, chat) => ChatSearchScreen(repo: repo, api: api, chatId: chat.id),
    ),
  ),
  for (final (path, links) in const [('media', false), ('links', true)])
    OverPage(
      path,
      (at) => ChatPanel(
        id: at['chat'],
        builder: (_, api, chat) => SharedMediaPage(api: api, chat: chat, links: links),
      ),
      width: 620,
    ),
];
