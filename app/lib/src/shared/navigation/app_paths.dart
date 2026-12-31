import '../../domain/models/chat_summary.dart';

/// The address of every page: what the browser shows, what a link leads to and
/// what a page is opened by (see `docs/routing.md`).
///
/// A new page gets its address here and its line in `app/router/`.
abstract final class AppPaths {
  // ---- signing in ----

  static const login = '/login';
  static const signup = '/signup';

  /// Where a company's sign-in page sends the person back to.
  static const ssoComplete = '/sso/complete';

  // ---- places: what the tabs of a phone and the rail of a wide window show ----

  /// The first place of the window: Chats on a phone, Explore on a wide one.
  static const home = '/';
  static const chats = '/chats';
  static const assistant = '/chats/assistant';
  static const explore = '/explore';
  static const settings = '/settings';

  /// The direct chat with the account [peer].
  static String direct(String peer) => _join(['chats', peer]);

  /// The chat [id] of the messenger [network].
  static String messengerChat(String network, String id) => _join(['chats', network, id]);

  /// A space, on its feed or in the room [room], in its main conversation or in
  /// the thread [thread].
  static String space(String id, {String room = '', String thread = ''}) => _join([
    'chats',
    'spaces',
    id,
    if (room.isNotEmpty) ...[room, if (thread.isNotEmpty) thread],
  ]);

  static String chat(ChatSummary chat) => switch (chat) {
    ChatSummary(saved: true) => assistant,
    ChatSummary(isBridged: true) => messengerChat(chat.network, chat.roomId),
    ChatSummary(direct: true) => direct(chat.peer?.id ?? ''),
    _ => space(chat.spaceId, room: chat.roomId),
  };

  /// [chat], a path of Chats, beside the results of Explore.
  static String besideExplore(String chat) => '$explore$chat';

  static String search({String query = '', String tab = ''}) => _join(['explore'], {'q': query, 'tab': tab});

  /// A page of the settings by its name in the address, such as `appearance`.
  static String setting(String name) => _join(['settings', name]);

  /// The tab a theme pack adds to a phone's home.
  static String themeTab(String id) => _join(['tabs', id]);

  // ---- pages over a place: full screen on a phone, a panel on a wide window ----

  static String person(String id, {String handle = ''}) => _named('people', id, handle);
  static String agent(String id, {String name = '', String space = ''}) => _named('agents', id, name, space);
  static String app(String id, {String name = '', String space = ''}) => _named('apps', id, name, space);
  static String spaceProfile(String id, {String name = ''}) => _named('spaces', id, name);
  static String room(String id, {String name = '', String space = ''}) => _named('rooms', id, name, space);
  static String post(String id) => _join(['posts', id]);

  /// The profile of what a list or a search calls [title].
  ///
  /// [section] says what kind of thing it is, by the word its list has: Users,
  /// Agents, Apps, Spaces (or Workspaces) or Rooms. It is never shown, so it is
  /// not translated. Without an [id] it is looked for by its name, in the space
  /// [space] first.
  static String profile({required String section, String id = '', String title = '', String space = ''}) =>
      switch (section) {
        'Users' => person(id, handle: title),
        'Agents' => agent(id, name: title, space: space),
        'Apps' => app(id, name: title, space: space),
        'Spaces' || 'Workspaces' => spaceProfile(id, name: title),
        'Rooms' => room(id, name: title, space: space),
        _ => throw ArgumentError.value(section, 'section'),
      };

  static String store({String tab = ''}) => _join(['store'], {'tab': tab});
  static const themes = '/themes';
  static const themeStudio = '/themes/studio';
  static const myAgents = '/my-agents';
  static const music = '/music';
  static const following = '/following';
  static const channels = '/channels';
  static const tasks = '/tasks';
  static const requests = '/requests';
  static const widgets = '/widgets';
  static const messengers = '/messengers';
  static const notifications = '/notifications';
  static const devices = '/devices';

  /// A page a theme pack adds to the app.
  static String themePage(String id) => _join(['pages', id]);

  /// The search over the whole of Tooti that Ctrl+K opens, or over one space.
  static String find({String space = ''}) => _join(['search'], {'space': space});

  /// A page of the wallet and the account's papers, such as `usage`.
  static String account([String area = 'wallet']) => _join(['account', area]);

  /// A page of the developer console or of the administration, by its name in
  /// the address; without one, the first.
  static String developer([String page = '']) => _join(['developer', if (page.isNotEmpty) page]);
  static String admin([String page = '']) => _join(['admin', if (page.isNotEmpty) page]);

  /// One person and one project in the administration, on the part [tab].
  static String adminUser(String id, {String tab = ''}) => _join(['admin', 'users', id, if (tab.isNotEmpty) tab]);
  static String adminProject(String id, {String tab = ''}) => _join(['admin', 'projects', id, if (tab.isNotEmpty) tab]);

  static const pricing = '/pricing';
  static const howItWorks = '/how-it-works';

  /// What a name of the app's own code looks like in an address: `API keys` is
  /// `api-keys`.
  static String slug(String name) =>
      name.toLowerCase().replaceAll('&', 'and').replaceAll(RegExp('[^a-z0-9]+'), '-').replaceAll(RegExp(r'^-|-$'), '');

  /// The name in an address that stands for an id nobody has: `@maya`.
  static ({String id, String name}) idOrName(String segment) =>
      segment.startsWith('@') ? (id: '', name: segment.substring(1)) : (id: segment, name: '');

  static String _named(String kind, String id, String name, [String space = '']) =>
      _join([kind, id.isNotEmpty ? id : '@${name.replaceFirst('@', '')}'], {'space': space});

  static String _join(List<String> segments, [Map<String, String> query = const {}]) {
    final kept = {
      for (final MapEntry(:key, :value) in query.entries)
        if (value.isNotEmpty) key: value,
    };
    return '/${Uri(pathSegments: segments, queryParameters: kept.isEmpty ? null : kept)}';
  }
}
